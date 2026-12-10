using System;
using System.Collections.Generic;
using System.Data;
using System.Drawing;
using System.Windows.Forms;
using Servicios.Multiidioma;

namespace GUI
{
    /// <summary>
    /// Administración de Usuarios (ABM de datos administrativos NO sensibles).
    ///
    /// Panel de EDICIÓN de datos del usuario, complementario al panel "Gestión de Usuarios"
    /// (que concentra las operaciones de cuenta: alta, reset de contraseña, desbloqueo,
    /// archivado y purga). Acá se:
    ///   • busca/filtra por nombre, apellido o email (datos NO sensibles),
    ///   • modifica nombre, apellido, nombre de usuario, fecha de nacimiento y email,
    ///   • cambia el rol del usuario (con validación de "último administrador"),
    ///   • consulta el Historial de Cambios (campo / valor anterior / valor nuevo / quién / cuándo).
    ///
    /// La contraseña NUNCA se edita ni se muestra desde acá. Todas las operaciones quedan
    /// registradas en bitácora y en el Historial de Cambios (Memento) vía la BLL.
    /// </summary>
    public class AdministracionUsuariosForm : FormBase, IIdiomaObserver
    {
        protected override Label MensajeLabel => _lblMensaje;

        private readonly BLL.Usuario _usuarioBLL = new BLL.Usuario();
        private readonly BLL.Familia _familiaBLL = new BLL.Familia();

        private DataGridView _dgv;
        private TextBox  _txtBuscar, _txtNombre, _txtApellido, _txtUsername, _txtEmail;
        private DateTimePicker _dtpNacimiento;
        private ComboBox _cmbRol;
        private Button   _btnBuscar, _btnNuevo, _btnGuardar, _btnCambiarRol, _btnHistorial, _btnRefrescar, _btnCerrar;
        private Label    _lblTitulo, _lblBuscar, _lblNombre, _lblApellido, _lblUsername, _lblEmail,
                         _lblNacimiento, _lblRol, _lblMensaje, _lblDatos;
        private Panel    _panelHeader, _panelEdicion;

        private List<BE.Usuario> _usuarios = new List<BE.Usuario>();
        private int  _idSeleccionado = 0;
        private bool _modoAlta = false;   // true mientras se cargan los datos de un usuario NUEVO

        private static readonly Color RosaPrimario = Color.FromArgb(255, 140, 66);
        private static readonly Color RosaOscuro   = Color.FromArgb(255, 107, 107);
        private static readonly Color PanelClaro   = Color.FromArgb(248, 250, 252);

        public AdministracionUsuariosForm() { ConstruirUI(); }

        // ── Ciclo de vida ────────────────────────────────────────────────────────
        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            GestorIdioma.SuscribirObservador(this);
            Traducir();
            CargarRoles();
            CargarUsuarios();
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            GestorIdioma.DesuscribirObservador(this);
            base.OnFormClosing(e);
        }

        public void UpdateLanguage(Idioma idioma) { Traducir(); CargarUsuarios(); }

        private string T(string key, string fallback)
        {
            var t = Traductor.ObtenerTraducciones(GestorIdioma.IdiomaActual);
            return t.ContainsKey(key) ? t[key].Texto : fallback;
        }

