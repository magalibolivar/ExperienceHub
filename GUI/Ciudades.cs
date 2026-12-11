using System;
using System.Drawing;
using System.Windows.Forms;
using Servicios.Multiidioma;

namespace GUI
{
    /// <summary>Módulo de gestión de Ciudades (code-only).</summary>
    public class Ciudades : FormBase, IIdiomaObserver
    {
        private readonly BLL.Ciudad _bll = new BLL.Ciudad();
        private const string MODULO = "Ciudades";

        private DataGridView _grid;
        private TextBox _txtNombre, _txtProvincia;
        private Label _lblFormTitulo;
        private int _idSel;   // siempre = la fila seleccionada (0 = alta nueva); lo mantiene _sel
        private SincronizadorSeleccion<BE.Ciudad> _sel;

        public Ciudades()
        {
            Text = "Ciudades"; Size = new Size(880, 520); BackColor = Estilo.Lienzo;
            MinimumSize = new Size(720, 440);
            ConstruirUI();
        }

        private void ConstruirUI()
        {
            _grid = UI.Grilla();
            _sel = new SincronizadorSeleccion<BE.Ciudad>(_grid, x => x.IdCiudad, MostrarEnPanel, LimpiarPanel);
            UI.ConectarEstadoVacio(_grid, "No hay ciudades cargadas todavía.\nCreá la primera con «Guardar».", "eh.empty.ciudades");

            var panel = UI.PanelEdicion(330);
            _lblFormTitulo = new Label { Dock = DockStyle.Top, Height = 30, Text = "Nueva ciudad", Tag = "eh.ciu.form.nueva",
                                         Font = Estilo.SemiBold(12f), ForeColor = Estilo.AzulOscuro, TextAlign = ContentAlignment.MiddleLeft };
            _txtNombre = new TextBox();
            _txtProvincia = new TextBox();

            var campos = UI.GrillaCampos(100);
            UI.Seccion(campos, "Datos", "eh.sec.datos");
            UI.Campo(campos, "Nombre",    _txtNombre,    true,  "eh.lbl.nombre");
            UI.Campo(campos, "Provincia", _txtProvincia, false, "eh.lbl.provincia");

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

            var header = UI.Encabezado("Ciudades",
                "Catálogo de ciudades donde se ofrecen las experiencias.",
                "eh.frm.ciudades", "eh.ciu.header.desc");

            Controls.Add(_grid);
            Controls.Add(panel);
            Controls.Add(barra);
            Controls.Add(header);
        }

        public void UpdateLanguage(Idioma idioma) => Traducir();
        private void Traducir() { this.Text = I18n.T("eh.frm.ciudades", this.Text); I18n.TraducirControles(this); }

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
                    () => UI.Columnas(_grid, ("Nombre", 42), ("Provincia", 43), ("Estado", 15)));
            }
            catch (Exception ex) { MostrarError(ex); }
        }

        // Lo llama SOLO el sincronizador, con la entidad de la fila seleccionada.
        private void MostrarEnPanel(BE.Ciudad c)
        {
            _idSel = c.IdCiudad; _txtNombre.Text = c.Nombre; _txtProvincia.Text = c.Provincia;
            if (_lblFormTitulo != null) _lblFormTitulo.Text = I18n.T("eh.lbl.editar", "Editar: ") + c.Nombre;
        }

        // «Nueva»: sin fila seleccionada y panel vacío (el sincronizador llama a LimpiarPanel).
        private void Limpiar() => _sel.Deseleccionar();

        private void LimpiarPanel()
        {
            _idSel = 0; _txtNombre.Clear(); _txtProvincia.Clear();
            if (_lblFormTitulo != null) _lblFormTitulo.Text = "Nueva ciudad";
        }

        private void Guardar()
        {
            if (string.IsNullOrWhiteSpace(_txtNombre.Text)) { MostrarError(I18n.T("eh.ciudad.msg.nombre", "Ingresá el nombre de la ciudad.")); return; }
            try
            {
                var c = new BE.Ciudad { IdCiudad = _idSel, Nombre = _txtNombre.Text.Trim(), Provincia = _txtProvincia.Text.Trim(), Estado = true };
                bool esAlta = _idSel == 0;
                if (esAlta) _bll.Alta(MODULO, c); else _bll.Modificar(MODULO, c);   // el alta completa c.IdCiudad
                MostrarOk(esAlta ? "Ciudad creada." : "Ciudad actualizada.");
                Cargar(c.IdCiudad);   // vuelve a seleccionar la entidad guardada, no la primera fila
            }
            catch (Exception ex) { MostrarError(ex); }
        }

        private void CambiarEstado(bool activar)
        {
            if (_idSel == 0) { MostrarError(I18n.T("eh.ciudad.msg.sel", "Seleccioná una ciudad del listado.")); return; }
            if (!activar && !Estilo.Confirmar(this, I18n.T("eh.conf.baja.titulo", "Dar de baja"),
                    string.Format(I18n.T("eh.ciudad.conf.baja", "¿Dar de baja la ciudad «{0}»?"), _txtNombre.Text))) return;
            try
            {
                if (activar) _bll.Activar(MODULO, _idSel); else _bll.Baja(MODULO, _idSel);
                MostrarOk(activar ? "Ciudad activada." : "Ciudad dada de baja.");
                Cargar();
            }
            catch (Exception ex) { MostrarError(ex); }
        }
    }
}
