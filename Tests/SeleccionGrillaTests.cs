using System;
using System.Collections.Generic;
using System.Data.SqlClient;
using System.Linq;
using System.Reflection;
using System.Windows.Forms;
using Microsoft.VisualStudio.TestTools.UnitTesting;

namespace Tests
{
    /// <summary>
    /// Selección de las grillas ABM (GUI.SincronizadorSeleccion): tras recargar, la fila seleccionada
    /// y el panel de edición apuntan a la entidad guardada —no a la primera fila— y, sin selección,
    /// no queda ninguna fila "actual" que un SelectionChanged posterior vuelva a cargar en el panel.
    /// Los primeros tests usan una grilla real en un formulario oculto; el último ejercita el
    /// formulario Experiencias completo contra la base de pruebas (el bug original).
    /// </summary>
    [TestClass]
    public class SeleccionGrillaTests
    {
        // ── Arnés: formulario oculto + grilla + "panel" que registra lo que se le muestra ──

        private sealed class Arnes : IDisposable
        {
            public readonly Form Form = new Form { ShowInTaskbar = false, Opacity = 0, StartPosition = FormStartPosition.Manual, Left = -3000 };
            public readonly DataGridView Grid = new DataGridView
            {
                Dock = DockStyle.Fill, ReadOnly = true, AllowUserToAddRows = false, MultiSelect = false,
                SelectionMode = DataGridViewSelectionMode.FullRowSelect
            };
            public readonly GUI.SincronizadorSeleccion<BE.Categoria> Sel;
            public int IdPanel = -1;                 // lo que el panel cree que está editando (como _idSel)
            public readonly List<int> Mostradas = new List<int>();
            public int Limpiezas;

            public Arnes()
            {
                Form.Controls.Add(Grid);
                Sel = new GUI.SincronizadorSeleccion<BE.Categoria>(Grid, c => c.IdCategoria,
                    c => { IdPanel = c.IdCategoria; Mostradas.Add(c.IdCategoria); },
                    () => { IdPanel = 0; Limpiezas++; });
                Form.Show();
                Application.DoEvents();
            }

            // Lo que hace el usuario: la grilla recibe el foco (clic/Tab) y elige una fila.
            public void ElegirFila(int indice)
            {
                Grid.Focus();
                Application.DoEvents();
                Grid.CurrentCell = Grid.Rows[indice].Cells[0];
                Application.DoEvents();
            }

            public int? IdFilaActual => (Grid.CurrentRow?.DataBoundItem as BE.Categoria)?.IdCategoria;
            public int[] IdsSeleccionados => Grid.SelectedRows.Cast<DataGridViewRow>()
                .Select(r => ((BE.Categoria)r.DataBoundItem).IdCategoria).ToArray();

            public void Dispose() { Form.Close(); Form.Dispose(); }
        }

        private static List<BE.Categoria> Lista(params int[] ids) =>
            ids.Select(i => new BE.Categoria { IdCategoria = i, Nombre = "Cat " + i, Estado = true }).ToList();

        [TestMethod, Timeout(30000)]
        public void Recargar_ConId_SeleccionaEsaFilaYLaCargaEnElPanel()
        {
            using (var a = new Arnes())
            {
                a.Sel.Recargar(Lista(1, 2, 3), 2);
                Assert.AreEqual(2, a.IdFilaActual);
                CollectionAssert.AreEqual(new[] { 2 }, a.IdsSeleccionados);
                Assert.AreEqual(2, a.IdPanel);
                Assert.IsFalse(a.Mostradas.Contains(1), "Nunca debe cargarse la primera fila en el panel.");
            }
        }

        [TestMethod, Timeout(30000)]
        public void Recargar_SinSeleccion_NoQuedaFilaActual_NiPanelConLaPrimera()
        {
            using (var a = new Arnes())
            {
                a.Sel.Recargar(Lista(1, 2, 3), 0);
                Assert.IsNull(a.Grid.CurrentRow, "Sin selección no debe quedar CurrentRow (la causa del bug).");
                Assert.AreEqual(0, a.IdPanel, "Panel en modo «Nueva».");
                Assert.AreEqual(0, a.Mostradas.Count, "No se cargó ninguna fila en el panel.");

                // Lo que antes reabría el bug: un ClearSelection/SelectionChanged posterior.
                a.Grid.ClearSelection();
                Application.DoEvents();
                Assert.AreEqual(0, a.IdPanel);
                Assert.AreEqual(0, a.Mostradas.Count);
            }
        }