        private void Traducir()
        {
            this.Text            = T("frm.adminusuarios",      "Administración de Usuarios");
            _lblTitulo.Text      = T("lbl.adminusr.titulo",    "Administración de Usuarios");
            _lblBuscar.Text      = T("lbl.adminusr.buscar",    "Buscar (nombre, apellido o email):");
            _btnBuscar.Text      = UI.SinIcono(T("btn.adminusr.buscar",    "🔍 Buscar"));
            _btnRefrescar.Text   = UI.SinIcono(T("btn.adminusr.refrescar", "↻ Ver todos"));
            _btnNuevo.Text       = UI.SinIcono(T("btn.adminusr.nuevo",     "➕ Nuevo usuario"));
            _lblDatos.Text       = T("lbl.adminusr.datos",     "Datos del usuario seleccionado");
            _lblNombre.Text      = T("lbl.adminusr.nombre",    "Nombre:");
            _lblApellido.Text    = T("lbl.adminusr.apellido",  "Apellido:");
            _lblUsername.Text    = T("lbl.adminusr.username",  "Nombre de usuario:");
            _lblEmail.Text       = T("lbl.adminusr.email",     "Email:");
            _lblNacimiento.Text  = T("lbl.adminusr.nacimiento","Fecha de nacimiento:");
            _lblRol.Text         = T("lbl.adminusr.rol",       "Rol:");
            _btnGuardar.Text     = UI.SinIcono(T("btn.adminusr.guardar",   "💾 Guardar cambios"));
            _btnCambiarRol.Text  = UI.SinIcono(T("btn.adminusr.cambiarrol","🔁 Cambiar rol"));
            _btnHistorial.Text   = UI.SinIcono(T("btn.adminusr.historial", "📜 Ver historial de cambios"));
            _btnCerrar.Text      = UI.SinIcono(T("btn.permisos.cerrar",    "Cerrar"));
            TraducirHeaders();
        }

        private void TraducirHeaders()
        {
            if (_dgv.Columns.Count == 0) return;
            void RH(string col, string clave, string fb)
            {
                if (_dgv.Columns.Contains(col)) _dgv.Columns[col].HeaderText = T(clave, fb);
            }
            RH("Username", "col.usr.username", "Usuario");
            RH("Nombre",   "col.adminusr.nombre",   "Nombre");
            RH("Apellido", "col.adminusr.apellido", "Apellido");
            RH("Email",    "col.adminusr.email",    "Email");
            RH("Perfil",   "col.usr.perfil",        "Rol");
        }

        // ── Carga ─────────────────────────────────────────────────────────────────
        private void CargarRoles()
        {
            try
            {
                var roles = _familiaBLL.ObtenerRoles();
                var items = new List<RolItem>();
                foreach (var r in roles) items.Add(new RolItem(r, TraductorPerfil.Nombre(r)));
                _cmbRol.DataSource    = items;
                _cmbRol.DisplayMember = "Label";
                _cmbRol.ValueMember   = "Value";
                _cmbRol.SelectedIndex = -1;
            }
            catch (Exception ex)
            {
                System.Diagnostics.Trace.TraceError("[AdministracionUsuariosForm.CargarRoles] " + ex.Message);
            }
        }

        private void CargarUsuarios(string filtro = null)
        {
            try
            {
                _usuarios = string.IsNullOrWhiteSpace(filtro)
                    ? _usuarioBLL.ObtenerTodos()
                    : _usuarioBLL.Buscar(filtro);

                var tabla = new DataTable();
                tabla.Columns.Add("ID",       typeof(int));
                tabla.Columns.Add("Username", typeof(string));
                tabla.Columns.Add("Nombre",   typeof(string));
                tabla.Columns.Add("Apellido", typeof(string));
                tabla.Columns.Add("Email",    typeof(string));
                tabla.Columns.Add("Perfil",   typeof(string));
                foreach (var u in _usuarios)
                    tabla.Rows.Add(u.Id, u.Username, u.Nombre, u.Apellido, u.Email,
                                   TraductorPerfil.Nombre(u.Perfil));

                _dgv.DataSource = tabla;
                if (_dgv.Columns.Contains("ID")) _dgv.Columns["ID"].Visible = false;
                // El email es más largo que el resto: darle más ancho relativo para que no se trunque.
                if (_dgv.Columns.Contains("Email")) _dgv.Columns["Email"].FillWeight = 170;
                TraducirHeaders();

                _lblMensaje.ForeColor = Color.DarkGreen;
                _lblMensaje.Text = string.Format(T("msg.adminusr.cargados", "{0} usuario(s)."), _usuarios.Count);
                LimpiarEdicion();
            }
            catch (Exception ex)
            {
                MostrarError(ex);
            }
        }

