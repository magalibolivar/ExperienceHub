using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Text;
using System.IO;
using System.Text.RegularExpressions;
using System.Windows.Forms;

namespace GUI
{
    /// <summary>
    /// Menú lateral del rediseño 12/2026. NO reemplaza la lógica del MenuStrip: lo usa como fuente.
    /// Cada grupo de nivel superior del MenuStrip es un bloque desplegable y cada ítem "hoja" es un
    /// ítem que hace PerformClick() sobre el ToolStripMenuItem original. Así los permisos
    /// (Available), los textos traducidos (Observer) y los contadores "(N)" siguen saliendo del
    /// mismo lugar: el menú se reconstruye solo cuando cambian.
    /// </summary>
    internal sealed class MenuLateral : Panel
    {
        private readonly MenuStrip _origen;
        private readonly ToolStripMenuItem _inicio;     // "Panel de Control" (fuera del MenuStrip)
        private readonly ToolStripMenuItem _sesion;     // "Sesión" → Mi Perfil / Cerrar sesión (va al pie)
        private readonly Panel _contenido;
        private readonly PieUsuario _pie;
        private readonly ToolTip _tips = new ToolTip();
        private readonly List<ToolStripItem> _enganchados = new List<ToolStripItem>();
        private ToolStripItem _grupoAbierto;
        private ToolStripItem _activo;
        private bool _reconstruccionPendiente;
        private bool _todoCerrado;

        /// <summary>Se dispara cada vez que el menú se rearma (permisos, idioma o contadores).</summary>
        public event Action Reconstruido;

        public MenuLateral(MenuStrip origen, ToolStripMenuItem inicio, ToolStripMenuItem sesion, string usuario, string rol)
        {
            _origen = origen;
            _inicio = inicio;
            _sesion = sesion;

            Dock = DockStyle.Left;
            Width = 264;
            BackColor = Color.White;
            Padding = new Padding(12, 12, 12, 10);

            // Borde derecho suave
            var borde = new Panel { Dock = DockStyle.Right, Width = 1, BackColor = Estilo.Gris200 };

            _contenido = new Panel { Dock = DockStyle.Fill, AutoScroll = true, BackColor = Color.White, Padding = new Padding(0, 4, 0, 4) };

            _pie = new PieUsuario(usuario, rol) { Dock = DockStyle.Bottom, Height = 66 };
            _pie.PerfilClick += () => ClickSesion(0);
            _pie.SalirClick += () => ClickSesion(1);

            var cabecera = new CabeceraLogo { Dock = DockStyle.Top, Height = 60 };

            Controls.Add(_contenido);
            Controls.Add(_pie);
            Controls.Add(cabecera);
            Controls.Add(borde);

            _origen.ItemAdded += (s, e) => PedirReconstruccion();
            _origen.ItemRemoved += (s, e) => PedirReconstruccion();
        }

        // Mi Perfil es el primer ítem de "Sesión"; Cerrar sesión, el último.
        private void ClickSesion(int cual)
        {
            if (_sesion == null) return;
            var hojas = Hojas(_sesion);
            if (hojas.Count == 0) return;
            var item = cual == 0 ? hojas[0] : hojas[hojas.Count - 1];
            item.PerformClick();
        }

        public void ActualizarUsuario(string usuario, string rol) => _pie.Fijar(usuario, rol);

        // ── Reconstrucción (con "debounce": varios cambios seguidos = una sola pasada) ──
        public void PedirReconstruccion()
        {
            if (_reconstruccionPendiente || IsDisposed) return;
            _reconstruccionPendiente = true;
            if (IsHandleCreated) BeginInvoke(new Action(Reconstruir));
            else HandleCreated += (s, e) => BeginInvoke(new Action(Reconstruir));
        }

