using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.Linq;
using System.Windows.Forms;

namespace GUI
{
    /// <summary>
    /// Inicio (rediseño 12/2026): pantalla de bienvenida dentro del MDI con accesos rápidos a lo
    /// que el rol del usuario puede usar, agrupados por bloque del menú. Los accesos salen del menú
    /// lateral (mismos ítems, mismos permisos y mismos textos traducidos), así que no duplica
    /// reglas ni consultas.
    /// No se maximiza: ocupa el área MDI a mano, para que las demás pantallas sigan abriéndose
    /// en su tamaño normal (con su barra de título y su botón de cerrar).
    /// </summary>
    internal sealed class InicioForm : Form
    {
        private static readonly Font FHola = Estilo.SemiBold(22f);
        private static readonly Font FFecha = Estilo.Normal(10f);
        private static readonly Font FSub = Estilo.Normal(10.5f);
        private static readonly Font FSeccion = Estilo.SemiBold(11.5f);
        private static readonly Font FVacio = Estilo.Normal(10f);
        private static readonly Font FIconoKpi = new Font("Segoe MDL2 Assets", 13f);   // compartida (no se crea una por tarjeta)

        private readonly MenuLateral _menu;
        private readonly string _usuario;
        private readonly string _rol;
        private readonly FlowLayoutPanel _accesos;
        private readonly FlowLayoutPanel _kpis;   // indicadores del día (diseño de Claude Design)
        private readonly Label _lblHola, _lblFecha, _lblSub;
        private readonly List<Label> _titulos = new List<Label>();
        private MdiClient _cliente;

        public InicioForm(MenuLateral menu, string usuario, string rol)
        {
            _menu = menu;
            _usuario = usuario;
            _rol = rol;

            Text = I18n.T("inicio.titulo", "Inicio");
            FormBorderStyle = FormBorderStyle.None;
            ControlBox = false;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            BackColor = Estilo.Lienzo;
            Padding = new Padding(40, 26, 24, 8);

            _lblFecha = new Label { Dock = DockStyle.Top, Height = 24, Font = FFecha, ForeColor = Estilo.Gris700, AutoEllipsis = true };
            _lblHola = new Label { Dock = DockStyle.Top, Height = 46, Font = FHola, ForeColor = Estilo.AzulOscuro, AutoEllipsis = true };
            _lblSub = new Label { Dock = DockStyle.Top, Height = 26, Font = FSub, ForeColor = Estilo.Gris700, AutoEllipsis = true };
            var espacio = new Panel { Dock = DockStyle.Top, Height = 14, BackColor = Estilo.Lienzo };
            _accesos = new FlowLayoutPanel { Dock = DockStyle.Fill, AutoScroll = true, BackColor = Estilo.Lienzo, Padding = new Padding(0, 4, 0, 16) };
            _accesos.Resize += (s, e) => AjustarTitulos();
            _kpis = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 0, WrapContents = false, AutoScroll = false,
                                          BackColor = Estilo.Lienzo, Padding = new Padding(0, 12, 0, 0) };
            _kpis.Resize += (s, e) => AnchoIndicadores();

            Controls.Add(_accesos);
            Controls.Add(espacio);
            Controls.Add(_kpis);
            Controls.Add(_lblSub);
            Controls.Add(_lblHola);
            Controls.Add(_lblFecha);

