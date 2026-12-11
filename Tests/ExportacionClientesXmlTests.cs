using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Microsoft.VisualStudio.TestTools.UnitTesting;
using Servicios.Serializacion;

namespace Tests
{
    /// <summary>
    /// A03 — Exportar clientes a XML (DataContractSerializer): ida y vuelta, DNI nunca en claro,
    /// nombre de archivo, y el caso de uso de la BLL (patente + archivo + bitácora).
    /// </summary>
    [TestClass]
    public class ExportacionClientesXmlTests
    {
        // MSTest v1 (QualityTools) no trae Assert.ThrowsException.
        private static T Lanza<T>(System.Action accion, string mensaje = null) where T : System.Exception
        {
            try { accion(); }
            catch (T ex) { return ex; }
            catch (System.Exception ex) { Assert.Fail("Se esperaba " + typeof(T).Name + " y se lanzó " + ex.GetType().Name + ". " + mensaje); }
            Assert.Fail("Se esperaba " + typeof(T).Name + ". " + mensaje);
            return null;
        }

        private static BE.Cliente Cliente(int id, string dni) => new BE.Cliente
        {
            IdCliente = id, Nombre = "Ana", Apellido = "Pérez", DNI = dni,
            Email = "ana@mail.com", FechaAlta = new DateTime(2026, 3, 1)
        };

        private static BE.ExportacionClientes Exportacion(params BE.Cliente[] clientes) => new BE.ExportacionClientes
        {
            Generado = new DateTime(2026, 12, 10, 9, 30, 0), Usuario = "admin", Cantidad = clientes.Length,
            Clientes = clientes.Select(BE.ClienteExportado.Desde).ToList()
        };

        [TestMethod]
        public void EnmascararDni_DejaSoloLosUltimosTres()
        {
            Assert.AreEqual("••• 678", BE.Cliente.EnmascararDni("12345678"));
            Assert.AreEqual("—", BE.Cliente.EnmascararDni(""));
            Assert.AreEqual("—", BE.Cliente.EnmascararDni(null));
        }

        [TestMethod]
        public void Serializar_IdaYVuelta_ConservaLosDatos()
        {
            var exp = Exportacion(Cliente(7, "30123456"), Cliente(8, "27999888"));
            var leido = SerializadorClientesXml.Deserializar(SerializadorClientesXml.Serializar(exp));

            Assert.AreEqual(2, leido.Cantidad);
            Assert.AreEqual("admin", leido.Usuario);
            Assert.AreEqual(exp.Generado, leido.Generado);
            Assert.AreEqual(2, leido.Clientes.Count);
            Assert.AreEqual(7, leido.Clientes[0].IdCliente);
            Assert.AreEqual("Pérez", leido.Clientes[0].Apellido);
            Assert.AreEqual("••• 456", leido.Clientes[0].Dni);
            Assert.AreEqual(new DateTime(2026, 3, 1), leido.Clientes[0].FechaAlta);
        }

        [TestMethod]
        public void Serializar_NoIncluyeElDniEnClaro()
        {
            string xml = SerializadorClientesXml.Serializar(Exportacion(Cliente(1, "30123456")));
            Assert.IsFalse(xml.Contains("30123456"), "El XML no debe contener el DNI en claro.");
            StringAssert.Contains(xml, "••• 456");
        }

        [TestMethod]
        public void NombreArchivo_SigueElPatron()
        {
            Assert.AreEqual("Clientes_20261210_093005.xml",
                SerializadorClientesXml.NombreArchivo(new DateTime(2026, 12, 10, 9, 30, 5)));
            StringAssert.EndsWith(SerializadorClientesXml.CarpetaExportaciones(),
                Path.Combine("ExperienceHub", "Exportaciones"));
        }

        [TestMethod]
        public void Deserializar_TextoInvalido_LanzaAppException()
        {
            Lanza<BE.AppException>(() => SerializadorClientesXml.Deserializar(""));
            Lanza<BE.AppException>(() => SerializadorClientesXml.Deserializar("<no-es-una-exportacion/>"));
        }

