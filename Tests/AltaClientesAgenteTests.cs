using System;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace Tests
{
    [TestClass]
    public class AltaClientesAgenteTests
    {
        private const string Agente = "Agente de Reservas";

        private static void Base()
        {
            if (!DAL.Acceso.GetInstance().VerificarConexion()) Assert.Inconclusive("Sin conexión a la base de pruebas.");
        }

        private static void IniciarSesion(string rol, System.Collections.Generic.List<BE.Permiso> permisos)
        {
            Seguridad.SessionManager.Logout();
            Seguridad.SessionManager.Login(new BE.Usuario { Id = 1, Username = "test-agente", Perfil = rol, Rol = rol, Permisos = permisos });
        }

        private static BE.AppException Lanza(Action accion)
        {
            try { accion(); }
            catch (BE.AppException ex) { return ex; }
            Assert.Fail("Se esperaba BE.AppException.");
            return null;
        }

        [TestMethod]
        public void Agente_TieneLaPatenteDeAltaDeClientes()
        {
            Base();
            var permisos = new BLL.Familia().ObtenerPermisosEfectivos(Agente);
            Assert.IsTrue(permisos.Exists(p => p.NombreMenu == BE.Patentes.ClientesEditar));
        }

        [TestMethod]
        public void Agente_PasaElControlDePermisosDelAltaDeClientes()
        {
            Base();
            IniciarSesion(Agente, new BLL.Familia().ObtenerPermisosEfectivos(Agente));
            try
            {
                var ex = Lanza(() => new BLL.Cliente().Alta("TEST-ALTA-AGENTE", new BE.Cliente()));
                Assert.AreEqual("err.bll.cliente.nombre_requerido", ex.Clave,
                    "Con la patente, el alta llega a validar los datos en vez de rechazarse por permiso.");
            }
            finally { Seguridad.SessionManager.Logout(); }
        }

        [TestMethod]
        public void SinLaPatenteDeEdicion_ElAltaDeClientesSeRechaza()
        {
            Base();
            var permisos = new BLL.Familia().ObtenerPermisosEfectivos(Agente);
            permisos.RemoveAll(p => p.NombreMenu == BE.Patentes.ClientesEditar);
            IniciarSesion(Agente, permisos);
            try
            {
                var ex = Lanza(() => new BLL.Cliente().Alta("TEST-ALTA-AGENTE", new BE.Cliente()));
                Assert.AreEqual("err.bll.sin_permiso", ex.Clave);
            }
            finally { Seguridad.SessionManager.Logout(); }
        }
    }
}