            if (_menu != null) _menu.Reconstruido += Refrescar;
            VisibleChanged += (s, e) => { if (Visible) Ajustar(); };
        }

        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            _cliente = MdiParent?.Controls.OfType<MdiClient>().FirstOrDefault();
            if (_cliente != null) _cliente.Resize += AlRedimensionarCliente;
            Ajustar();
            Refrescar();
        }

        private void AlRedimensionarCliente(object sender, EventArgs e) => Ajustar();

        /// <summary>Ocupa toda el área de trabajo MDI (a la derecha del menú, debajo de la barra superior).</summary>
        private void Ajustar()
        {
            if (_cliente == null || IsDisposed || WindowState != FormWindowState.Normal) return;
            Bounds = new Rectangle(Point.Empty, _cliente.ClientSize);
        }

        protected override void OnFormClosed(FormClosedEventArgs e)
        {
            if (_menu != null) _menu.Reconstruido -= Refrescar;
            if (_cliente != null) _cliente.Resize -= AlRedimensionarCliente;
            base.OnFormClosed(e);
        }

        public void Refrescar()
        {
            if (IsDisposed) return;
            string fecha = FechaEnIdioma(DateTime.Today);
            if (fecha.Length > 0) fecha = char.ToUpper(fecha[0]) + fecha.Substring(1);
            _lblFecha.Text = string.IsNullOrEmpty(_rol) ? fecha : fecha + "  ·  " + _rol;
            _lblHola.Text = string.Format(I18n.T("inicio.hola", "¡Hola, {0}!"), string.IsNullOrEmpty(_usuario) ? "" : _usuario);
            _lblSub.Text = I18n.T("inicio.sub", "¿Por dónde empezamos? Ves solo las pantallas que tu rol tiene habilitadas.");
            ArmarIndicadores();

            _accesos.SuspendLayout();
            var viejos = new List<Control>();
            foreach (Control c in _accesos.Controls) viejos.Add(c);
            _accesos.Controls.Clear();
            foreach (var c in viejos) c.Dispose();
            _titulos.Clear();

            var grupos = _menu != null
                ? _menu.AccesosPorGrupo()
                : new List<KeyValuePair<ToolStripMenuItem, List<ToolStripMenuItem>>>();
            bool primero = true;
            foreach (var g in grupos)
            {
                string titulo = g.Key != null ? MenuLateral.Limpiar(g.Key.Text) : I18n.T("inicio.otros", "Más");
                var lbl = new Label
                {
                    Text = titulo, AutoSize = false, Height = primero ? 30 : 42, Width = AnchoTitulo(),
                    Font = FSeccion, ForeColor = Estilo.AzulOscuro, TextAlign = ContentAlignment.BottomLeft,
                    Margin = new Padding(0, 0, 0, 10), BackColor = Estilo.Lienzo
                };
                _accesos.Controls.Add(lbl);
                _accesos.SetFlowBreak(lbl, true);
                _titulos.Add(lbl);

                Control ultimo = null;
                foreach (var it in g.Value)
                {
                    var t = new TarjetaAcceso(it);
                    _accesos.Controls.Add(t);
                    ultimo = t;
                }
                if (ultimo != null) _accesos.SetFlowBreak(ultimo, true);
                primero = false;
            }
            if (grupos.Count == 0)
                _accesos.Controls.Add(new Label { AutoSize = true, Text = I18n.T("inicio.sinaccesos", "No tenés pantallas habilitadas. Consultá con un Administrador."), ForeColor = Estilo.Gris700, Font = FVacio });
            _accesos.ResumeLayout();
        }

        // ── Indicadores del día ────────────────────────────────────────────────────────────
        // Cuatro números de lo que pide atención hoy. Se calculan con consultas que la BLL ya tiene
        // (no hay consultas nuevas) y se muestran solo si el rol tiene la pantalla correspondiente.
        // Un clic en la tarjeta abre esa pantalla.
        private void ArmarIndicadores()
        {
            _kpis.SuspendLayout();
            var viejos = _kpis.Controls.Cast<Control>().ToList();
            _kpis.Controls.Clear();
            foreach (var c in viejos) c.Dispose();

            var items = (_menu != null ? _menu.AccesosPorGrupo() : new List<KeyValuePair<ToolStripMenuItem, List<ToolStripMenuItem>>>())
                        .SelectMany(g => g.Value).ToList();
            ToolStripMenuItem Item(string nombreOTag) =>
                items.FirstOrDefault(i => i.Name == nombreOTag || (i.Tag as string) == nombreOTag);

            List<BE.Reserva> reservas = null;
            List<BE.Reserva> Reservas()
            {
                if (reservas == null)
                {
                    try { reservas = new BLL.Reserva().ObtenerTodos(); }
                    catch (Exception ex) { System.Diagnostics.Trace.TraceError("[Inicio.KPI] " + ex.Message); reservas = new List<BE.Reserva>(); }
                }
                return reservas;
            }

            if (PermisosGui.Permite(BE.Patentes.Reservas))
                Agregar("\uE787", I18n.T("inicio.kpi.hoy", "Reservas de hoy"), I18n.T("inicio.kpi.hoy.sub", "confirmadas"),
                    () => Reservas().Count(r => r.Estado == BE.EstadoReserva.Confirmada
                                             && r.FechaHoraExperiencia.HasValue && r.FechaHoraExperiencia.Value.Date == DateTime.Today),
                    Item("reservasToolStripMenuItem"));

            if (PermisosGui.Permite(BE.Patentes.ReservasRealizadas))
                Agregar("\uE73E", I18n.T("inicio.kpi.asistencia", "Pendientes de asistencia"), I18n.T("inicio.kpi.asistencia.sub", "experiencias ya realizadas"),
                    () => Reservas().Count(r => r.Estado == BE.EstadoReserva.Confirmada
                                             && r.FechaHoraExperiencia.HasValue && r.FechaHoraExperiencia.Value < DateTime.Now),
                    Item("reservasRealizadasToolStripMenuItem") ?? Item("reservasToolStripMenuItem"));

            if (PermisosGui.Permite(BE.Patentes.ListaEspera))
                Agregar("\uE823", I18n.T("inicio.kpi.ofertas", "Ofertas de lista de espera"), I18n.T("inicio.kpi.ofertas.sub", "vigentes, esperan respuesta"),
                    () => new BLL.ListaEspera().ObtenerOfertasVigentes().Count, Item("mnu.cat.listaespera"));

            if (PermisosGui.Permite(BE.Patentes.ContratacionVenta))
                Agregar("\uE8C7", I18n.T("inicio.kpi.formalizar", "Para formalizar"), I18n.T("inicio.kpi.formalizar.sub", "contrataciones ya cobradas"),
                    () => new BLL.Contratacion().ObtenerPagadas().Count, Item("mnu.cat.formalizar"));

            _kpis.Height = _kpis.Controls.Count > 0 ? 116 : 0;
            AnchoIndicadores();
            _kpis.ResumeLayout();
        }

        // Las tarjetas se reparten el ancho disponible (entre 170 y 280 px) para que entren todas.
        private void AnchoIndicadores()
        {
            int n = _kpis.Controls.Count;
            if (n == 0) return;
            int disp = _kpis.ClientSize.Width - _kpis.Padding.Horizontal - 24;
            int w = Math.Max(170, Math.Min(280, (disp - 14 * (n - 1)) / n));
            foreach (Control c in _kpis.Controls) if (c.Width != w) c.Width = w;
        }

        private void Agregar(string glifo, string titulo, string detalle, Func<int> valor, ToolStripMenuItem destino)
        {
            string numero;
            try { numero = valor().ToString(); }
            catch (Exception ex) { System.Diagnostics.Trace.TraceError("[Inicio.KPI] " + ex.Message); numero = "—"; }

            var card = new TarjetaPanel { Size = new Size(260, 100), Radio = 14, BackColor = Estilo.Lienzo,
                                          Margin = new Padding(0, 0, 14, 0), Padding = new Padding(16, 12, 12, 10),
                                          Cursor = destino != null ? Cursors.Hand : Cursors.Default };
            var icono = new Label { Text = glifo, Font = FIconoKpi, ForeColor = Estilo.CoralTexto,
                                    BackColor = Estilo.Durazno, TextAlign = ContentAlignment.MiddleCenter,
                                    Size = new Size(34, 34), Location = new Point(card.Width - 34 - 14, 40),
                                    Anchor = AnchorStyles.Top | AnchorStyles.Right };
            var lblTit = new Label { Text = titulo, Font = Estilo.Normal(9f), ForeColor = Estilo.Gris700, AutoEllipsis = true,
                                     Location = new Point(16, 14), Size = new Size(card.Width - 30, 20), BackColor = Color.White,
                                     Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
            var lblNum = new Label { Text = numero, Font = Estilo.SemiBold(20f), ForeColor = Estilo.AzulOscuro,
                                     Location = new Point(14, 36), Size = new Size(card.Width - 30 - 48, 34), BackColor = Color.White,
                                     Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
            var lblDet = new Label { Text = detalle, Font = Estilo.Normal(8.5f), ForeColor = Estilo.Gris700, AutoEllipsis = true,
                                     Location = new Point(16, 72), Size = new Size(card.Width - 30 - 48, 18), BackColor = Color.White,
                                     Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
            card.Controls.Add(icono); card.Controls.Add(lblTit); card.Controls.Add(lblNum); card.Controls.Add(lblDet);
            if (destino != null)
            {
                EventHandler abrir = (s, e) => destino.PerformClick();
                card.Click += abrir;
                foreach (Control c in card.Controls) { c.Click += abrir; c.Cursor = Cursors.Hand; }
            }
            _kpis.Controls.Add(card);
        }

        // La fecha sigue al idioma elegido (Observer): ES/PT/EN/RU con su formato natural.
        private static string FechaEnIdioma(DateTime d)
        {
            string cod = (Servicios.Multiidioma.GestorIdioma.IdiomaActual?.Id ?? "ES").Trim().ToUpperInvariant();
            try
            {
                switch (cod)
                {
                    case "EN": return d.ToString("dddd, MMMM d", new CultureInfo("en-US"));
                    case "PT": return d.ToString("dddd, d 'de' MMMM", new CultureInfo("pt-BR"));
                    case "RU": return d.ToString("dddd, d MMMM", new CultureInfo("ru-RU"));
                }
            }
            catch { }
            return d.ToString("dddd d 'de' MMMM", new CultureInfo("es-AR"));
        }

        private int AnchoTitulo() => Math.Max(200, _accesos.ClientSize.Width - _accesos.Padding.Horizontal - 24);

        private void AjustarTitulos()
        {
            int w = AnchoTitulo();
            foreach (var l in _titulos) if (!l.IsDisposed) l.Width = w;
        }
    }
}
