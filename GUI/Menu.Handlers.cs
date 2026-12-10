using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace GUI
{
    /// <summary>
    /// GUI.Menu — parcial de HANDLERS de navegación: cada ítem del menú abre (o trae al frente)
    /// su formulario como hijo MDI, reutilizando la instancia si ya está abierta. Sin lógica de
    /// negocio: la construcción del menú y la seguridad viven en Menu.cs; las traducciones en
    /// Menu.Idiomas.cs.
    /// </summary>
    public partial class Menu
    {
        // Inicio (rediseño 12/2026): bienvenida con accesos rápidos según el rol.
        private void panelControlToolStripMenuItem_Click(object sender, EventArgs e) => AbrirInicio();

        private InicioForm _inicioForm;
        private bool _inicioEnganchado;
        private void AbrirInicio()
        {
            if (_lateral == null) return;   // sin menú lateral, se mantiene el landing vacío de siempre
            if (_inicioForm == null || _inicioForm.IsDisposed)
            {
                _inicioForm = new InicioForm(_lateral, _usuarioActivo?.Username, _usuarioActivo?.Perfil ?? _usuarioActivo?.Rol) { MdiParent = this };
            }
            if (!_inicioEnganchado) { MdiChildActivate += AlCambiarPantallaMdi; _inicioEnganchado = true; }
            if (!_inicioForm.Visible) _inicioForm.Show();
            _inicioForm.BringToFront();
            _inicioForm.Activate();
            _inicioForm.Refrescar();
        }

        /// <summary>
        /// Inicio es el "fondo" del área de trabajo: se oculta cuando se activa otra pantalla y
        /// vuelve solo cuando se cierran todas (o cuando se elige «Inicio» en el menú lateral).
        /// </summary>
        private void AlCambiarPantallaMdi(object sender, EventArgs e)
        {
            ActualizarTituloPantalla();
            if (_inicioForm == null || _inicioForm.IsDisposed) return;
            var activo = ActiveMdiChild;
            if (activo != null && activo != _inicioForm)
            {
                if (_inicioForm.Visible) _inicioForm.Hide();
            }
            else if (activo == null)
            {
                BeginInvoke(new Action(() =>
                {
                    if (IsDisposed || Disposing || !Visible || _lateral == null) return;
                    if (ActiveMdiChild == null) AbrirInicio();
                }));
            }
        }

        // ── Barra superior (rediseño): título de la pantalla activa a la izquierda, idioma a la derecha ──
        private ToolStripLabel _lblPantalla;
        private void EstilizarBarraSuperior()
        {
            if (_tsIdioma == null) return;
            _tsIdioma.AutoSize = false;
            _tsIdioma.Height = 48;
            _tsIdioma.Padding = new Padding(24, 0, 20, 0);
            _tsIdioma.BackColor = Color.White;
            _tsIdioma.Renderer = new BarraSuperiorRenderer();
            foreach (ToolStripItem it in _tsIdioma.Items) if (it is ToolStripSeparator) it.Visible = false;

            // Con alineación Right el primer ítem queda más a la derecha: combo y después la etiqueta.
            if (_cmbIdiomaMenu != null)
            {
                _cmbIdiomaMenu.Alignment = ToolStripItemAlignment.Right;
            }
            if (_lblIdioma != null)
            {
                _tsIdioma.Items.Remove(_lblIdioma);
                _tsIdioma.Items.Add(_lblIdioma);
                _lblIdioma.Alignment = ToolStripItemAlignment.Right;
                _lblIdioma.ForeColor = Estilo.Gris700;
                _lblIdioma.Margin = new Padding(0, 0, 8, 0);
            }

            _lblPantalla = new ToolStripLabel { Font = Estilo.SemiBold(13f), ForeColor = Estilo.AzulOscuro, Alignment = ToolStripItemAlignment.Left };
            _tsIdioma.Items.Insert(0, _lblPantalla);

            // Las pantallas ya no tienen barra de título: se cierran desde acá.
            _btnCerrarPantalla = new ToolStripButton
            {
                Text = "✕  " + Tx("lat.cerrarpantalla", "Cerrar pantalla"),
                Alignment = ToolStripItemAlignment.Right,
                DisplayStyle = ToolStripItemDisplayStyle.Text,
                Font = Estilo.SemiBold(9f),
                ForeColor = Estilo.CoralTexto,
                Margin = new Padding(0, 0, 24, 0),
                Visible = false
            };
            _btnCerrarPantalla.Click += (s, e) =>
            {
                var f = ActiveMdiChild;
                if (f != null && !(f is InicioForm)) f.Close();
            };
            _tsIdioma.Items.Add(_btnCerrarPantalla);   // último de los "Right" → queda a la izquierda del idioma

            PrepararAreaMdi();
            ActualizarTituloPantalla();
        }

        private ToolStripButton _btnCerrarPantalla;

        /// <summary>Retraduce la barra superior (la llama UpdateLanguage del Observer de idioma).</summary>
        private void RetraducirBarraSuperior()
        {
            if (_btnCerrarPantalla != null) _btnCerrarPantalla.Text = "✕  " + Tx("lat.cerrarpantalla", "Cerrar pantalla");
            ActualizarTituloPantalla();
        }

        private static readonly Font FuenteSeccion = Estilo.Normal(10.5f);
        private static readonly Font FuenteTituloBarra = Estilo.SemiBold(13f);
        private readonly Dictionary<Form, ToolStripItem> _seccionDe = new Dictionary<Form, ToolStripItem>();

        /// <summary>
        /// La barra superior NO repite el título de la pantalla (cada pantalla ya tiene su encabezado
        /// grande): muestra la SECCIÓN del menú en gris, como una miga de pan. Solo si la pantalla no
        /// tiene encabezado propio y no se sabe su sección, muestra su título.
        /// </summary>
        private void ActualizarTituloPantalla()
        {
            if (_lblPantalla == null) return;
            var f = ActiveMdiChild;
            ToolStripItem itemSeccion = null;
            if (f != null) _seccionDe.TryGetValue(f, out itemSeccion);
            string seccion = itemSeccion != null ? MenuLateral.Limpiar(itemSeccion.Text) : null;

            if (f == null || f is InicioForm)
                _lblPantalla.Text = "";
            else if (!string.IsNullOrEmpty(seccion))
            {
                _lblPantalla.Font = FuenteSeccion;
                _lblPantalla.ForeColor = Estilo.Gris700;
                _lblPantalla.Text = seccion;
            }
            else if (f.Controls.Find(UI.NombreEncabezado, true).Length > 0)
                _lblPantalla.Text = "";
            else
            {
                _lblPantalla.Font = FuenteTituloBarra;
                _lblPantalla.ForeColor = Estilo.AzulOscuro;
                _lblPantalla.Text = f.Text;
            }
            if (_btnCerrarPantalla != null) _btnCerrarPantalla.Visible = f != null && !(f is InicioForm);
        }

        // ── Pantallas integradas al área de trabajo (rediseño) ─────────────────────────────
        // Cada hijo MDI se muestra sin marco y ocupando toda el área a la derecha del menú, como
        // una página de la app. Las pantallas ya se acomodan solas (Dock/Anchor), así que:
        //   · se les quita el MinimumSize: si no, Windows las agranda por encima del área y
        //     aparecen barras de desplazamiento dobles y la pantalla "corrida";
        //   · nunca hay desplazamiento horizontal forzado: el ancho siempre es el del área;
        //   · si el área queda más baja que el alto mínimo que pensó el autor, aparece solo
        //     una barra vertical (como una página web).
        private MdiClient _areaMdi;
        private readonly HashSet<Form> _integradas = new HashSet<Form>();
        private readonly HashSet<Form> _mostradas = new HashSet<Form>();

        private void PrepararAreaMdi()
        {
            _areaMdi = Controls.OfType<MdiClient>().FirstOrDefault();
            if (_areaMdi == null) return;
            QuitarBorde3D(_areaMdi);
            _areaMdi.ControlAdded += (s, e) => { if (e.Control is Form f) IntegrarPantalla(f); };
            _areaMdi.Resize += (s, e) => { _reajustes.Clear(); foreach (Form f in MdiChildren) AjustarPantalla(f); };
            foreach (Form f in MdiChildren) IntegrarPantalla(f);
        }

        private void IntegrarPantalla(Form f)
        {
            if (f == null || f is InicioForm || _integradas.Contains(f)) return;
            _integradas.Add(f);
            // La pantalla se crea DENTRO del click del ítem, antes de que el menú lateral registre su
            // sección: se toma apenas termina ese click.
            _seccionDe[f] = null;
            BeginInvoke(new Action(() =>
            {
                if (f.IsDisposed || !_integradas.Contains(f)) return;
                _seccionDe[f] = _lateral?.GrupoItemActual;
                ActualizarTituloPantalla();
            }));
            f.FormBorderStyle = FormBorderStyle.None;
            f.StartPosition = FormStartPosition.Manual;
            f.WindowState = FormWindowState.Normal;
            AjustarPantalla(f);
            // El escalado automático (fuente/DPI) corre en OnLoad y vuelve a agrandar el form y su
            // MinimumSize: recién al mostrarse se toma el alto mínimo real y se reacomoda.
            f.Shown += (s, e) =>
            {
                // Sin barra de desplazamiento a nivel pantalla: el contenido (Dock/Anchor) se acomoda al
                // área y las grillas absorben la diferencia. Con AutoScroll la pantalla abría corrida
                // hacia abajo, siguiendo al control con foco.
                _mostradas.Add(f);
                AjustarPantalla(f);
                f.AutoScrollPosition = Point.Empty;
                // El foco inicial puede volver a desplazar la pantalla: se la lleva arriba de nuevo.
                f.BeginInvoke(new Action(() => { if (!f.IsDisposed) f.AutoScrollPosition = Point.Empty; }));
                ActualizarTituloPantalla();
            };
            f.TextChanged += (s, e) => { if (ActiveMdiChild == f) ActualizarTituloPantalla(); };
            // Si la pantalla se re-escala después de mostrarse (fuente/preferencias), vuelve a ocupar
            // exactamente el área: si no, el área de trabajo muestra barras y la pantalla queda cortada.
            f.SizeChanged += (s, e) =>
            {
                if (_ajustando || _areaMdi == null || !_mostradas.Contains(f)) return;
                if (f.Size == _areaMdi.ClientSize && f.Location == Point.Empty) return;
                // Tope de reintentos por si una pantalla insiste en su propio tamaño (evita un bucle).
                _reajustes.TryGetValue(f, out int n);
                if (n >= 6) return;
                _reajustes[f] = n + 1;
                BeginInvoke(new Action(() => AjustarPantalla(f)));
            };
            f.FormClosed += (s, e) => { _integradas.Remove(f); _mostradas.Remove(f); _seccionDe.Remove(f); _reajustes.Remove(f); };
        }

        private void AjustarPantalla(Form f)
        {
            if (_areaMdi == null || f == null || f.IsDisposed || f is InicioForm) return;
            if (!_integradas.Contains(f)) return;
            if (_ajustando) return;
            _ajustando = true;
            try
            {
            if (f.WindowState != FormWindowState.Normal) f.WindowState = FormWindowState.Normal;
            if (f.FormBorderStyle != FormBorderStyle.None) f.FormBorderStyle = FormBorderStyle.None;
            if (_mostradas.Contains(f))
            {
                if (!f.MinimumSize.IsEmpty) f.MinimumSize = Size.Empty;
                if (!f.MaximumSize.IsEmpty) f.MaximumSize = Size.Empty;
            }
            f.Bounds = new Rectangle(Point.Empty, _areaMdi.ClientSize);
            }
            finally { _ajustando = false; }
        }

        private bool _ajustando;
        private readonly Dictionary<Form, int> _reajustes = new Dictionary<Form, int>();

        // Saca el borde hundido (3D) que Windows le pone al área MDI.
        private const int GWL_EXSTYLE = -20;
        private const int WS_EX_CLIENTEDGE = 0x200;
        private const uint SWP_FLAGS = 0x0001 | 0x0002 | 0x0004 | 0x0010 | 0x0020; // NOSIZE|NOMOVE|NOZORDER|NOACTIVATE|FRAMECHANGED

        [DllImport("user32.dll")] private static extern int GetWindowLong(IntPtr hWnd, int nIndex);
        [DllImport("user32.dll")] private static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);
        [DllImport("user32.dll")] private static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int x, int y, int cx, int cy, uint flags);

        private static void QuitarBorde3D(MdiClient c)
        {
            try
            {
                int ex = GetWindowLong(c.Handle, GWL_EXSTYLE);
                if ((ex & WS_EX_CLIENTEDGE) == 0) return;
                SetWindowLong(c.Handle, GWL_EXSTYLE, ex & ~WS_EX_CLIENTEDGE);
                SetWindowPos(c.Handle, IntPtr.Zero, 0, 0, 0, 0, SWP_FLAGS);
            }
            catch { }
        }

        private void bitSistemaToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is Bitacora b) { b.SeleccionarTab("sistema"); b.BringToFront(); return; }
            }
            new Bitacora("sistema") { MdiParent = this }.Show();
        }

        private void bitNegocioToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is Bitacora b) { b.SeleccionarTab("negocio"); b.BringToFront(); return; }
            }
            new Bitacora("negocio") { MdiParent = this }.Show();
        }

        private void reporteJornadaToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is ReporteJornadaForm) { hijo.BringToFront(); return; }
            }
            new ReporteJornadaForm(_usuarioActivo?.Permisos) { MdiParent = this }.Show();
        }

        /// <summary>
        /// Abre Gestión de Usuarios como hijo MDI. Accesible solo para Administrador.
        /// </summary>
        private void usuariosToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is Usuarios) { hijo.BringToFront(); return; }
            }
            new Usuarios { MdiParent = this }.Show();
        }

        // Abre el panel de Administración de Usuarios (ABM de datos no sensibles + cambiar rol + historial).
        private void AdminUsuarios_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is AdministracionUsuariosForm) { hijo.BringToFront(); return; }
            }
            new AdministracionUsuariosForm { MdiParent = this }.Show();
        }

        /// <summary>
        /// Abre el Gestor de Perfiles y Permisos como hijo MDI — T04 Composite Pattern.
        /// Accesible solo para Administrador.
        /// </summary>
        private void perfilesToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is GestorPermisos) { hijo.BringToFront(); return; }
            }
            new GestorPermisos { MdiParent = this }.Show();
        }

        private void idiomasToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is FormIdiomas) { hijo.BringToFront(); return; }
            }
            new FormIdiomas { MdiParent = this }.Show();
        }

        private void historialUsuariosToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is VersionHistorialForm) { hijo.BringToFront(); return; }
            }
            new VersionHistorialForm { MdiParent = this }.Show();
        }

        private void backupToolStripMenuItem_Click(object sender, EventArgs e)
        {
            // Rediseño 12/2026: pantalla integrada (antes, diálogo modal de 500 px).
            foreach (Form hijo in this.MdiChildren)
                if (hijo is BackupForm) { hijo.BringToFront(); hijo.Activate(); return; }
            new BackupForm { MdiParent = this }.Show();
        }

        /// <summary>
        /// Abre el módulo de Prendas como hijo MDI.
        /// </summary>
        private void experienciasToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is Experiencias) { hijo.BringToFront(); return; }
            }
            new Experiencias { MdiParent = this }.Show();
        }

        /// <summary>
        /// Abre el módulo de Clientes como hijo MDI. Accesible para Vendedor.
        /// </summary>
        private void clientesToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is Clientes) { hijo.BringToFront(); return; }
            }
            var f = new Clientes { MdiParent = this };
            // "Renovar" desde la ficha del cliente abre Nueva contratación (modo renovación) con ese cliente.
            f.SolicitaRenovar += idCli => AbrirNuevaContratacionPara(idCli);
            f.Show();
        }

        /// <summary>
        /// Abre el módulo de Planes de Suscripción como hijo MDI.
        /// </summary>
        private void planesToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is Planes) { hijo.BringToFront(); return; }
            }
            new Planes { MdiParent = this }.Show();
        }

        /// <summary>
        /// Abre el módulo de Pedidos de Venta como hijo MDI. Accesible para Vendedor.
        /// </summary>
        private void reservasToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is Reservas) { hijo.BringToFront(); return; }
            }
            var f = new Reservas { MdiParent = this };
            // Continuidad comercial: «Ir a contratación» desde Reservas abre PN01 con el cliente cargado.
            f.SolicitaContratar += idCli => AbrirNuevaContratacionPara(idCli);
            f.Show();
        }

        /// <summary>
        /// COMPATIBILIDAD: "Reservas realizadas" se unificó dentro del módulo «Reservas» como la pestaña
        /// "Asistencia y valoración". El ítem ya no figura en el menú, pero el handler se conserva
        /// (sigue suscrito desde el Designer) redirigiendo al form unificado para no dejar un click muerto.
        /// </summary>
        private void reservasRealizadasToolStripMenuItem_Click(object sender, EventArgs e)
            => reservasToolStripMenuItem_Click(sender, e);

        private void integridadToolStripMenuItem_Click(object sender, EventArgs e)
        {
            foreach (Form hijo in this.MdiChildren)
            {
                if (hijo is DiagnosticoIntegridadForm) { hijo.BringToFront(); return; }
            }
            new DiagnosticoIntegridadForm { MdiParent = this }.Show();
        }
    }
}