        public void Reconstruir()
        {
            _reconstruccionPendiente = false;
            if (IsDisposed) return;
            Desenganchar();

            var items = new List<Control>();   // en orden visual (arriba → abajo)

            if (_inicio != null && _inicio.Available)
            {
                Enganchar(_inicio);
                items.Add(NavGrupo(_inicio, false, true));
            }

            foreach (ToolStripItem top in _origen.Items)
            {
                var grupo = top as ToolStripMenuItem;
                if (grupo == null || grupo == _sesion) continue;
                Enganchar(grupo);
                if (!grupo.Available) continue;

                var hojas = Hojas(grupo);
                if (hojas.Count == 0)
                {
                    // Ítem de primer nivel sin hijos (ej. Ayuda): acceso directo.
                    items.Add(NavGrupo(grupo, false, true));
                    continue;
                }
                // Acordeón: un solo bloque desplegado (el elegido, o el de la pantalla activa).
                bool abierto = _grupoAbierto != null
                    ? grupo == _grupoAbierto
                    : !_todoCerrado && _activo is ToolStripMenuItem am && hojas.Contains(am);
                items.Add(NavGrupo(grupo, abierto, false));
                if (abierto)
                    foreach (var h in hojas) items.Add(NavHoja(h, grupo));
            }

            if (_sesion != null) foreach (var h in Hojas(_sesion)) Enganchar(h);

            _contenido.SuspendLayout();
            _tips.RemoveAll();
            var viejos = new List<Control>();
            foreach (Control c in _contenido.Controls) viejos.Add(c);
            _contenido.Controls.Clear();
            foreach (var c in viejos) c.Dispose();
            // Dock=Top apila al revés: se agregan del último al primero.
            for (int i = items.Count - 1; i >= 0; i--) _contenido.Controls.Add(items[i]);
            _contenido.ResumeLayout();
            Reconstruido?.Invoke();
        }

        /// <summary>Todas las pantallas habilitadas para el rol, en una sola lista.</summary>
        public List<ToolStripMenuItem> Accesos()
        {
            var res = new List<ToolStripMenuItem>();
            foreach (var g in AccesosPorGrupo()) res.AddRange(g.Value);
            return res;
        }

        /// <summary>
        /// Pantallas habilitadas agrupadas por bloque del menú (para los accesos de Inicio).
        /// Los ítems de primer nivel sin hijos (ej. Ayuda) van juntos al final, con clave null.
        /// </summary>
        public List<KeyValuePair<ToolStripMenuItem, List<ToolStripMenuItem>>> AccesosPorGrupo()
        {
            var res = new List<KeyValuePair<ToolStripMenuItem, List<ToolStripMenuItem>>>();
            var sueltos = new List<ToolStripMenuItem>();
            foreach (ToolStripItem top in _origen.Items)
            {
                var grupo = top as ToolStripMenuItem;
                if (grupo == null || grupo == _sesion || !grupo.Available) continue;
                if (grupo.DropDownItems.Count == 0) { sueltos.Add(grupo); continue; }
                var hojas = Hojas(grupo);
                if (hojas.Count > 0) res.Add(new KeyValuePair<ToolStripMenuItem, List<ToolStripMenuItem>>(grupo, hojas));
            }
            if (sueltos.Count > 0) res.Add(new KeyValuePair<ToolStripMenuItem, List<ToolStripMenuItem>>(null, sueltos));
            return res;
        }

        /// <summary>Ítems clickeables (sin hijos) visibles dentro de un grupo, aplanando sub-grupos.</summary>
        private List<ToolStripMenuItem> Hojas(ToolStripMenuItem grupo)
        {
            var res = new List<ToolStripMenuItem>();
            foreach (ToolStripItem it in grupo.DropDownItems)
            {
                var mi = it as ToolStripMenuItem;
                if (mi == null) continue;
                Enganchar(mi);
                if (!mi.Available) continue;
                if (mi.DropDownItems.Count > 0) res.AddRange(Hojas(mi));
                else res.Add(mi);
            }
            return res;
        }

        private ItemNav NavGrupo(ToolStripMenuItem item, bool abierto, bool esHoja)
        {
            bool activo = esHoja && item == _activo;
            var n = new ItemNav(Limpiar(item.Text), Iconos.De(item), false)
            {
                Activo = activo,
                Negrita = abierto || activo,
                Desplegable = !esHoja,
                Abierto = abierto,
                Height = 42
            };
            n.Click += (s, e) =>
            {
                if (esHoja)
                {
                    _activo = item; _grupoAbierto = null; _todoCerrado = false;
                    item.PerformClick();
                }
                else if (abierto)
                {
                    _grupoAbierto = null; _todoCerrado = true;      // cerrar el bloque abierto
                }
                else
                {
                    _grupoAbierto = item; _todoCerrado = false;
                }
                PedirReconstruccion();
            };
            _tips.SetToolTip(n, n.Texto);
            return n;
        }