        private void DgvSelectionChanged(object sender, EventArgs e)
        {
            if (_dgv.SelectedRows.Count == 0) { LimpiarEdicion(); return; }
            int id = Convert.ToInt32(_dgv.SelectedRows[0].Cells["ID"].Value);
            var u = _usuarios.Find(x => x.Id == id);
            if (u == null) { LimpiarEdicion(); return; }

            // Seleccionar un usuario existente sale del modo alta.
            _modoAlta = false;
            _btnGuardar.Text = UI.SinIcono(T("btn.adminusr.guardar", "💾 Guardar cambios"));
            _idSeleccionado     = u.Id;
            _txtNombre.Text     = u.Nombre   ?? "";
            _txtApellido.Text   = u.Apellido ?? "";
            _txtUsername.Text   = u.Username ?? "";
            _txtEmail.Text      = u.Email    ?? "";
            if (u.FechaNacimiento.HasValue)
            {
                _dtpNacimiento.Checked = true;
                _dtpNacimiento.Value   = u.FechaNacimiento.Value;
            }
            else _dtpNacimiento.Checked = false;

            // Preseleccionar el rol actual en el combo.
            for (int i = 0; i < _cmbRol.Items.Count; i++)
                if (_cmbRol.Items[i] is RolItem ri &&
                    string.Equals(ri.Value, u.Perfil, StringComparison.OrdinalIgnoreCase))
                { _cmbRol.SelectedIndex = i; break; }

            HabilitarEdicion(true);
        }

        private void LimpiarEdicion()
        {
            _idSeleccionado = 0;
            _modoAlta = false;
            _txtNombre.Text = _txtApellido.Text = _txtUsername.Text = _txtEmail.Text = "";
            _dtpNacimiento.Checked = false;
            _cmbRol.SelectedIndex = -1;
            HabilitarEdicion(false);
            if (_btnGuardar != null) _btnGuardar.Text = UI.SinIcono(T("btn.adminusr.guardar", "💾 Guardar cambios"));
        }

        private void HabilitarEdicion(bool on)
        {
            _txtNombre.Enabled = _txtApellido.Enabled = _txtUsername.Enabled = on;
            _txtEmail.Enabled  = _dtpNacimiento.Enabled = _cmbRol.Enabled = on;
            _btnGuardar.Enabled = _btnCambiarRol.Enabled = _btnHistorial.Enabled = on;
        }

        // ── Acciones ────────────────────────────────────────────────────────────────

        // Entra en modo "alta": habilita los campos vacíos para cargar un usuario NUEVO.
        // La contraseña la genera la BLL y se exporta a un archivo (no se ingresa acá).
        private void ModoAlta()
        {
            _dgv.ClearSelection();   // dispara LimpiarEdicion; luego activamos el modo alta
            _modoAlta = true;
            _idSeleccionado = 0;
            _txtNombre.Text = _txtApellido.Text = _txtUsername.Text = _txtEmail.Text = "";
            _dtpNacimiento.Checked = false;
            _cmbRol.SelectedIndex = _cmbRol.Items.Count > 0 ? 0 : -1;
            HabilitarEdicion(true);
            _btnCambiarRol.Enabled = false;   // el rol se elige en el alta; "cambiar rol" es para existentes
            _btnHistorial.Enabled  = false;
            _btnGuardar.Text = UI.SinIcono(T("btn.adminusr.crear", "💾 Crear usuario"));
            _lblMensaje.ForeColor = System.Drawing.Color.DimGray;
            _lblMensaje.Text = T("msg.adminusr.modoalta", "Cargá los datos del nuevo usuario y presioná Crear.");
            _txtNombre.Focus();
        }

