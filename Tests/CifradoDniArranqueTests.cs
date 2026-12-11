using System;
using System.Data.SqlClient;
using System.Linq;
using System.Text;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using BLL;

namespace Tests
{
    /// <summary>
    /// Cifrado de DNI al arranque (BLL.Configuracion.VerificarIntegridadDV → VerificarTablasAdicionales
    /// → CifradoDniArranque): los DNI planos (scripts semilla) y los del formato viejo quedan en el
    /// formato autenticado, re-sellados, con UNA constancia en bitácora; la app los sigue leyendo; es
    /// idempotente; y una tabla con DV comprometido NO se toca (no se tapa una manipulación).
    /// Integración contra la base de pruebas; todo lo que crea se borra y la tabla se re-sella.
    /// </summary>
    [TestClass]
    public class CifradoDniArranqueTests
    {
        private readonly DAL.Acceso _acceso = DAL.Acceso.GetInstance();
        private const string ActividadCifrado = "Cifrado de DNI al arranque%";

        // ── Clasificación (pura) ───────────────────────────────────────────────

        [TestMethod]
        public void Clasificar_ReconoceCadaFormato()
        {
            Assert.AreEqual(EstadoDniAlmacenado.Vacio, CifradoDniArranque.Clasificar(""));
            Assert.AreEqual(EstadoDniAlmacenado.Vacio, CifradoDniArranque.Clasificar(null));
            Assert.AreEqual(EstadoDniAlmacenado.TextoPlano, CifradoDniArranque.Clasificar("30123456"));
            Assert.AreEqual(EstadoDniAlmacenado.TextoPlano, CifradoDniArranque.Clasificar(" 7123456 "));
            Assert.AreEqual(EstadoDniAlmacenado.Autenticado,
                CifradoDniArranque.Clasificar(Seguridad.Encriptador.Encriptar("30123456")));
            Assert.AreEqual(EstadoDniAlmacenado.FormatoAnterior, CifradoDniArranque.Clasificar(FormatoViejo("30123456")));
            Assert.AreEqual(EstadoDniAlmacenado.Ilegible,
                CifradoDniArranque.Clasificar(Convert.ToBase64String(new byte[40])), "Ni cifrado legible ni DNI plano.");
            Assert.AreEqual(EstadoDniAlmacenado.Ilegible, CifradoDniArranque.Clasificar("no-es-un-dni"));
        }

        [TestMethod]
        public void EsDniPlano_SoloDigitosConLargoDeDocumento()
        {
            Assert.IsTrue(CifradoDniArranque.EsDniPlano("12345678"));
            Assert.IsFalse(CifradoDniArranque.EsDniPlano("12.345.678"));
            Assert.IsFalse(CifradoDniArranque.EsDniPlano("12345"));
            Assert.IsFalse(CifradoDniArranque.EsDniPlano(Seguridad.Encriptador.Encriptar("12345678")));
        }

        // ── Integración: arranque ──────────────────────────────────────────────

        /// <summary>Instalación nueva: DNI planos y DVH sin sellar CON marcador de re-sellado.</summary>
        [TestMethod]
        public void InstalacionNueva_DniPlanos_QuedanCifradosYLegibles_TrasElArranque()
        {
            if (!_acceso.VerificarConexion()) Assert.Inconclusive("Sin conexión a la base de pruebas.");
            var dvDAL = new DAL.DigitoVerificador();
            int idA = 0, idB = 0;
            int maxBitacora = MaxIdBitacora();
            try
            {
                Resellar();
                idA = AltaCliente("99999971");
                idB = AltaCliente("99999972");
                // Lo que deja el instalador: DNI sin cifrar, DVH en NULL, sin DVV y con marcador.
                PonerDniCrudo(idA, "99999971");
                PonerDniCrudo(idB, "99999972");
                _acceso.Escribir("UPDATE Cliente SET DVH = NULL", null);
                dvDAL.EliminarDVV("Cliente");
                dvDAL.MarcarReseal("Cliente");

                Assert.IsTrue(Configuracion.VerificarIntegridadDV(out _), "El arranque debe quedar íntegro.");

                AssertCifradoYLegible(idA, "99999971");
                AssertCifradoYLegible(idB, "99999972");
                // Todo DNI plano o del formato viejo quedó autenticado (los ilegibles con esta clave —p. ej.
                // datos copiados de otro ambiente— se dejan intactos a propósito).
                Assert.AreEqual(0, new DAL.CifradoDni().ObtenerDnis("Cliente").Count(d =>
                    CifradoDniArranque.Clasificar(d.Dni) == EstadoDniAlmacenado.TextoPlano ||
                    CifradoDniArranque.Clasificar(d.Dni) == EstadoDniAlmacenado.FormatoAnterior),
                    "No debe quedar ningún DNI plano ni del formato viejo.");
                Assert.IsFalse(Configuracion.ObtenerDiagnostico().TablasAdicionalesCorruptas.Any(t => t.StartsWith("Cliente")),
                    "Tras cifrar, Cliente queda re-sellada (íntegra).");
                Assert.AreEqual(1, EntradasCifrado(maxBitacora), "Una sola constancia en bitácora con la cantidad.");
            }
            finally { Limpiar(maxBitacora, idA, idB); }
        }