        private ItemNav NavHoja(ToolStripMenuItem item, ToolStripMenuItem grupo)
        {
            var n = new ItemNav(Limpiar(item.Text), null, true) { Activo = item == _activo, Height = 36 };
            n.Click += (s, e) =>
            {
                _activo = item; _grupoAbierto = grupo;
                item.PerformClick();
                PedirReconstruccion();
            };
            _tips.SetToolTip(n, n.Texto);
            return n;
        }

        // Saca el "▸" de los sub-menús y los "&" de los atajos del MenuStrip.
        internal static string Limpiar(string t)
        {
            if (string.IsNullOrEmpty(t)) return "";
            // "&" suelto entre espacios ("Backup & Restore") es texto, no un mnemónico.
            return t.Replace("▸", "").Replace("&&", "\u0001").Replace(" & ", " \u0001 ").Replace("&", "").Replace("\u0001", "&").Trim();
        }

        // ── Reacciona a cambios de texto (idioma, contadores) y de permisos (Available) ──
        private void Enganchar(ToolStripItem it)
        {
            if (it == null || _enganchados.Contains(it)) return;
            it.TextChanged += ItemCambio;
            it.AvailableChanged += ItemCambio;
            it.Click += ItemClick;
            _enganchados.Add(it);
        }

        private void Desenganchar()
        {
            foreach (var it in _enganchados)
            {
                it.TextChanged -= ItemCambio;
                it.AvailableChanged -= ItemCambio;
                it.Click -= ItemClick;
            }
            _enganchados.Clear();
        }

        private void ItemCambio(object sender, EventArgs e) => PedirReconstruccion();

        // Cualquier apertura de pantalla (desde el menú, desde Inicio o desde otra pantalla) marca el
        // ítem como activo y recuerda su bloque: así el menú resalta lo que está abierto y la barra
        // superior sabe en qué sección está el usuario.
        private void ItemClick(object sender, EventArgs e)
        {
            var mi = sender as ToolStripMenuItem;
            if (mi == null || mi.DropDownItems.Count > 0) return;
            if (_sesion != null && Raiz(mi) == _sesion) return;   // Mi perfil / Cerrar sesión
            _activo = mi;
            _todoCerrado = false;
            var raiz = Raiz(mi);
            _grupoAbierto = raiz != mi ? raiz : null;
            GrupoActual = raiz != mi ? Limpiar(raiz.Text) : null;
            GrupoItemActual = raiz != mi ? raiz : null;
            GlifoActual = Iconos.De(raiz);
            PedirReconstruccion();
        }

        private static ToolStripItem Raiz(ToolStripItem it)
        {
            while (it.OwnerItem != null) it = it.OwnerItem;
            return it;
        }

        /// <summary>Bloque del menú de la última pantalla abierta (p. ej. "Planificación"); null si es de primer nivel.</summary>
        public string GrupoActual { get; private set; }
        public string GlifoActual { get; private set; }
        /// <summary>Ítem del bloque (para mostrar su texto traducido aunque cambie el idioma).</summary>
        public ToolStripItem GrupoItemActual { get; private set; }

        protected override void Dispose(bool disposing)
        {
            if (disposing) { Desenganchar(); _tips.Dispose(); }
            base.Dispose(disposing);
        }
    }

    // ════════════════════════════════════════════════════════════════════════
    //  Piezas visuales del rediseño (dibujadas a mano para lograr esquinas
    //  redondeadas, íconos y estados hover que los controles estándar no tienen).
    // ════════════════════════════════════════════════════════════════════════

    /// <summary>Íconos de Windows (Segoe Fluent Icons / Segoe MDL2 Assets) para cada pantalla.</summary>
    internal static class Iconos
    {
        private static readonly string Familia = Detectar();
        private static readonly Dictionary<float, Font> _fuentes = new Dictionary<float, Font>();

        public static bool Disponible => Familia != null;

        private static string Detectar()
        {
            try
            {
                var nombres = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                using (var col = new InstalledFontCollection())
                    foreach (var ff in col.Families) nombres.Add(ff.Name);
                if (nombres.Contains("Segoe Fluent Icons")) return "Segoe Fluent Icons";
                if (nombres.Contains("Segoe MDL2 Assets")) return "Segoe MDL2 Assets";
            }
            catch { }
            return null;
        }