        [TestMethod, Timeout(30000)]
        public void TrasGuardar_ConDatosNuevosYOtroOrden_ReseleccionaPorId()
        {
            using (var a = new Arnes())
            {
                a.Sel.Recargar(Lista(1, 2, 3), 0);
                // El usuario elige la 3 (como un clic).
                a.ElegirFila(2);
                Assert.AreEqual(3, a.IdPanel);
                Assert.AreEqual(3, a.Sel.IdSeleccionado);

                // Guardar → recarga desde la base: instancias nuevas, la 3 ahora primera... o última.
                a.Sel.Recargar(Lista(4, 3, 1, 2), a.IdPanel);
                Assert.AreEqual(3, a.IdFilaActual);
                Assert.AreEqual(3, a.IdPanel, "El panel sigue sobre la entidad guardada.");
                Assert.IsFalse(a.Mostradas.Contains(4), "No debe saltar a la primera fila (4).");
            }
        }

        [TestMethod, Timeout(30000)]
        public void TrasUnAlta_SeleccionaLaNuevaEntidad()
        {
            using (var a = new Arnes())
            {
                a.Sel.Recargar(Lista(1, 2), 0);
                a.Sel.Recargar(Lista(1, 2, 9), 9);   // 9 = Id que completó el alta
                Assert.AreEqual(9, a.IdFilaActual);
                Assert.AreEqual(9, a.IdPanel);
            }
        }

        [TestMethod, Timeout(30000)]
        public void FiltroQueOcultaLaSeleccionada_DeseleccionaYLimpiaElPanel()
        {
            using (var a = new Arnes())
            {
                a.Sel.Recargar(Lista(1, 2, 3), 2);
                a.Sel.Recargar(Lista(1, 3), a.IdPanel);
                Assert.IsNull(a.Grid.CurrentRow);
                Assert.AreEqual(0, a.IdPanel, "Si la entidad no está visible, el panel no puede seguir apuntándola.");
                Assert.AreEqual(0, a.Sel.IdSeleccionado);
            }
        }

        [TestMethod, Timeout(30000)]
        public void SeleccionDelUsuario_MantienePanelEIdSincronizados()
        {
            using (var a = new Arnes())
            {
                a.Sel.Recargar(Lista(1, 2, 3), 1);
                a.ElegirFila(1);
                Assert.AreEqual(2, a.IdPanel);
                Assert.AreEqual(2, a.Sel.IdSeleccionado);

                a.Sel.Deseleccionar();   // botón «Nueva»
                Assert.IsNull(a.Grid.CurrentRow);
                Assert.AreEqual(0, a.IdPanel);
            }
        }

        [TestMethod, Timeout(30000)]
        public void RebindAlMostrarElFormulario_NoPierdeLaSeleccion()
        {
            // Selección aplicada ANTES de que el formulario se muestre (como en OnLoad): WinForms
            // rebindea al mostrarlo y vuelve a la fila 0 si no se re-aplica.
            var form = new Form { ShowInTaskbar = false, Opacity = 0, StartPosition = FormStartPosition.Manual, Left = -3000 };
            var grid = new DataGridView { Dock = DockStyle.Fill, SelectionMode = DataGridViewSelectionMode.FullRowSelect, MultiSelect = false, AllowUserToAddRows = false };
            form.Controls.Add(grid);
            int idPanel = -1;
            var sel = new GUI.SincronizadorSeleccion<BE.Categoria>(grid, c => c.IdCategoria, c => idPanel = c.IdCategoria, () => idPanel = 0);
            try
            {
                sel.Recargar(Lista(1, 2, 3), 0);
                form.Show();
                Application.DoEvents();
                Assert.IsNull(grid.CurrentRow, "Al mostrarse no debe quedar la primera fila como actual.");
                Assert.AreEqual(0, idPanel);
            }
            finally { form.Close(); form.Dispose(); }
        }

        // ── Integración: el formulario Experiencias real (el bug reportado) ─────────

