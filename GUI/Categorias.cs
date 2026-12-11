using System;
using System.Drawing;
using System.Windows.Forms;
using Servicios.Multiidioma;

namespace GUI
{
    /// <summary>Módulo de gestión de Categorías de experiencias (code-only).</summary>
    public class Categorias : FormBase, IIdiomaObserver
    {
        private readonly BLL.Categoria _bll = new BLL.Categoria();
        private const string MODULO = "Categorias";

        private DataGridView _grid;
        private TextBox _txtNombre, _txtDescripcion;
        private Label _lblFormTitulo;
        private int _idSel;   // siempre = la fila seleccionada (0 = alta nueva); lo mantiene _sel
        private SincronizadorSeleccion<BE.Categoria> _sel;

        public Categorias()
        {
            Text = "Categorías"; Size = new Size(900, 540); BackColor = Estilo.Lienzo;
            MinimumSize = new Size(740, 460);
            ConstruirUI();
        }

        private void ConstruirUI()
        {
            _grid = UI.Grilla();
            _sel = new SincronizadorSeleccion<BE.Categoria>(_grid, x => x.IdCategoria, MostrarEnPanel, LimpiarPanel);
            UI.ConectarEstadoVacio(_grid, "No hay categorías cargadas todavía.\nCreá la primera con «Guardar».", "eh.empty.categorias");

            var panel = UI.PanelEdicion(330);
            _lblFormTitulo = new Label { Dock = DockStyle.Top, Height = 30, Text = "Nueva categoría", Tag = "eh.cat.form.nueva",
                                         Font = Estilo.SemiBold(12f), ForeColor = Estilo.AzulOscuro, TextAlign = ContentAlignment.MiddleLeft };
            _txtNombre = new TextBox();
            _txtDescripcion = new TextBox();

            var campos = UI.GrillaCampos(100);
            UI.Seccion(campos, "Datos", "eh.sec.datos");
            UI.Campo(campos, "Nombre",      _txtNombre,      true,  "eh.lbl.nombre");
            UI.Campo(campos, "Descripción", _txtDescripcion, false, "eh.lbl.descripcion");

            var contenido = new Panel { Dock = DockStyle.Fill, AutoScroll = true, BackColor = Color.White };
            contenido.Controls.Add(campos);
            contenido.Controls.Add(_lblFormTitulo);
            panel.Controls.Add(contenido);

            var barra = UI.BarraAccionesLR(
                new[] { UI.Secundario("Refrescar", "eh.btn.refrescar", (s, e) => Cargar()) },
                new[] {
                    UI.Primario("Guardar",  "eh.btn.guardar",  (s, e) => Guardar()),
                    UI.Peligro ("Baja",     "eh.btn.baja",     (s, e) => CambiarEstado(false)),
                    UI.Exito   ("Activar",  "eh.btn.activar",  (s, e) => CambiarEstado(true)),
                    UI.Secundario("Nueva",  "eh.btn.nueva",    (s, e) => Limpiar())
                });

            var header = UI.Encabezado("Categorías",
                "Catálogo de categorías para clasificar las experiencias.",
                "eh.frm.categorias", "eh.cat.header.desc");

            Controls.Add(_grid);
            Controls.Add(panel);
            Controls.Add(barra);
            Controls.Add(header);
        }

        public void UpdateLanguage(Idioma idioma) => Traducir();
        private void Traducir() { this.Text = I18n.T("eh.frm.categorias", this.Text); I18n.TraducirControles(this); }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            GestorIdioma.DesuscribirObservador(this);
            base.OnFormClosing(e);
        }

        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            GestorIdioma.SuscribirObservador(this);
            Cargar();
            Traducir();
        }

        // Recarga y vuelve a seleccionar idASeleccionar (0 = ninguna; null = la actual).
        private void Cargar(int? idASeleccionar = null)
        {
            try
            {
                _sel.Recargar(_bll.ObtenerTodos(), idASeleccionar ?? _idSel,
                    () => UI.Columnas(_grid, ("Nombre", 38), ("Descripcion", 47), ("Estado", 15)));
            }
            catch (Exception ex) { MostrarError(ex); }
        }

        // Lo llama SOLO el sincronizador, con la entidad de la fila seleccionada.
        private void MostrarEnPanel(BE.Categoria c)
        {
            _idSel = c.IdCategoria; _txtNombre.Text = c.Nombre; _txtDescripcion.Text = c.Descripcion;
            if (_lblFormTitulo != null) _lblFormTitulo.Text = I18n.T("eh.lbl.editar", "Editar: ") + c.Nombre;
        }

        // «Nueva»: sin fila seleccionada y panel vacío (el sincronizador llama a LimpiarPanel).
        private void Limpiar() => _sel.Deseleccionar();

        private void LimpiarPanel()
        {
            _idSel = 0; _txtNombre.Clear(); _txtDescripcion.Clear();
            if (_lblFormTitulo != null) _lblFormTitulo.Text = "Nueva categoría";
        }

        private void Guardar()
        {
            if (string.IsNullOrWhiteSpace(_txtNombre.Text)) { MostrarError(I18n.T("eh.categoria.msg.nombre", "Ingresá el nombre de la categoría.")); return; }
            try
            {
                var c = new BE.Categoria { IdCategoria = _idSel, Nombre = _txtNombre.Text.Trim(), Descripcion = _txtDescripcion.Text.Trim(), Estado = true };
                bool esAlta = _idSel == 0;
                if (esAlta) _bll.Alta(MODULO, c); else _bll.Modificar(MODULO, c);   // el alta completa c.IdCategoria
                MostrarOk(esAlta ? "Categoría creada." : "Categoría actualizada.");
                Cargar(c.IdCategoria);   // vuelve a seleccionar la entidad guardada, no la primera fila
            }
            catch (Exception ex) { MostrarError(ex); }
        }

        private void CambiarEstado(bool activar)
        {
            if (_idSel == 0) { MostrarError(I18n.T("eh.categoria.msg.sel", "Seleccioná una categoría del listado.")); return; }
            if (!activar && !Estilo.Confirmar(this, I18n.T("eh.conf.baja.titulo", "Dar de baja"),
                    string.Format(I18n.T("eh.categoria.conf.baja", "¿Dar de baja la categoría «{0}»?"), _txtNombre.Text))) return;
            try
            {
                if (activar) _bll.Activar(MODULO, _idSel); else _bll.Baja(MODULO, _idSel);
                MostrarOk(activar ? "Categoría activada." : "Categoría dada de baja.");
                Cargar();
            }
            catch (Exception ex) { MostrarError(ex); }
        }
    }
}
