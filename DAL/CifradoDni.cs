using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;

namespace DAL
{
    /// <summary>
    /// Acceso a los DNI almacenados de Cliente y Empleado para el cifrado al arranque
    /// (BLL.CifradoDniArranque). Lee los valores TAL COMO están guardados (sin descifrar) y
    /// reemplaza los que cambian + re-sella DVH/DVV de la tabla en UNA transacción: si algo
    /// falla no queda ni un DNI cambiado ni un dígito verificador desfasado.
    /// Solo opera sobre las tablas conocidas (los nombres no vienen de afuera).
    /// </summary>
    public class CifradoDni
    {
        private readonly Acceso acceso = Acceso.GetInstance();

        /// <summary>Tablas protegidas con DNI cifrado.</summary>
        public static readonly string[] Tablas = { Cliente.DV_Tabla, Empleado.DV_Tabla };

        private static void Definicion(string tabla, out string pk, out string[] columnasDV)
        {
            if (tabla == Cliente.DV_Tabla)  { pk = Cliente.DV_Pk;  columnasDV = Cliente.DV_Columnas;  return; }
            if (tabla == Empleado.DV_Tabla) { pk = Empleado.DV_Pk; columnasDV = Empleado.DV_Columnas; return; }
            throw new ArgumentException("Tabla sin DNI cifrado: " + tabla, nameof(tabla));
        }

        /// <summary>DNI guardados (crudos, sin descifrar) de la tabla, con su clave primaria.</summary>
        public List<(int Id, string Dni)> ObtenerDnis(string tabla)
        {
            Definicion(tabla, out string pk, out _);
            var dt = acceso.Leer("SELECT [" + pk + "] AS Id, DNI FROM [" + tabla + "] " +
                                 "WHERE DNI IS NOT NULL AND DNI <> '' ORDER BY [" + pk + "]", null);
            var lista = new List<(int, string)>();
            foreach (DataRow r in dt.Rows)
                lista.Add((Convert.ToInt32(r["Id"]), r["DNI"].ToString()));
            return lista;
        }

        /// <summary>
        /// Reemplaza cada DNI (solo si sigue valiendo lo que se leyó: control de concurrencia
        /// optimista) y recalcula DVH/DVV de la tabla, todo en la misma transacción.
        /// </summary>
        public void ReemplazarYResellar(string tabla, IList<(int Id, string Anterior, string Nuevo)> cambios)
        {
            Definicion(tabla, out string pk, out string[] columnasDV);
            if (cambios == null || cambios.Count == 0) return;

            acceso.EjecutarTransaccion((conn, tx) =>
            {
                foreach (var c in cambios)
                {
                    using (var cmd = new SqlCommand(
                        "UPDATE [" + tabla + "] SET DNI = @nuevo WHERE [" + pk + "] = @id AND DNI = @anterior", conn, tx))
                    {
                        cmd.Parameters.AddWithValue("@nuevo", c.Nuevo);
                        cmd.Parameters.AddWithValue("@id", c.Id);
                        cmd.Parameters.AddWithValue("@anterior", c.Anterior);
                        if (cmd.ExecuteNonQuery() != 1)
                            throw new InvalidOperationException(
                                $"El DNI de {tabla} #{c.Id} cambió durante el cifrado; no se aplica ningún cambio.");
                    }
                }
                DigitoVerificador.RecalcularTablaEnTransaccion(conn, tx, tabla, pk, columnasDV);
            });
        }
    }
}