        [TestMethod, Timeout(120000)]
        public void Experiencias_DosGuardarSeguidos_ModificanLaMismaExperiencia()
        {
            var acceso = DAL.Acceso.GetInstance();
            if (!acceso.VerificarConexion()) Assert.Inconclusive("Sin conexión a la base de pruebas.");

            var dal = new DAL.Experiencia();
            int idCiudad = new DAL.Ciudad().ObtenerActivas().First().IdCiudad;
            int idCat    = new DAL.Categoria().ObtenerActivas().First().IdCategoria;
            int idOrg    = new DAL.Organizador().ObtenerActivos().First().IdOrganizador;
            int idA = 0, idB = 0, idC = 0;
            var antes = dal.ObtenerTodos().ToDictionary(x => x.IdExperiencia, x => x.Nombre);

            Seguridad.SessionManager.Logout();
            Seguridad.SessionManager.Login(new BE.Usuario { Id = 1, Username = "seleccion-test", Perfil = BE.Roles.Administrador });
            GUI.Experiencias form = null;
            try
            {
                BE.Experiencia Nueva(string nombre) => new BE.Experiencia
                {
                    Nombre = nombre, IdCategoria = idCat, IdCiudad = idCiudad, IdOrganizador = idOrg,
                    Fecha = DateTime.Today.AddMonths(3), HoraInicio = TimeSpan.FromHours(20), DuracionMinutos = 60,
                    CupoMaximo = 10, CupoDisponible = 10, EdadMinima = 0, Premium = false, Estado = BE.EstadoExperiencia.Programada
                };
                idA = dal.Alta(Nueva("TEST-SEL A"));
                idB = dal.Alta(Nueva("TEST-SEL B"));

                form = new GUI.Experiencias { ShowInTaskbar = false, Opacity = 0, StartPosition = FormStartPosition.Manual, Left = -3000 };
                form.Show();
                Application.DoEvents();

                var grid  = Campo<DataGridView>(form, "_grid");
                var txt   = Campo<TextBox>(form, "_txtNombre");
                var guardar = typeof(GUI.Experiencias).GetMethod("Guardar", BindingFlags.NonPublic | BindingFlags.Instance);
                int IdSel() => Campo<int>(form, "_idSel");
                int? IdFila() => (grid.CurrentRow?.DataBoundItem as BE.Experiencia)?.IdExperiencia;

                // El usuario elige la experiencia B y la renombra.
                var filaB = grid.Rows.Cast<DataGridViewRow>().First(r => ((BE.Experiencia)r.DataBoundItem).IdExperiencia == idB);
                grid.Focus();
                Application.DoEvents();
                grid.CurrentCell = filaB.Cells.Cast<DataGridViewCell>().First(c => c.Visible);
                Application.DoEvents();
                Assert.AreEqual(idB, IdSel(), "Precondición: el panel edita B.");

                txt.Text = "TEST-SEL B v2";
                guardar.Invoke(form, null);
                Application.DoEvents();
                Assert.AreEqual(idB, IdSel(), "Tras Guardar, _idSel sigue en B (no en la primera fila).");
                Assert.AreEqual(idB, IdFila(), "Tras Guardar, la fila seleccionada es B.");
                Assert.AreEqual("TEST-SEL B v2", txt.Text, "El panel muestra B recargada.");

                // Segundo Guardar: debe volver a modificar B.
                txt.Text = "TEST-SEL B v3";
                guardar.Invoke(form, null);
                Application.DoEvents();

                Assert.AreEqual("TEST-SEL B v3", dal.ObtenerPorId(idB).Nombre);
                Assert.AreEqual("TEST-SEL A", dal.ObtenerPorId(idA).Nombre, "A no se tocó.");
                foreach (var x in dal.ObtenerTodos().Where(x => antes.ContainsKey(x.IdExperiencia)))
                    Assert.AreEqual(antes[x.IdExperiencia], x.Nombre, $"La experiencia #{x.IdExperiencia} no debía modificarse.");

                // Alta: tras guardar queda seleccionada la nueva.
                typeof(GUI.Experiencias).GetMethod("Limpiar", BindingFlags.NonPublic | BindingFlags.Instance).Invoke(form, null);
                Assert.AreEqual(0, IdSel());
                Assert.IsNull(grid.CurrentRow, "«Nueva» no deja fila actual.");
                txt.Text = "TEST-SEL C";
                guardar.Invoke(form, null);
                Application.DoEvents();
                idC = dal.ObtenerTodos().Single(x => x.Nombre == "TEST-SEL C").IdExperiencia;
                Assert.AreEqual(idC, IdSel(), "Tras el alta, el panel edita la experiencia nueva.");
                Assert.AreEqual(idC, IdFila(), "Tras el alta, la fila seleccionada es la nueva.");
            }
            finally
            {
                if (form != null) { form.Close(); form.Dispose(); }
                Seguridad.SessionManager.Logout();
                foreach (int id in new[] { idA, idB, idC }.Where(i => i > 0))
                {
                    try { acceso.Escribir("DELETE FROM Experiencia WHERE IdExperiencia=@e", new[] { new SqlParameter("@e", id) }); } catch { }
                    try { acceso.Escribir("DELETE FROM ExperienciaHistorial WHERE IdExperiencia=@e", new[] { new SqlParameter("@e", id) }); } catch { }
                    try { acceso.Escribir("DELETE FROM BitacoraNegocio WHERE IdExperiencia=@e", new[] { new SqlParameter("@e", id) }); } catch { }
                }
                try { acceso.Escribir("DELETE FROM Experiencia WHERE Nombre LIKE 'TEST-SEL %'", null); } catch { }
                try { new DAL.Experiencia().RecalcularDVPublico(); } catch { }
            }
        }

        private static T Campo<T>(object o, string nombre) =>
            (T)o.GetType().GetField(nombre, BindingFlags.NonPublic | BindingFlags.Instance).GetValue(o);
    }
}