        [TestMethod]
        public void Guardar_EscribeArchivoLegible_EnLaCarpetaIndicada()
        {
            string carpeta = Path.Combine(Path.GetTempPath(), "EH_ExportXml_" + Guid.NewGuid().ToString("N"));
            try
            {
                string ruta = SerializadorClientesXml.Guardar(Exportacion(Cliente(3, "30123456")), carpeta);
                Assert.IsTrue(File.Exists(ruta));
                StringAssert.StartsWith(Path.GetFileName(ruta), "Clientes_");
                var leido = SerializadorClientesXml.Deserializar(File.ReadAllText(ruta));
                Assert.AreEqual(1, leido.Clientes.Count);
                Assert.AreEqual("••• 456", leido.Clientes[0].Dni);
            }
            finally { try { Directory.Delete(carpeta, true); } catch { } }
        }

        [TestMethod]
        public void Bll_ExportarXml_SinSesion_EsRechazado()
        {
            Seguridad.SessionManager.Logout();
            Lanza<BE.AppException>(() =>
                new BLL.Cliente().ExportarXml("TEST", new List<BE.Cliente> { Cliente(1, "30123456") }, Path.GetTempPath()));
        }

        [TestMethod]
        public void Bll_ExportarXml_ConSesion_GuardaArchivoSinDniYRegistraBitacora()
        {
            var acceso = DAL.Acceso.GetInstance();
            if (!acceso.VerificarConexion()) Assert.Inconclusive("Sin conexión a la base de pruebas.");

            string carpeta = Path.Combine(Path.GetTempPath(), "EH_ExportXmlBll_" + Guid.NewGuid().ToString("N"));
            Seguridad.SessionManager.Logout();
            Seguridad.SessionManager.Login(new BE.Usuario { Id = 1, Username = "admin-test", Perfil = BE.Roles.Administrador });
            try
            {
                string ruta = new BLL.Cliente().ExportarXml("TEST-A03",
                    new List<BE.Cliente> { Cliente(1, "30123456"), Cliente(2, "27999888") }, carpeta);

                string xml = File.ReadAllText(ruta);
                Assert.IsFalse(xml.Contains("30123456") || xml.Contains("27999888"), "Sin DNI en claro.");
                Assert.AreEqual(2, SerializadorClientesXml.Deserializar(xml).Cantidad);

                int enBitacora = Convert.ToInt32(acceso.Leer(
                    "SELECT COUNT(*) FROM Bitacora WHERE modulo = 'TEST-A03' AND actividad LIKE 'Exportar Clientes a XML%'", null).Rows[0][0]);
                Assert.IsTrue(enBitacora >= 1, "La exportación debe quedar registrada en la bitácora.");

                Lanza<BE.AppException>(() =>
                    new BLL.Cliente().ExportarXml("TEST-A03", new List<BE.Cliente>(), carpeta), "Lista vacía: no exporta.");
            }
            finally
            {
                Seguridad.SessionManager.Logout();
                try { Directory.Delete(carpeta, true); } catch { }
                try { acceso.Escribir("DELETE FROM Bitacora WHERE modulo = 'TEST-A03'", null); } catch { }
            }
        }

        [TestMethod]
        public void AccionSugerida_ModificaCatalogo_SoloLasQueTocanElCatalogo()
        {
            Assert.IsFalse(BE.AccionSugeridaExtensiones.ModificaCatalogo(BE.AccionSugerida.RevisarPlan));
            Assert.IsFalse(BE.AccionSugeridaExtensiones.ModificaCatalogo(BE.AccionSugerida.NoReprogramar));
            foreach (BE.AccionSugerida a in Enum.GetValues(typeof(BE.AccionSugerida)))
                if (a != BE.AccionSugerida.RevisarPlan && a != BE.AccionSugerida.NoReprogramar)
                    Assert.IsTrue(BE.AccionSugeridaExtensiones.ModificaCatalogo(a), a + " sí modifica el catálogo.");
        }
    }
}