        /// <summary>Base existente íntegra con DNI planos y del formato viejo; idempotencia.</summary>
        [TestMethod]
        public void BaseIntegra_DniPlanoYFormatoViejo_SeCifranUnaSolaVez()
        {
            if (!_acceso.VerificarConexion()) Assert.Inconclusive("Sin conexión a la base de pruebas.");
            int idA = 0, idB = 0;
            int maxBitacora = MaxIdBitacora();
            try
            {
                idA = AltaCliente("99999973");
                idB = AltaCliente("99999974");
                PonerDniCrudo(idA, "99999973");                  // plano
                PonerDniCrudo(idB, FormatoViejo("99999974"));    // formato viejo (sin tag)
                Resellar();                                       // tabla ÍNTEGRA con esos valores

                Assert.IsTrue(Configuracion.VerificarIntegridadDV(out _));
                AssertCifradoYLegible(idA, "99999973");
                AssertCifradoYLegible(idB, "99999974");

                var dnis = new DAL.CifradoDni().ObtenerDnis("Cliente");
                string crudoA = dnis.Single(d => d.Id == idA).Dni;
                Assert.AreEqual(1, EntradasCifrado(maxBitacora));
                string detalle = Convert.ToString(_acceso.Leer(
                    "SELECT TOP 1 detalle FROM Bitacora WHERE Id > @m AND actividad LIKE @a ORDER BY Id DESC",
                    new[] { new SqlParameter("@m", maxBitacora), new SqlParameter("@a", ActividadCifrado) }).Rows[0][0]);
                StringAssert.Contains(detalle, "Cliente: ");
                Assert.IsFalse(detalle.Contains("99999973") || detalle.Contains("99999974"), "La bitácora no lleva DNI.");

                // Segundo arranque: nada que hacer, nada nuevo en la bitácora, los valores no cambian.
                Assert.IsTrue(Configuracion.VerificarIntegridadDV(out _));
                Assert.AreEqual(1, EntradasCifrado(maxBitacora), "Idempotente: no registra de nuevo.");
                Assert.AreEqual(crudoA, new DAL.CifradoDni().ObtenerDnis("Cliente").Single(d => d.Id == idA).Dni,
                    "Un DNI ya autenticado no se vuelve a cifrar.");
            }
            finally { Limpiar(maxBitacora, idA, idB); }
        }

        /// <summary>DV comprometido: el DNI alterado por fuera de la app NO se cifra ni se re-sella.</summary>
        [TestMethod]
        public void TablaComprometida_NoSeCifraNiSeResella()
        {
            if (!_acceso.VerificarConexion()) Assert.Inconclusive("Sin conexión a la base de pruebas.");
            var dvDAL = new DAL.DigitoVerificador();
            int idA = 0;
            int maxBitacora = MaxIdBitacora();
            try
            {
                idA = AltaCliente("99999975");
                Resellar();
                dvDAL.ConsumirMarcadorReseal("Cliente");
                PonerDniCrudo(idA, "99999976");                  // manipulación externa (sin re-sellar)

                Assert.IsFalse(Configuracion.VerificarIntegridadDV(out _), "Cliente debe detectarse comprometida.");
                Assert.AreEqual("99999976", new DAL.CifradoDni().ObtenerDnis("Cliente").Single(d => d.Id == idA).Dni,
                    "Sobre una tabla comprometida no se cifra (taparía la manipulación).");
                Assert.AreEqual(0, EntradasCifrado(maxBitacora));
                Assert.IsTrue(Configuracion.ObtenerDiagnostico().TablasAdicionalesCorruptas.Any(t => t.StartsWith("Cliente")),
                    "Sigue comprometida: no se re-selló.");
            }
            finally { Limpiar(maxBitacora, idA); }
        }

