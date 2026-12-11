using System;
using System.Data.SqlClient;
using System.Reflection;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace Tests
{
    [TestClass]
    public class PlanAccionTransicionesGerenteTests
    {
        private const string Gerente = "Gerente de Operaciones";
        private const string Coordinador = "Coordinador de Experiencias";

        private static DAL.Acceso Base()
        {
            var acceso = DAL.Acceso.GetInstance();
            if (!acceso.VerificarConexion()) Assert.Inconclusive("Sin conexión a la base de pruebas.");
            return acceso;
        }

        private static void IniciarSesionComo(string rol)
        {
            Seguridad.SessionManager.Logout();
            Seguridad.SessionManager.Login(new BE.Usuario
            {
                Id = 1, Username = "test-pn03", Perfil = rol, Rol = rol,
                Permisos = new BLL.Familia().ObtenerPermisosEfectivos(rol)
            });
        }

        private static int CrearPlan(DAL.Acceso acceso, BE.EstadoPlanAccion estado)
        {
            var dt = acceso.Leer(
                "INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado) OUTPUT INSERTED.IdPlanAccion " +
                "VALUES (@T, '2026-01-01', '2026-01-31', @E)",
                new[] { new SqlParameter("@T", "TEST-CU03-GER " + Guid.NewGuid().ToString("N")), new SqlParameter("@E", (int)estado) });
            return Convert.ToInt32(dt.Rows[0][0]);
        }

        private static BE.EstadoPlanAccion Estado(DAL.Acceso acceso, int idPlan)
            => (BE.EstadoPlanAccion)Convert.ToInt32(acceso.Leer(
                "SELECT Estado FROM PlanAccion WHERE IdPlanAccion = @Id", new[] { new SqlParameter("@Id", idPlan) }).Rows[0][0]);

        private static void Borrar(DAL.Acceso acceso, int idPlan)
        {
            var id = new SqlParameter("@Id", idPlan);
            acceso.Escribir("DELETE FROM KpiSnapshot WHERE IdPlanAccion = @Id; DELETE FROM RecomendacionPlan WHERE IdPlanAccion = @Id; DELETE FROM PlanAccion WHERE IdPlanAccion = @Id", new[] { id });
            acceso.Escribir("DELETE FROM Bitacora WHERE actividad LIKE @A", new[] { new SqlParameter("@A", "Plan de acción #" + idPlan + " %") });
        }

        private static BE.AppException Lanza(Action accion)
        {
            try { accion(); }
            catch (BE.AppException ex) { return ex; }
            Assert.Fail("Se esperaba BE.AppException.");
            return null;
        }

        [TestMethod]
        public void Roles_ElGerenteTieneLaPatenteDeTransiciones_ElCoordinadorNo()
        {
            Base();
            var gerente = new BLL.Familia().ObtenerPermisosEfectivos(Gerente);
            var coordinador = new BLL.Familia().ObtenerPermisosEfectivos(Coordinador);

            Assert.IsTrue(gerente.Exists(p => p.NombreMenu == BE.Patentes.PlanAccionAprobar));
            Assert.IsFalse(coordinador.Exists(p => p.NombreMenu == BE.Patentes.PlanAccionAprobar));
            Assert.IsTrue(coordinador.Exists(p => p.NombreMenu == BE.Patentes.PlanAccionEjecutar));
        }

        [TestMethod]
        public void Gerente_LlevaElPlanDeBorradorAAprobadoEnEjecucionYCerrado()
        {
            var acceso = Base();
            int idPlan = CrearPlan(acceso, BE.EstadoPlanAccion.Borrador);
            try
            {
                IniciarSesionComo(Gerente);
                var svc = new BLL.PlanAccionService();

                svc.AprobarPlan(idPlan);
                Assert.AreEqual(BE.EstadoPlanAccion.Aprobado, Estado(acceso, idPlan));
                svc.MarcarEnEjecucion(idPlan);
                Assert.AreEqual(BE.EstadoPlanAccion.EnEjecucion, Estado(acceso, idPlan));
                svc.CerrarPlan(idPlan);
                Assert.AreEqual(BE.EstadoPlanAccion.Cerrado, Estado(acceso, idPlan));
            }
            finally
            {
                Seguridad.SessionManager.Logout();
                Borrar(acceso, idPlan);
            }
        }

        [TestMethod]
        public void Coordinador_NoPuedeMarcarEnEjecucionNiCerrarElPlan()
        {
            var acceso = Base();
            int aprobado = CrearPlan(acceso, BE.EstadoPlanAccion.Aprobado);
            int enEjecucion = CrearPlan(acceso, BE.EstadoPlanAccion.EnEjecucion);
            try
            {
                IniciarSesionComo(Coordinador);
                var svc = new BLL.PlanAccionService();

                Assert.AreEqual("err.bll.sin_permiso", Lanza(() => svc.MarcarEnEjecucion(aprobado)).Clave);
                Assert.AreEqual("err.bll.sin_permiso", Lanza(() => svc.CerrarPlan(enEjecucion)).Clave);
                Assert.AreEqual(BE.EstadoPlanAccion.Aprobado, Estado(acceso, aprobado));
                Assert.AreEqual(BE.EstadoPlanAccion.EnEjecucion, Estado(acceso, enEjecucion));
            }
            finally
            {
                Seguridad.SessionManager.Logout();
                Borrar(acceso, aprobado);
                Borrar(acceso, enEjecucion);
            }
        }

        [TestMethod]
        public void Pantalla_LasTransicionesDelPlanExigenLaPatenteDelGerente()
        {
            var metodo = Assembly.Load("GUI")
                .GetType("GUI.Planificacion.PlanesAccionForm", true)
                .GetMethod("PatenteDeTransicion", BindingFlags.NonPublic | BindingFlags.Static);

            foreach (var tag in new[] { "eh.btn.aprobarplan", "eh.btn.enejecucion", "eh.btn.cerrarplan", "eh.btn.evaluarresultados" })
                Assert.AreEqual(BE.Patentes.PlanAccionAprobar, metodo.Invoke(null, new object[] { tag }), tag);
        }
    }
}