        // Guarda: crea (modo alta) o actualiza (usuario seleccionado). En edición, "Guardar cambios"
        // persiste TANTO los datos administrativos COMO el rol si cambió (el botón "Cambiar rol" queda
        // como atajo). Así no hay confusión de "cambié el rol pero no se guardó".
        private void Guardar()
        {
            if (_modoAlta) { Alta(); return; }
            if (_idSeleccionado == 0) return;

            var actual = _usuarios.Find(x => x.Id == _idSeleccionado);
            string rolSel = (_cmbRol.SelectedItem as RolItem)?.Value;
            try
            {
                bool huboCambio = false;
                DateTime? fnac = _dtpNacimiento.Checked ? (DateTime?)_dtpNacimiento.Value.Date : null;

                // Datos administrativos (si no cambió nada, la BLL lanza 'sin_cambios' y lo ignoramos).
                try
                {
                    _usuarioBLL.Modificar(this.Text, _idSeleccionado,
                        _txtNombre.Text, _txtApellido.Text, _txtUsername.Text, fnac, _txtEmail.Text);
                    huboCambio = true;
                }
                catch (BE.AppException ex) when (ex.Clave == "err.bll.usuario.sin_cambios") { }

                // Rol (solo si el seleccionado difiere del actual).
                if (!string.IsNullOrWhiteSpace(rolSel) && actual != null
                    && !string.Equals(rolSel, actual.Perfil, StringComparison.OrdinalIgnoreCase))
                {
                    _usuarioBLL.CambiarRol(this.Text, _idSeleccionado, rolSel);
                    GUI.Menu.RefrescarSeguridadAbierta();
                    huboCambio = true;
                }

                if (!huboCambio)
                { MostrarError(T("err.bll.usuario.sin_cambios", "No hay cambios para guardar.")); return; }

                MostrarOk(T("msg.adminusr.guardado", "Datos del usuario actualizados correctamente."));
                CargarUsuarios(_txtBuscar.Text);
            }
            catch (Exception ex) { MostrarError(ex); }
        }

        // Alta de un usuario nuevo con sus datos administrativos. La BLL genera la contraseña,
        // la exporta a un .txt y registra en bitácora + versión base del historial.
        private void Alta()
        {
            string rol = (_cmbRol.SelectedItem as RolItem)?.Value;
            if (string.IsNullOrWhiteSpace(rol))
            { MostrarError(T("err.adminusr.rol_vacio", "Seleccioná un rol.")); return; }
            try
            {
                DateTime? fnac = _dtpNacimiento.Checked ? (DateTime?)_dtpNacimiento.Value.Date : null;
                string ruta = _usuarioBLL.Alta(this.Text, _txtUsername.Text, rol,
                    _txtNombre.Text, _txtApellido.Text, fnac, _txtEmail.Text);
                _modoAlta = false;
                _btnGuardar.Text = UI.SinIcono(T("btn.adminusr.guardar", "💾 Guardar cambios"));
                CargarUsuarios();
                MostrarOk(string.Format(
                    T("msg.adminusr.creado", "Usuario '{0}' creado. Credenciales en: {1}"),
                    _txtUsername.Text.Trim(), ruta));
            }
            catch (Exception ex) { MostrarError(ex); }
        }

        private void CambiarRol()
        {
            if (_idSeleccionado == 0) return;
            string rol = (_cmbRol.SelectedItem as RolItem)?.Value;
            if (string.IsNullOrWhiteSpace(rol))
            { MostrarError(T("err.adminusr.rol_vacio", "Seleccioná un rol.")); return; }
            try
            {
                _usuarioBLL.CambiarRol(this.Text, _idSeleccionado, rol);
                GUI.Menu.RefrescarSeguridadAbierta();   // re-aplica seguridad en vivo si tocó al usuario en sesión
                MostrarOk(T("msg.adminusr.rolcambiado", "Rol del usuario actualizado correctamente."));
                CargarUsuarios(_txtBuscar.Text);
            }
            catch (Exception ex) { MostrarError(ex); }
        }

        private void VerHistorial()
        {
            if (_idSeleccionado == 0) return;
            try { new VersionHistorialForm(_idSeleccionado).ShowDialog(this); }
            catch (Exception ex) { MostrarError(ex); }
        }

        // ── Combo de roles (valor técnico + etiqueta visible) ──────────────────────
        private class RolItem
        {
            public string Value { get; }
            public string Label { get; }
            public RolItem(string value, string label) { Value = value; Label = label; }
            public override string ToString() => Label;
        }

