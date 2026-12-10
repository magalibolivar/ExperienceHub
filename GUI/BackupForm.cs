using Servicios.Multiidioma;
using System;
using System.IO;
using System.Linq;
using System.Windows.Forms;

namespace GUI
{
    public partial class BackupForm : FormBase, IIdiomaObserver
    {
        private readonly BLL.Backup _bll = new BLL.Backup();

        // RF-06 — botón de backup de instalación limpia (creado dinámicamente)
        private Button _btnInicial;

        private static readonly string DirBackups =
            Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Backups");

        public BackupForm()
        {
            InitializeComponent();
            CrearBotonInicial();
            Redisenar();
            this.Controls.Add(UI.Encabezado("Backup y Restauración",
                "Copias de seguridad cifradas (.ehbak) y restauración de la base de datos.",
                "eh.frm.backup", "eh.bak.header.desc"));
        }

        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);   // ícono + identidad visual SUNSET + preferencias, vía FormBase
            GestorIdioma.SuscribirObservador(this);

            Traducir(GestorIdioma.IdiomaActual);
            lblRuta.Text = DirBackups;
            CargarLista();
        }

        // RF-06 — Botón "Backup de instalación limpia" (se crea antes del OnLoad para que tome el estilo global).
        private void CrearBotonInicial()
        {
            _btnInicial = new Button
            {
                Tag = "btn.backup.inicial", Text = "Backup de instalación limpia",
                AccessibleDescription = "rol:secundario", FlatStyle = FlatStyle.Flat, Cursor = Cursors.Hand
            };
            _btnInicial.Click += btnInicial_Click;
        }

        // Rediseño 12/2026 (sin tocar el Designer): pantalla integrada al área de trabajo, con la lista
        // de copias en una tarjeta y las acciones en una columna a la derecha. Antes era un diálogo
        // de 500 px con un segundo título y los botones cortados.
        private void Redisenar()
        {
            this.FormBorderStyle = FormBorderStyle.Sizable;
            this.ClientSize = new System.Drawing.Size(900, 560);
            this.BackColor = Estilo.Lienzo;
            pnlMain.BackColor = Estilo.Lienzo;
            pnlMain.Padding = new Padding(UI.GapXL, UI.Gap, UI.GapXL, UI.GapL);
            lblTitulo.Visible = false;
            pnlMain.Controls.Clear();

            // Lista de copias
            lblRutaLabel.AutoSize = false; lblRutaLabel.Dock = DockStyle.Top; lblRutaLabel.Height = 26;
            lblRutaLabel.Font = Estilo.SemiBold(10.5f); lblRutaLabel.ForeColor = Estilo.AzulOscuro;
            lblRuta.AutoSize = false; lblRuta.Dock = DockStyle.Top; lblRuta.Height = 26; lblRuta.AutoEllipsis = true;
            lblRuta.ForeColor = Estilo.Gris700; lblRuta.Font = Estilo.Normal(8.5f);
            lstBackups.Dock = DockStyle.Fill; lstBackups.BorderStyle = BorderStyle.None;
            lblConteo.AutoSize = false; lblConteo.Dock = DockStyle.Bottom; lblConteo.Height = 26; lblConteo.ForeColor = Estilo.Gris700;
            var tarjetaLista = new TarjetaPanel { Dock = DockStyle.Fill, Radio = 10, BackColor = System.Drawing.Color.White, Padding = new Padding(16, 12, 16, 8) };
            tarjetaLista.Controls.Add(lstBackups);
            tarjetaLista.Controls.Add(lblConteo);
            tarjetaLista.Controls.Add(lblRuta);
            tarjetaLista.Controls.Add(lblRutaLabel);

            // Acciones
            var tarjetaAcc = new TarjetaPanel { Dock = DockStyle.Right, Width = 316, Radio = 10, BackColor = System.Drawing.Color.White, AutoScroll = true };
            var titAcc = new Label { Text = I18n.T("eh.bak.acciones", "Acciones"), Location = new System.Drawing.Point(16, 14), AutoSize = true,
                                     Font = Estilo.SemiBold(10.5f), ForeColor = Estilo.AzulOscuro };
            tarjetaAcc.Controls.Add(titAcc);
            int y = 46;
            foreach (var par in new (Button B, string Rol)[] {
                (btnCrear, "rol:primario"), (btnRestaurar, "rol:secundario"), (btnExterno, "rol:secundario"),
                (_btnInicial, "rol:secundario"), (btnEliminar, "rol:peligro") })
            {
                par.B.AccessibleDescription = par.Rol;
                par.B.Location = new System.Drawing.Point(16, y);
                par.B.Size = new System.Drawing.Size(282, 38);
                par.B.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
                tarjetaAcc.Controls.Add(par.B);
                y += par.B == btnCrear ? 54 : 46;
            }
            lblInfo.AutoSize = false;
            lblInfo.Location = new System.Drawing.Point(16, y + 6);
            lblInfo.Size = new System.Drawing.Size(282, 70);
            lblInfo.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            lblInfo.ForeColor = Estilo.Gris700;
            lblInfo.Font = Estilo.Normal(8.5f);
            tarjetaAcc.Controls.Add(lblInfo);

            var sep = new Panel { Dock = DockStyle.Right, Width = UI.GapL, BackColor = Estilo.Lienzo };
            pnlMain.Controls.Add(tarjetaLista);
            pnlMain.Controls.Add(sep);
            pnlMain.Controls.Add(tarjetaAcc);
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            GestorIdioma.DesuscribirObservador(this);
            base.OnFormClosing(e);
        }

        public void UpdateLanguage(Idioma idioma)
        {
            Traducir(idioma);
            CargarLista();
        }

        private string T(string key, string fallback)
        {
            var t = Traductor.ObtenerTraducciones(GestorIdioma.IdiomaActual);
            return t.ContainsKey(key) ? t[key].Texto : fallback;
        }

        private void Traducir(Idioma idioma)
        {
            this.Text         = T("frm.backup",           "Backup y Restauración");
            lblTitulo.Text    = T("frm.backup",           "Backup y Restauración");
            lblRutaLabel.Text = T("lbl.backup.ubicacion", "Ubicación de copias:");
            btnCrear.Text     = T("btn.backup.crear",     "Generar Copia de Seguridad");
            btnRestaurar.Text = T("btn.backup.restaurar", "Restaurar seleccionado");
            btnEliminar.Text  = T("btn.backup.eliminar",  "Eliminar");
            btnExterno.Text   = T("btn.backup.externo",   "Desde archivo...");
            lblInfo.Text      = T("lbl.backup.info",      "Nota: la restauración cierra las conexiones activas y reinicia la aplicación.");
            colArchivo.Text   = T("col.backup.archivo",   "Archivo");
            colFecha.Text     = T("col.backup.fecha",     "Fecha");
            colAutor.Text     = T("col.backup.autor",     "Autor");
            colTamanio.Text   = T("col.backup.tamanio",   "Tamaño");
            if (_btnInicial != null)
                _btnInicial.Text = T("btn.backup.inicial", "Backup de instalación limpia");
        }

        // Carga los .bak de la carpeta Backups/ ordenados por fecha descendente (más reciente primero).
        private void CargarLista()
        {
            lstBackups.Items.Clear();
            btnRestaurar.Enabled = false;
            btnEliminar.Enabled  = false;

            if (!Directory.Exists(DirBackups))
            {
                lblConteo.Text = T("lbl.backup.sincopias", "Sin copias de seguridad generadas aún.");
                return;
            }

            // Incluye los backups cifrados (.ehbak) y los .bak planos legacy.
            var archivos = new DirectoryInfo(DirBackups).GetFiles("*.bak")
                .Concat(new DirectoryInfo(DirBackups).GetFiles("*" + BLL.Backup.ExtensionCifrada))
                .ToArray();
            Array.Sort(archivos, (a, b) => b.LastWriteTime.CompareTo(a.LastWriteTime));

            foreach (var fi in archivos)
            {
                string tamanio = fi.Length >= 1_048_576
                    ? $"{fi.Length / 1_048_576.0:F1} MB"
                    : $"{fi.Length / 1024.0:F0} KB";

                var item = new ListViewItem(fi.Name) { Tag = fi.FullName };
                item.SubItems.Add(fi.LastWriteTime.ToString("dd/MM/yyyy HH:mm"));
                item.SubItems.Add(_bll.ExtraerAutorDeNombre(fi.Name));
                item.SubItems.Add(tamanio);
                lstBackups.Items.Add(item);
            }

            lblConteo.Text = archivos.Length == 0
                ? T("lbl.backup.sincopias", "Sin copias de seguridad generadas aún.")
                : string.Format(T("lbl.backup.conteo", "{0} copia(s) disponible(s). La más reciente: {1}"),
                    archivos.Length, archivos[0].LastWriteTime.ToString("dd/MM/yyyy HH:mm"));
        }

        private void lstBackups_SelectedIndexChanged(object sender, EventArgs e)
        {
            bool seleccionado    = lstBackups.SelectedItems.Count > 0;
            btnRestaurar.Enabled = seleccionado;
            btnEliminar.Enabled  = seleccionado;
        }

        private void btnCrear_Click(object sender, EventArgs e)
        {
            try
            {
                if (!Directory.Exists(DirBackups))
                    Directory.CreateDirectory(DirBackups);

                string clave = PedirClaveNueva();
                if (clave == null) return;   // cancelado o inválido

                string filename = _bll.RealizarBackup(this.Text, DirBackups, clave);
                Estilo.Exito(this, T("rpt.dlg.exito.titulo", "Éxito"),
                    string.Format(T("msg.backup.creadoexito", "Copia de seguridad generada con éxito:\n{0}"), filename));
                CargarLista();
            }
            catch (Exception ex)
            {
                MostrarError(string.Format(T("msg.backup.errorgenerar", "Error al generar copia de seguridad:\n{0}"), ex.Message));
            }
        }

        private void btnInicial_Click(object sender, EventArgs e)
        {
            try
            {
                if (!Directory.Exists(DirBackups))
                    Directory.CreateDirectory(DirBackups);

                string clave = PedirClaveNueva();
                if (clave == null) return;

                string filename = _bll.RealizarBackupInicial(this.Text, DirBackups, clave);
                Estilo.Exito(this, T("rpt.dlg.exito.titulo", "Éxito"),
                    string.Format(T("msg.backup.inicialexito", "Backup de instalación limpia generado:\n{0}"), filename));
                CargarLista();
            }
            catch (Exception ex)
            {
                MostrarError(string.Format(T("msg.backup.errorgenerar", "Error al generar copia de seguridad:\n{0}"), ex.Message));
            }
        }

        private void btnRestaurar_Click(object sender, EventArgs e)
        {
            if (lstBackups.SelectedItems.Count == 0) return;
            Restaurar(lstBackups.SelectedItems[0].Tag as string);
        }

        private void btnEliminar_Click(object sender, EventArgs e)
        {
            if (lstBackups.SelectedItems.Count == 0) return;

            string ruta     = lstBackups.SelectedItems[0].Tag as string;
            string filename = Path.GetFileName(ruta);

            bool confirmaEliminar = Estilo.Confirmar(this, T("msg.backup.tituloeliminar", "Confirmar Eliminación"),
                string.Format(T("msg.backup.confirmeliminar",
                    "¿Eliminar la copia de seguridad?\n\"{0}\"\n\nEsta acción no se puede deshacer."), filename));
            if (!confirmaEliminar) return;

            try
            {
                _bll.EliminarBackup(this.Text, ruta);
                CargarLista();
            }
            catch (Exception ex)
            {
                MostrarError(string.Format(T("msg.backup.erroreliminar", "Error al eliminar:\n{0}"), ex.Message));
            }
        }

        // Restaura un archivo elegido manualmente (útil para backups en USB u otra ubicación).
        private void btnExterno_Click(object sender, EventArgs e)
        {
            using (var ofd = new OpenFileDialog())
            {
                ofd.Filter = "Copias de Seguridad (*.ehbak;*.bak)|*.ehbak;*.bak";
                ofd.Title  = "Seleccionar Copia de Seguridad para Restaurar";
                if (Directory.Exists(DirBackups))
                    ofd.InitialDirectory = DirBackups;

                if (ofd.ShowDialog() != DialogResult.OK) return;
                Restaurar(ofd.FileName);
            }
        }

        private void Restaurar(string ruta)
        {
            if (string.IsNullOrEmpty(ruta)) return;

            // RF-08 — Informar el ALCANCE de la pérdida: todo lo creado/modificado después de la
            // fecha del backup se perderá. Se lee la fecha real del header del .bak.
            string alcance;
            DateTime? fechaBackup = null;
            try { fechaBackup = _bll.ObtenerFechaBackup(ruta); } catch { /* header ilegible */ }
            if (fechaBackup.HasValue)
            {
                var antiguedad = DateTime.Now - fechaBackup.Value;
                alcance = string.Format(
                    T("msg.backup.alcance",
                      "\n\nEl backup es del {0} (hace {1} día(s)).\nSe PERDERÁN todos los cambios posteriores a esa fecha."),
                    fechaBackup.Value.ToString("dd/MM/yyyy HH:mm"),
                    Math.Max(0, (int)antiguedad.TotalDays));

                // RF-08 — Detalle a nivel REGISTRO: qué se perderá concretamente, no solo "todo lo
                // posterior a la fecha". Se cuentan las filas de la base actual posteriores al backup.
                alcance += ConstruirDetallePerdida(fechaBackup);
            }
            else
            {
                alcance = T("msg.backup.alcance.desconocido",
                    "\n\nNo se pudo determinar la fecha del backup. Se perderán todos los cambios posteriores a su creación.");
            }

            string msg = string.Format(
                T("msg.backup.confirmrestaura",
                    "¿Restaurar la base de datos desde:\n\"{0}\"?\n\nEsta operación sobrescribirá todos los datos actuales\ny reiniciará la aplicación."),
                Path.GetFileName(ruta)) + alcance;

            if (!Estilo.Confirmar(this, T("msg.backup.titulorestaura", "Confirmar Restauración"), msg))
                return;

            // Si el backup está cifrado (.ehbak), pedir la contraseña para descifrarlo.
            string clave = null;
            if (BLL.Backup.EsCifrado(ruta))
            {
                clave = PedirClaveExistente();
                if (clave == null) return;   // cancelado
            }

            try
            {
                _bll.RestaurarBackup(this.Text, ruta, clave);
                Estilo.Exito(this, T("msg.backup.restauradatitulo", "Restauración Exitosa"),
                    T("msg.backup.restauradaexito", "Base de datos restaurada con éxito.\nLa aplicación se reiniciará."));
                Application.Restart();
            }
            catch (Exception ex)
            {
                MostrarError(string.Format(T("msg.backup.errorrestaurar", "Error al restaurar:\n{0}"), ex.Message));
            }
        }

        // RF-08 — Construye el desglose de lo que se perderá al restaurar: cuántos registros de
        // cada entidad existen en la base actual con fecha posterior a la del backup. Si no hay
        // ninguno, lo informa explícitamente (restaurar es seguro respecto a datos posteriores).
        private string ConstruirDetallePerdida(DateTime? fechaBackup)
        {
            try
            {
                var cambios = _bll.ObtenerCambiosDesde(fechaBackup);
                if (cambios == null || cambios.Count == 0)
                    return T("msg.backup.sinperdida",
                        "\n\nNo hay registros nuevos posteriores a esa fecha: no se perdería información reciente.");

                var sb = new System.Text.StringBuilder();
                sb.Append(T("msg.backup.perdida.titulo",
                    "\n\nSe perderán estos registros creados después del backup:"));
                foreach (var c in cambios)
                    sb.Append($"\n  • {c.Entidad}: {c.Cantidad}");
                return sb.ToString();
            }
            catch
            {
                // El preview es informativo; si el conteo falla no debe impedir la restauración.
                return string.Empty;
            }
        }

        // Pide una contraseña NUEVA (con confirmación) para cifrar un backup. null = cancelar/invalida.
        private string PedirClaveNueva()
        {
            using (var d1 = new InputDialog(
                T("dlg.backup.clave.titulo", "Contraseña del backup"),
                T("dlg.backup.clave.nueva", "Ingresá una contraseña para CIFRAR el backup.\nLa vas a necesitar para restaurarlo (no se puede recuperar)."),
                esPassword: true))
            {
                if (d1.ShowDialog(this) != DialogResult.OK) return null;
                string p1 = d1.InputText;
                if (string.IsNullOrEmpty(p1))
                {
                    MostrarError(T("dlg.backup.clave.vacia", "La contraseña no puede estar vacía."));
                    return null;
                }
                using (var d2 = new InputDialog(
                    T("dlg.backup.clave.titulo", "Contraseña del backup"),
                    T("dlg.backup.clave.repetir", "Repetí la contraseña para confirmar:"),
                    esPassword: true))
                {
                    if (d2.ShowDialog(this) != DialogResult.OK) return null;
                    if (d2.InputText != p1)
                    {
                        MostrarError(T("dlg.backup.clave.nocoincide", "Las contraseñas no coinciden."));
                        return null;
                    }
                }
                return p1;
            }
        }

        // Pide la contraseña de un backup EXISTENTE para descifrarlo. null = cancelar.
        private string PedirClaveExistente()
        {
            using (var d = new InputDialog(
                T("dlg.backup.clave.titulo", "Contraseña del backup"),
                T("dlg.backup.clave.ingresar", "Ingresá la contraseña con la que se cifró este backup:"),
                esPassword: true))
            {
                return d.ShowDialog(this) == DialogResult.OK ? d.InputText : null;
            }
        }
    }
}
