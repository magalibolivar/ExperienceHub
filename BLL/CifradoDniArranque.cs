using System;
using System.Collections.Generic;
using System.Linq;

namespace BLL
{
    /// <summary>Cómo está guardado un DNI en la base.</summary>
    public enum EstadoDniAlmacenado
    {
        Vacio,            // sin DNI
        Autenticado,      // formato actual: Base64(IV + CipherText + Tag) — no se toca
        FormatoAnterior,  // formato viejo sin tag (Base64(IV + CipherText)), legible con la clave
        TextoPlano,       // solo dígitos: lo dejan así los scripts semilla del instalador
        Ilegible          // ni cifrado legible ni DNI plano (p. ej. otra clave): NO se toca
    }

    /// <summary>Resultado de una pasada de cifrado al arranque.</summary>
    public class ResultadoCifradoDni
    {
        public Dictionary<string, int> CifradosPorTabla { get; } = new Dictionary<string, int>();
        public int TextoPlano      { get; set; }
        public int FormatoAnterior { get; set; }
        public int Ilegibles       { get; set; }
        public List<string> TablasConError { get; } = new List<string>();
        public int Total => CifradosPorTabla.Values.Sum();

        public string Detalle() =>
            string.Join(", ", CifradosPorTabla.Select(kv => kv.Key + ": " + kv.Value)) +
            $" — {TextoPlano} en texto plano, {FormatoAnterior} en formato anterior (sin tag)" +
            (Ilegibles > 0 ? $"; {Ilegibles} ilegible(s) sin tocar" : "") +
            (TablasConError.Count > 0 ? "; con error: " + string.Join(", ", TablasConError) : "");
    }

    /// <summary>
    /// Cifrado de DNI al arranque: lleva al formato autenticado (AES-128-CBC + HMAC-SHA256) todos
    /// los DNI de Cliente y Empleado que no lo están — los planos que insertan los scripts semilla
    /// (la clave key.dat recién existe cuando arranca la app) y los del formato viejo sin tag —, y
    /// re-sella DVH/DVV en la misma transacción. Idempotente: los ya autenticados no se tocan, así
    /// que la segunda corrida no encuentra nada que hacer.
    ///
    /// SEGURIDAD: solo debe correr sobre tablas cuya integridad (DV) se acaba de verificar —lo
    /// garantiza BLL.Configuracion.VerificarTablasAdicionales—; si no, cifrar y re-sellar un DNI
    /// alterado por fuera de la app ocultaría la manipulación.
    /// </summary>
    public static class CifradoDniArranque
    {
        /// <summary>DNI sin cifrar: solo dígitos, largo de documento (6 a 9).</summary>
        public static bool EsDniPlano(string valor)
        {
            if (string.IsNullOrWhiteSpace(valor)) return false;
            string t = valor.Trim();
            return t.Length >= 6 && t.Length <= 9 && t.All(c => c >= '0' && c <= '9');
        }

        /// <summary>Clasifica un DNI tal como está guardado (no modifica nada).</summary>
        public static EstadoDniAlmacenado Clasificar(string valor)
        {
            if (string.IsNullOrWhiteSpace(valor)) return EstadoDniAlmacenado.Vacio;
            if (EsDniPlano(valor)) return EstadoDniAlmacenado.TextoPlano;
            if (Seguridad.Encriptador.EsFormatoAutenticado(valor))
                return EstadoDniAlmacenado.Autenticado;
            try
            {
                Seguridad.Encriptador.Desencriptar(valor);       // formato viejo: legible con la clave
                return EstadoDniAlmacenado.FormatoAnterior;
            }
            catch (Exception) { return EstadoDniAlmacenado.Ilegible; }
        }

        /// <summary>
        /// Cifra los DNI pendientes de las tablas indicadas (deben venir YA verificadas como
        /// íntegras). Una tabla que falla se revierte entera (transacción) y no frena a las demás.
        /// </summary>
        internal static ResultadoCifradoDni CifrarPendientes(IEnumerable<string> tablasVerificadas)
        {
            var res = new ResultadoCifradoDni();
            var dal = new DAL.CifradoDni();
            foreach (string tabla in tablasVerificadas.Where(t => DAL.CifradoDni.Tablas.Contains(t)))
            {
                try
                {
                    var cambios = new List<(int Id, string Anterior, string Nuevo)>();
                    int planos = 0, viejos = 0, ilegibles = 0;
                    foreach (var fila in dal.ObtenerDnis(tabla))
                    {
                        string plano;
                        switch (Clasificar(fila.Dni))
                        {
                            case EstadoDniAlmacenado.TextoPlano:
                                plano = fila.Dni.Trim(); planos++; break;
                            case EstadoDniAlmacenado.FormatoAnterior:
                                plano = Seguridad.Encriptador.Desencriptar(fila.Dni); viejos++; break;
                            case EstadoDniAlmacenado.Ilegible:
                                ilegibles++; continue;
                            default:
                                continue;   // vacío o ya autenticado
                        }
                        string nuevo = Seguridad.Encriptador.Encriptar(plano);
                        if (Seguridad.Encriptador.Desencriptar(nuevo) != plano)   // ida y vuelta antes de escribir
                            throw new InvalidOperationException($"Ida y vuelta fallida en {tabla} #{fila.Id}.");
                        cambios.Add((fila.Id, fila.Dni, nuevo));
                    }

                    dal.ReemplazarYResellar(tabla, cambios);   // todo o nada por tabla
                    res.CifradosPorTabla[tabla] = cambios.Count;
                    res.TextoPlano      += planos;
                    res.FormatoAnterior += viejos;
                    res.Ilegibles       += ilegibles;
                }
                catch (Exception ex)
                {
                    res.TablasConError.Add(tabla);
                    System.Diagnostics.Trace.TraceError($"[CifradoDniArranque] {tabla}: {ex.Message}");
                }
            }
            return res;
        }
    }
}