        public static Font Fuente(float pt)
        {
            if (!Disponible) return null;
            Font f;
            if (!_fuentes.TryGetValue(pt, out f))
            {
                f = new Font(Familia, pt, FontStyle.Regular, GraphicsUnit.Point);
                _fuentes[pt] = f;
            }
            return f;
        }

        // Clave estable (Tag i18n + Name del ítem): no depende del idioma en que esté el texto.
        private static readonly string[,] Reglas =
        {
            { "inicio", "" }, { "dashboard", "" }, { "panelcontrol", "" },
            { "blq.comercializacion", "" }, { "blq.reservas", "" }, { "blq.planificacion", "" },
            { "nuevacontratacion", "" }, { "formalizar", "" }, { "cobros", "" },
            { "listaespera", "" }, { "organizadores", "" }, { "categorias", "" },
            { "ciudades", "" }, { "experiencias", "" }, { "clientes", "" },
            { "pln.planes", "" }, { "pln.resumen", "" }, { "pln.demanda", "" },
            { "pln.desempeno", "" }, { "reportejornada", "" }, { "planes", "" },
            { "reservas", "" }, { "historial", "" }, { "bitacora", "" },
            { "backup", "" }, { "integridad", "" }, { "idiomas", "" },
            { "perfiles", "" }, { "adminusuarios", "" }, { "cuentas", "" },
            { "grp.usuarios", "" }, { "usuarios", "" }, { "grp.sistema", "" },
            { "seed", "" }, { "administracion", "" }, { "gestion", "" },
            { "ayuda", "" }, { "sesion", "" }, { "perfil", "" }
        };

        public static string De(ToolStripItem it)
        {
            if (it == null) return "";
            string clave = (((it.Tag as string) ?? "") + " " + (it.Name ?? "")).ToLowerInvariant();
            for (int i = 0; i < Reglas.GetLength(0); i++)
                if (clave.Contains(Reglas[i, 0])) return Reglas[i, 1];
            return "";
        }