        // ── Construcción de UI (rediseño 12/2026) ───────────────────────────────────
        // Encabezado estándar + barra de búsqueda + grilla y panel de edición como tarjetas.
        // Todo con Dock: se adapta al área de trabajo sin barras de desplazamiento.
        private void ConstruirUI()
        {
            this.Text          = "Administración de Usuarios";
            this.Size          = new Size(900, 600);
            this.MinimumSize   = new Size(820, 540);
            this.StartPosition = FormStartPosition.CenterParent;
            this.BackColor     = Estilo.Lienzo;
            this.Font          = new Font("Segoe UI", 9f);

            // Encabezado
            _panelHeader = UI.Encabezado("Administración de Usuarios",
                "Datos personales y rol de cada usuario. La contraseña nunca se edita desde acá.",
                null, "eh.adminusr.desc");
            _lblTitulo = TituloDe(_panelHeader);

            // Barra de búsqueda
            var barra = new Panel { Dock = DockStyle.Top, Height = 70, Width = 900, BackColor = Estilo.Lienzo };
            _lblBuscar = new Label { Text = "Buscar (nombre, apellido o email):", Location = new Point(UI.GapXL, 10),
                AutoSize = true, Font = Estilo.Normal(9f), ForeColor = Estilo.Gris700 };
            _txtBuscar = new TextBox { Location = new Point(UI.GapXL, 32), Size = new Size(280, 24) };
            _txtBuscar.KeyDown += (s, e) => { if (e.KeyCode == Keys.Enter) { e.SuppressKeyPress = true; CargarUsuarios(_txtBuscar.Text); } };
            _btnBuscar    = MakeBtn("Buscar",    new Point(UI.GapXL + 292, 28), 100, "rol:secundario");
            _btnBuscar.Click += (s, e) => CargarUsuarios(_txtBuscar.Text);
            _btnRefrescar = MakeBtn("Ver todos", new Point(UI.GapXL + 400, 28), 110, "rol:secundario");
            _btnRefrescar.Click += (s, e) => { _txtBuscar.Clear(); CargarUsuarios(); };
            _btnNuevo = MakeBtn("Nuevo usuario", new Point(900 - UI.GapXL - 170, 28), 160, "rol:primario");
            _btnNuevo.Anchor = AnchorStyles.Top | AnchorStyles.Right;
            _btnNuevo.Click += (s, e) => ModoAlta();
            barra.Controls.AddRange(new Control[] { _lblBuscar, _txtBuscar, _btnBuscar, _btnRefrescar, _btnNuevo });

            // Grilla (tarjeta)
            _dgv = new DataGridView
            {
                Dock = DockStyle.Fill,
                AllowUserToAddRows = false, AllowUserToDeleteRows = false, ReadOnly = true,
                SelectionMode = DataGridViewSelectionMode.FullRowSelect, MultiSelect = false,
                RowHeadersVisible = false, AutoSizeColumnsMode = DataGridViewAutoSizeColumnsMode.Fill,
                BackgroundColor = Color.White, BorderStyle = BorderStyle.None
            };
            _dgv.SelectionChanged += DgvSelectionChanged;
            var tarjetaGrilla = new TarjetaPanel { Dock = DockStyle.Fill, Radio = 10, BackColor = Color.White, Padding = new Padding(1, 6, 1, 6) };
            tarjetaGrilla.Controls.Add(_dgv);

            // Panel de edición (tarjeta a la derecha)
            _panelEdicion = new TarjetaPanel { Dock = DockStyle.Right, Width = 316, Radio = 10, BackColor = Color.White, Padding = new Padding(16), AutoScroll = true };

            _lblDatos = new Label { Text = "Datos del usuario seleccionado", Location = new Point(16, 14),
                AutoSize = true, Font = Estilo.SemiBold(11f), ForeColor = Estilo.AzulOscuro };

            int y = 48;
            _lblNombre   = EtiquetaEd("Nombre:", ref y);
            _txtNombre   = CampoEd(ref y);
            _lblApellido = EtiquetaEd("Apellido:", ref y);
            _txtApellido = CampoEd(ref y);
            _lblUsername = EtiquetaEd("Nombre de usuario:", ref y);
            _txtUsername = CampoEd(ref y);
            _lblEmail    = EtiquetaEd("Email:", ref y);
            _txtEmail    = CampoEd(ref y);
            _lblNacimiento = EtiquetaEd("Fecha de nacimiento:", ref y);
            _dtpNacimiento = new DateTimePicker { Location = new Point(16, y), Size = new Size(266, 24),
                Format = DateTimePickerFormat.Short, ShowCheckBox = true, Checked = false,
                Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
            y += 34;
            _lblRol = EtiquetaEd("Rol:", ref y);
            _cmbRol = new ComboBox { Location = new Point(16, y), Size = new Size(266, 24),
                DropDownStyle = ComboBoxStyle.DropDownList, Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
            y += 44;

            _btnGuardar    = MakeBtn("Guardar cambios",           new Point(16, y), 266, "rol:primario");   y += 42;
            _btnCambiarRol = MakeBtn("Cambiar rol",               new Point(16, y), 266, "rol:secundario"); y += 42;
            _btnHistorial  = MakeBtn("Ver historial de cambios",  new Point(16, y), 266, "rol:secundario"); y += 44;
            _btnGuardar.Click    += (s, e) => Guardar();
            _btnCambiarRol.Click += (s, e) => CambiarRol();
            _btnHistorial.Click  += (s, e) => VerHistorial();

            _lblMensaje = new Label { Location = new Point(16, y), Size = new Size(266, 60),
                Font = Estilo.Normal(8.5f), ForeColor = Estilo.Gris700 };

            _panelEdicion.Controls.AddRange(new Control[]
            {
                _lblDatos, _lblNombre, _txtNombre, _lblApellido, _txtApellido,
                _lblUsername, _txtUsername, _lblEmail, _txtEmail,
                _lblNacimiento, _dtpNacimiento, _lblRol, _cmbRol,
                _btnGuardar, _btnCambiarRol, _btnHistorial, _lblMensaje
            });

            var cuerpo = new Panel { Dock = DockStyle.Fill, BackColor = Estilo.Lienzo, Padding = new Padding(UI.GapXL, 0, UI.GapXL, UI.GapL) };
            var separador = new Panel { Dock = DockStyle.Right, Width = UI.GapL, BackColor = Estilo.Lienzo };
            cuerpo.Controls.Add(tarjetaGrilla);
            cuerpo.Controls.Add(separador);
            cuerpo.Controls.Add(_panelEdicion);

            // "Cerrar": la pantalla se cierra desde la barra superior; se conserva el botón (sin mostrar)
            // por compatibilidad con la traducción y por si el form se abre fuera del menú.
            _btnCerrar = MakeBtn("Cerrar", new Point(0, 0), 90, "rol:secundario");
            _btnCerrar.Click += (s, e) => this.Close();

            this.Controls.Add(cuerpo);
            this.Controls.Add(barra);
            this.Controls.Add(_panelHeader);

            // Nombres para UI Automation / accesibilidad (permiten localizar los controles por AutomationId).
            _dgv.Name="dgvUsuarios"; _txtBuscar.Name="txtBuscar"; _txtNombre.Name="txtNombre";
            _txtApellido.Name="txtApellido"; _txtUsername.Name="txtUsername"; _txtEmail.Name="txtEmail";
            _cmbRol.Name="cmbRol"; _btnGuardar.Name="btnGuardar"; _btnNuevo.Name="btnNuevo";
            _btnCambiarRol.Name="btnCambiarRol"; _btnHistorial.Name="btnHistorial"; _btnBuscar.Name="btnBuscar";

            HabilitarEdicion(false);
        }

        private static Label TituloDe(Panel encabezado)
        {
            Label mayor = null;
            foreach (Control c in encabezado.Controls)
                if (c is Label l && (mayor == null || l.Font.Size > mayor.Font.Size)) mayor = l;
            return mayor ?? new Label();
        }

        private Label EtiquetaEd(string text, ref int y)
        {
            var l = new Label { Text = text, Location = new Point(16, y), AutoSize = true,
                Font = Estilo.Normal(9f), ForeColor = Estilo.Gris700 };
            y += 20;
            return l;
        }

        private TextBox CampoEd(ref int y)
        {
            var t = new TextBox { Location = new Point(16, y), Size = new Size(266, 24), MaxLength = 200,
                Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
            y += 32;
            return t;
        }

        // El estilo final (colores, borde, fuente) lo aplica Estilo según el rol al cargar el form.
        private static Button MakeBtn(string text, Point loc, int width, string rol)
        {
            return new Button { Text = text, Location = loc, Size = new Size(width, 34), AccessibleDescription = rol,
                FlatStyle = FlatStyle.Flat, Cursor = Cursors.Hand };
        }
    }
}