        // ── Helpers ────────────────────────────────────────────────────────────

        private static string FormatoViejo(string plano)
        {
            var campo = typeof(Seguridad.Encriptador).GetField("_claveAES",
                System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static);
            Seguridad.Encriptador.Encriptar("x");                 // fuerza la carga de la clave
            var clave = (byte[])campo.GetValue(null);
            return Convert.ToBase64String(Seguridad.CifradoAutenticado.CifrarFormatoAnterior(Encoding.UTF8.GetBytes(plano), clave));
        }

        private int AltaCliente(string dni)
        {
            int idCiudad = new DAL.Ciudad().ObtenerActivas().First().IdCiudad;
            return new DAL.Cliente().Alta(new BE.Cliente
            {
                Nombre = "TEST", Apellido = "DniArranque", DNI = dni, Email = "dniarranque@test.com",
                IdCiudad = idCiudad, FechaAlta = DateTime.Now, FechaNacimiento = DateTime.Today.AddYears(-30)
            });
        }

        private void PonerDniCrudo(int id, string valor) =>
            _acceso.Escribir("UPDATE Cliente SET DNI=@d WHERE IdCliente=@id",
                new[] { new SqlParameter("@d", valor), new SqlParameter("@id", id) });

        private void AssertCifradoYLegible(int id, string esperado)
        {
            string crudo = new DAL.CifradoDni().ObtenerDnis("Cliente").Single(d => d.Id == id).Dni;
            Assert.IsTrue(Seguridad.Encriptador.EsFormatoAutenticado(crudo), $"Cliente #{id}: debe quedar en formato autenticado.");
            Assert.AreEqual(esperado, new DAL.Cliente().ObtenerPorId(id).DNI, "La app lo sigue mostrando igual.");
            Assert.AreEqual(id, new BLL.Cliente().BuscarPorDNI(esperado)?.IdCliente, "La búsqueda por DNI lo sigue encontrando.");
        }

        private int MaxIdBitacora() =>
            Convert.ToInt32(_acceso.Leer("SELECT ISNULL(MAX(Id),0) FROM Bitacora", null).Rows[0][0]);

        private int EntradasCifrado(int desdeId) =>
            Convert.ToInt32(_acceso.Leer("SELECT COUNT(*) FROM Bitacora WHERE Id > @m AND actividad LIKE @a",
                new[] { new SqlParameter("@m", desdeId), new SqlParameter("@a", ActividadCifrado) }).Rows[0][0]);

        private static void Resellar() =>
            new DAL.DigitoVerificador().RecalcularTabla(DAL.Cliente.DV_Tabla, DAL.Cliente.DV_Pk, DAL.Cliente.DV_Columnas);

        private void Limpiar(int maxBitacora, params int[] ids)
        {
            foreach (int id in ids.Where(i => i > 0))
            {
                try { _acceso.Escribir("DELETE FROM ClienteInteres WHERE IdCliente=@c", new[] { new SqlParameter("@c", id) }); } catch { }
                try { _acceso.Escribir("DELETE FROM BitacoraNegocio WHERE IdCliente=@c", new[] { new SqlParameter("@c", id) }); } catch { }
                try { _acceso.Escribir("DELETE FROM Cliente WHERE IdCliente=@c", new[] { new SqlParameter("@c", id) }); } catch { }
            }
            try { _acceso.Escribir("DELETE FROM Bitacora WHERE Id > @m AND actividad LIKE @a",
                new[] { new SqlParameter("@m", maxBitacora), new SqlParameter("@a", ActividadCifrado) }); } catch { }
            try { new DAL.DigitoVerificador().ConsumirMarcadorReseal("Cliente"); } catch { }
            try { Resellar(); } catch { }
        }
    }
}