        /// <summary>
        /// Carga login-logo.png achicado y le saca el fondo negro de las esquinas (relleno por
        /// inundación desde los 4 bordes hasta llegar al recuadro blanco del ícono).
        /// </summary>
        public static Bitmap LogoLimpio(int lado)
        {
            try
            {
                string ruta = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "login-logo.png");
                if (!File.Exists(ruta)) return null;
                var bmp = new Bitmap(lado, lado);
                using (var src = Image.FromFile(ruta))
                using (var g = Graphics.FromImage(bmp))
                {
                    g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                    g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                    g.DrawImage(src, new Rectangle(0, 0, lado, lado));
                }
                var visto = new bool[lado, lado];
                var cola = new Queue<Point>();
                cola.Enqueue(new Point(0, 0)); cola.Enqueue(new Point(lado - 1, 0));
                cola.Enqueue(new Point(0, lado - 1)); cola.Enqueue(new Point(lado - 1, lado - 1));
                while (cola.Count > 0)
                {
                    var p = cola.Dequeue();
                    if (p.X < 0 || p.Y < 0 || p.X >= lado || p.Y >= lado || visto[p.X, p.Y]) continue;
                    visto[p.X, p.Y] = true;
                    var c = bmp.GetPixel(p.X, p.Y);
                    if (c.R + c.G + c.B > 3 * 235) continue;   // llegó al recuadro blanco
                    bmp.SetPixel(p.X, p.Y, Color.Transparent);
                    cola.Enqueue(new Point(p.X + 1, p.Y)); cola.Enqueue(new Point(p.X - 1, p.Y));
                    cola.Enqueue(new Point(p.X, p.Y + 1)); cola.Enqueue(new Point(p.X, p.Y - 1));
                }
                return bmp;
            }
            catch { return null; }
        }
    }

    /// <summary>Base con doble buffer y repintado al redimensionar.</summary>
    internal abstract class ControlDibujado : Control
    {
        protected bool Hover;

        protected ControlDibujado()
        {
            SetStyle(ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer |
                     ControlStyles.UserPaint | ControlStyles.ResizeRedraw | ControlStyles.SupportsTransparentBackColor, true);
            BackColor = Color.White;
        }

        protected override void OnMouseEnter(EventArgs e) { Hover = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { Hover = false; Invalidate(); base.OnMouseLeave(e); }

        protected static void TextoCentrado(Graphics g, string t, Font f, Rectangle r, Color c)
        {
            TextRenderer.DrawText(g, t, f, r, c, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter |
                                                TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine | TextFormatFlags.NoPadding);
        }
    }

    /// <summary>Ítem del menú lateral: ícono + texto, fondo durazno redondeado si está activo o con hover.</summary>
    internal sealed class ItemNav : ControlDibujado
    {
        private static readonly Font F10 = Estilo.Normal(10f);
        private static readonly Font F10b = Estilo.SemiBold(10f);
        private static readonly Font F95 = Estilo.Normal(9.5f);
        private static readonly Font F95b = Estilo.SemiBold(9.5f);

        public string Texto { get; }
        public string Glifo { get; }
        public bool EsSub { get; }
        public bool Activo { get; set; }
        public bool Negrita { get; set; }
        public bool Desplegable { get; set; }
        public bool Abierto { get; set; }

        public ItemNav(string texto, string glifo, bool esSub)
        {
            Texto = texto ?? "";
            Glifo = glifo;
            EsSub = esSub;
            Dock = DockStyle.Top;
            Cursor = Cursors.Hand;
            AccessibleName = Texto;
            AccessibleRole = AccessibleRole.MenuItem;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;

            if (Activo || Hover)
            {
                var caja = new Rectangle(2, 2, Width - 5, Height - 5);
                using (var b = new SolidBrush(Estilo.Durazno))
                using (var p = Estilo.Redondeado(caja, 10)) g.FillPath(b, p);
            }

            Color fg = Activo ? Estilo.CoralTexto : (EsSub ? Estilo.Gris700 : Estilo.AzulOscuro);
            int x = EsSub ? 46 : 14;
            if (!EsSub && Iconos.Disponible && !string.IsNullOrEmpty(Glifo))
            {
                TextoCentrado(g, Glifo, Iconos.Fuente(12f), new Rectangle(x, 0, 20, Height), Activo ? Estilo.CoralTexto : Estilo.Gris700);
                x += 32;
            }

            int der = Desplegable ? 30 : 8;
            var f = EsSub ? (Activo ? F95b : F95) : (Negrita || Activo ? F10b : F10);
            TextRenderer.DrawText(g, Texto, f, new Rectangle(x, 0, Math.Max(10, Width - x - der), Height), fg,
                TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis |
                TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine);

            if (Desplegable)
            {
                var rc = new Rectangle(Width - 30, 0, 20, Height);
                if (Iconos.Disponible) TextoCentrado(g, Abierto ? "" : "", Iconos.Fuente(8f), rc, Estilo.Gris700);
                else TextoCentrado(g, Abierto ? "▴" : "▾", F10, rc, Estilo.Gris700);
            }
        }
    }

    /// <summary>Cabecera del menú: ícono de la app (sin el fondo negro del PNG) + nombre.</summary>
    internal sealed class CabeceraLogo : ControlDibujado
    {
        private static readonly Font FMarca = Estilo.SemiBold(13f);
        private readonly Bitmap _logo = Iconos.LogoLimpio(96);

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(BackColor);
            int lado = 40, y = (Height - lado) / 2 - 2, x = 6;
            if (_logo != null)
            {
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.PixelOffsetMode = PixelOffsetMode.HighQuality;
                g.DrawImage(_logo, new Rectangle(x, y, lado, lado));
                x += lado + 10;
            }
            TextRenderer.DrawText(g, "ExperienceHub", FMarca, new Rectangle(x, y, Width - x, lado), Estilo.AzulOscuro,
                TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix | TextFormatFlags.EndEllipsis);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) _logo?.Dispose();
            base.Dispose(disposing);
        }
    }

    /// <summary>Pie del menú: avatar con iniciales, usuario y rol (abre Mi perfil) y botón de salir.</summary>
    internal sealed class PieUsuario : ControlDibujado
    {
        private static readonly Font FNombre = Estilo.SemiBold(10f);
        private static readonly Font FRol = Estilo.Normal(9f);
        private static readonly Font FIni = Estilo.Bold(10f);
        private static readonly Font FSalir = Estilo.SemiBold(8f);
        private static readonly Color FondoAvatar = Color.FromArgb(0xFF, 0xE3, 0xD3);

        private string _usuario, _rol;
        private bool _hoverSalir;
        private readonly ToolTip _tip = new ToolTip();

        public event Action PerfilClick;
        public event Action SalirClick;

        public PieUsuario(string usuario, string rol)
        {
            _usuario = usuario ?? "";
            _rol = rol ?? "";
            Cursor = Cursors.Hand;
            AccessibleName = _usuario;
            _tip.SetToolTip(this, I18n.T("lat.miperfil", "Mi perfil"));
        }

        public void Fijar(string usuario, string rol)
        {
            _usuario = usuario ?? "";
            _rol = rol ?? "";
            Invalidate();
        }

        private Rectangle RectSalir => new Rectangle(Width - 42, (Height - 38) / 2 + 3, 38, 38);
        private Rectangle RectPerfil => new Rectangle(0, 8, Width - 48, Height - 10);

        protected override void OnMouseMove(MouseEventArgs e)
        {
            bool s = RectSalir.Contains(e.Location);
            if (s != _hoverSalir)
            {
                _hoverSalir = s;
                _tip.SetToolTip(this, s ? I18n.T("lat.cerrarsesion", "Cerrar sesión") : I18n.T("lat.miperfil", "Mi perfil"));
                Invalidate();
            }
            base.OnMouseMove(e);
        }

        protected override void OnMouseLeave(EventArgs e) { _hoverSalir = false; base.OnMouseLeave(e); }

        protected override void OnMouseClick(MouseEventArgs e)
        {
            base.OnMouseClick(e);
            if (e.Button != MouseButtons.Left) return;
            if (RectSalir.Contains(e.Location)) SalirClick?.Invoke();
            else PerfilClick?.Invoke();
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(BackColor);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using (var linea = new Pen(Estilo.Gris200)) g.DrawLine(linea, 0, 0, Width, 0);

            if (Hover && !_hoverSalir)
                using (var b = new SolidBrush(Estilo.Durazno))
                using (var p = Estilo.Redondeado(RectPerfil, 10)) g.FillPath(b, p);

            int cy = (Height + 6) / 2;
            var av = new Rectangle(6, cy - 18, 36, 36);
            using (var b = new SolidBrush(FondoAvatar)) g.FillEllipse(b, av);
            string ini = _usuario.Length >= 2 ? _usuario.Substring(0, 2).ToUpperInvariant() : _usuario.ToUpperInvariant();
            TextoCentrado(g, ini, FIni, av, Estilo.CoralTexto);

            int x = 52, w = Math.Max(10, Width - x - 50);
            TextRenderer.DrawText(g, _usuario, FNombre, new Rectangle(x, cy - 19, w, 20), Estilo.AzulOscuro,
                TextFormatFlags.Left | TextFormatFlags.Bottom | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine);
            TextRenderer.DrawText(g, _rol, FRol, new Rectangle(x, cy + 1, w, 18), Estilo.Gris700,
                TextFormatFlags.Left | TextFormatFlags.Top | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix | TextFormatFlags.SingleLine);

            var rs = RectSalir;
            using (var p = Estilo.Redondeado(rs, 10))
            {
                using (var b = new SolidBrush(_hoverSalir ? Estilo.Durazno : Color.White)) g.FillPath(b, p);
                using (var pen = new Pen(_hoverSalir ? Estilo.CoralTexto : Estilo.Gris200)) g.DrawPath(pen, p);
            }
            if (Iconos.Disponible) TextoCentrado(g, "", Iconos.Fuente(11f), rs, Estilo.CoralTexto);
            else TextoCentrado(g, "Salir", FSalir, rs, Estilo.CoralTexto);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) _tip.Dispose();
            base.Dispose(disposing);
        }
    }

    /// <summary>Tarjeta de acceso rápido de Inicio: ícono en cuadro durazno, nombre y contador opcional.</summary>
    internal sealed class TarjetaAcceso : ControlDibujado
    {
        private static readonly Font FTexto = Estilo.SemiBold(10.5f);
        private static readonly Font FContador = Estilo.SemiBold(9f);
        private static readonly Font FLetra = Estilo.SemiBold(13f);
        private static readonly Color FondoHover = Color.FromArgb(0xFF, 0xF8, 0xF5);

        private readonly ToolStripMenuItem _item;
        private readonly string _texto;
        private readonly string _contador;
        private readonly string _glifo;

        public TarjetaAcceso(ToolStripMenuItem item)
        {
            _item = item;
            string t = MenuLateral.Limpiar(item.Text);
            var m = Regex.Match(t, @"^(.*?)\s*\((\d+)\)\s*$");
            if (m.Success) { _texto = m.Groups[1].Value; _contador = m.Groups[2].Value; }
            else _texto = t;
            _glifo = Iconos.De(item);

            Size = new Size(268, 72);
            Margin = new Padding(0, 0, 16, 16);
            Cursor = Cursors.Hand;
            TabStop = true;
            AccessibleName = t;
            AccessibleRole = AccessibleRole.PushButton;
        }

        protected override void OnClick(EventArgs e) { base.OnClick(e); _item.PerformClick(); }

        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            if (e.KeyCode == Keys.Enter || e.KeyCode == Keys.Space) { e.Handled = true; _item.PerformClick(); }
        }

        protected override void OnGotFocus(EventArgs e) { Hover = true; Invalidate(); base.OnGotFocus(e); }
        protected override void OnLostFocus(EventArgs e) { Hover = false; Invalidate(); base.OnLostFocus(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(Parent != null ? Parent.BackColor : Estilo.Lienzo);
            g.SmoothingMode = SmoothingMode.AntiAlias;

            var caja = new Rectangle(0, 0, Width - 1, Height - 1);
            using (var p = Estilo.Redondeado(caja, 14))
            {
                using (var b = new SolidBrush(Hover ? FondoHover : Color.White)) g.FillPath(b, p);
                using (var pen = new Pen(Hover ? Estilo.CoralAccion : Estilo.Gris200)) g.DrawPath(pen, p);
            }

            var ic = new Rectangle(16, (Height - 40) / 2, 40, 40);
            using (var p = Estilo.Redondeado(ic, 10))
            using (var b = new SolidBrush(Estilo.Durazno)) g.FillPath(b, p);
            if (Iconos.Disponible) TextoCentrado(g, _glifo, Iconos.Fuente(14f), ic, Estilo.CoralTexto);
            else TextoCentrado(g, _texto.Length > 0 ? _texto.Substring(0, 1).ToUpperInvariant() : "·", FLetra, ic, Estilo.CoralTexto);

            int x = 70;
            int der = 14;
            if (!string.IsNullOrEmpty(_contador))
            {
                var sz = TextRenderer.MeasureText(g, _contador, FContador, Size.Empty, TextFormatFlags.NoPadding);
                int pw = Math.Max(24, sz.Width + 14);
                var pill = new Rectangle(Width - 14 - pw, (Height - 22) / 2, pw, 22);
                using (var p = Estilo.Redondeado(pill, 11))
                using (var b = new SolidBrush(Estilo.CoralAccion)) g.FillPath(b, p);
                TextoCentrado(g, _contador, FContador, pill, Color.White);
                der = pw + 22;
            }

            int w = Math.Max(10, Width - x - der);
            var flags = TextFormatFlags.Left | TextFormatFlags.WordBreak | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix;
            var med = TextRenderer.MeasureText(g, _texto, FTexto, new Size(w, int.MaxValue), flags);
            int h = Math.Min(med.Height, Height - 12);
            TextRenderer.DrawText(g, _texto, FTexto, new Rectangle(x, (Height - h) / 2, w, h), Estilo.AzulOscuro, flags);
        }
    }

    /// <summary>Barra superior blanca con línea inferior (título de la pantalla + idioma).</summary>
    internal sealed class BarraSuperiorRenderer : ToolStripProfessionalRenderer
    {
        protected override void OnRenderToolStripBackground(ToolStripRenderEventArgs e)
        {
            using (var b = new SolidBrush(Color.White)) e.Graphics.FillRectangle(b, e.AffectedBounds);
        }

        protected override void OnRenderToolStripBorder(ToolStripRenderEventArgs e)
        {
            using (var p = new Pen(Estilo.Gris200))
                e.Graphics.DrawLine(p, 0, e.ToolStrip.Height - 1, e.ToolStrip.Width, e.ToolStrip.Height - 1);
        }
    }
}
