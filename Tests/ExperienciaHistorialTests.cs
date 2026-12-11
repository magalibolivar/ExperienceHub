using System;
using System.Data.SqlClient;
using System.Linq;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace Tests
{
    /// <summary>
    /// Control de cambios por trigger sobre Experiencia (TR_Experiencia_Historial → ExperienciaHistorial):
    /// registra modificaciones relevantes y borrados con el usuario de la sesión, e ignora los cambios
    /// de columnas técnicas (CupoDisponible, DVH). Integración contra la base de pruebas.
    /// </summary>
    [TestClass]
    public class ExperienciaHistorialTests
    {
        private readonly DAL.Acceso _acceso = DAL.Acceso.GetInstance();

        [TestMethod]
        public void Diferencias_SoloLasColumnasQueCambiaron()
        {
            var c = new BE.ExperienciaCambio
            {
                Operacion = "UPDATE",
                NombreAnterior = "A", NombreNuevo = "B",
                CupoMaximoAnterior = 10, CupoMaximoNuevo = 10,
                EstadoAnterior = (int)BE.EstadoExperiencia.Programada, EstadoNuevo = (int)BE.EstadoExperiencia.Cancelada
            };
            var d = c.Diferencias();
            CollectionAssert.AreEquivalent(new[] { "Nombre", "Estado" }, d.Select(x => x.Campo).ToArray());
            Assert.AreEqual("Cancelada", d.Single(x => x.Campo == "Estado").Nuevo);
        }

        [TestMethod]
        public void Diferencias_EnBorrado_ListaLosValoresQueTenia()
        {
            var c = new BE.ExperienciaCambio { Operacion = "DELETE", NombreAnterior = "A", PremiumAnterior = true };
            Assert.IsTrue(c.EsBorrado);
            var d = c.Diferencias();
            Assert.AreEqual(2, d.Count);
            Assert.IsTrue(d.All(x => x.Nuevo == null));
        }

        [TestMethod]
        public void Trigger_RegistraModificacionYBorrado_ConUsuarioDeSesion()
        {
            if (!_acceso.VerificarConexion()) Assert.Inconclusive("Sin conexión a la base de pruebas.");
            new DAL.Migracion().AsegurarEsquemaActual();   // crea tabla + trigger si faltan (idempotente)

            var dal = new DAL.Experiencia();
            int idCiudad = new DAL.Ciudad().ObtenerActivas().First().IdCiudad;
            int idCat    = new DAL.Categoria().ObtenerActivas().First().IdCategoria;
            int idOrg    = new DAL.Organizador().ObtenerActivos().First().IdOrganizador;
            int idExp = 0;

            Seguridad.SessionManager.Logout();
            Seguridad.SessionManager.Login(new BE.Usuario { Id = 1, Username = "historial-test", Perfil = BE.Roles.Administrador });
            try
            {
                var exp = new BE.Experiencia
                {
                    Nombre = "TEST-HIST Original", IdCategoria = idCat, IdCiudad = idCiudad, IdOrganizador = idOrg,
                    Fecha = DateTime.Today.AddMonths(2), HoraInicio = TimeSpan.FromHours(19), DuracionMinutos = 90,
                    CupoMaximo = 10, CupoDisponible = 10, EdadMinima = 0, Premium = false, Ubicacion = "Sala 1",
                    Estado = BE.EstadoExperiencia.Programada
                };
                idExp = dal.Alta(exp);
                Assert.AreEqual(0, dal.ObtenerHistorial(idExp).Count, "El alta no es un cambio: no se registra.");

                // Cambio técnico (cupo disponible / DVH): no debe registrarse.
                _acceso.Escribir("UPDATE Experiencia SET CupoDisponible = CupoDisponible - 1 WHERE IdExperiencia=@e",
                    new[] { new SqlParameter("@e", idExp) });
                Assert.AreEqual(0, dal.ObtenerHistorial(idExp).Count, "CupoDisponible/DVH no son columnas auditadas.");

                // Modificación relevante.
                exp.IdExperiencia = idExp; exp.Nombre = "TEST-HIST Cambiada"; exp.CupoMaximo = 12;
                dal.Modificar(exp);
                var h = dal.ObtenerHistorial(idExp);
                Assert.AreEqual(1, h.Count, "Una modificación = una fila (el re-sellado del DVH no suma otra).");
                Assert.AreEqual("UPDATE", h[0].Operacion);
                Assert.AreEqual("historial-test", h[0].Usuario, "El usuario sale de la sesión de la app (SESSION_CONTEXT).");
                Assert.AreEqual("TEST-HIST Original", h[0].NombreAnterior);
                Assert.AreEqual("TEST-HIST Cambiada", h[0].NombreNuevo);
                Assert.AreEqual(10, h[0].CupoMaximoAnterior);
                Assert.AreEqual(12, h[0].CupoMaximoNuevo);
                CollectionAssert.AreEquivalent(new[] { "Nombre", "CupoMaximo" }, h[0].Diferencias().Select(x => x.Campo).ToArray());

                // Borrado.
                _acceso.Escribir("DELETE FROM Experiencia WHERE IdExperiencia=@e", new[] { new SqlParameter("@e", idExp) });
                h = dal.ObtenerHistorial(idExp);
                Assert.AreEqual(2, h.Count);
                var borrado = h.Single(x => x.EsBorrado);
                Assert.AreEqual("TEST-HIST Cambiada", borrado.NombreAnterior);
                Assert.IsNull(borrado.NombreNuevo);
            }
            finally
            {
                Seguridad.SessionManager.Logout();
                if (idExp > 0)
                {
                    try { _acceso.Escribir("DELETE FROM Experiencia WHERE IdExperiencia=@e", new[] { new SqlParameter("@e", idExp) }); } catch { }
                    try { _acceso.Escribir("DELETE FROM ExperienciaHistorial WHERE IdExperiencia=@e", new[] { new SqlParameter("@e", idExp) }); } catch { }
                    try { new DAL.Experiencia().RecalcularDVPublico(); } catch { }
                }
            }
        }
    }
}
