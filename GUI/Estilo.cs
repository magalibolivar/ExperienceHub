using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Text;
using System.IO;
using System.Windows.Forms;

namespace GUI
{
    /// <summary>
    /// Identidad visual de ExperienceHub — paleta SUNSET.
    /// Fuente única de colores/estilos + un re-estilizador recursivo que moderniza cualquier
    /// formulario WinForms (viejo o nuevo) sin tocar su Designer: se invoca desde FormBase.OnLoad.
    /// Filosofía: interfaz luminosa, cálida y clara (nada de fondos oscuros).
    /// </summary>
    internal static class Estilo
    {
        // ── Paleta SUNSET (tokens de rol) — según el sistema de diseño Stitch/ExperienceHub ──
        // Coral primario · naranja hover · amarillo badges · azul oscuro para headers/texto ·
        // blanco cálido de superficie. Se conservan los NOMBRES como tokens de rol.
        public static readonly Color Coral       = Hex("#FF6B6B"); // PRIMARIO — acción principal, selección
        public static readonly Color Naranja      = Hex("#FF8C42"); // HOVER / secundario
        public static readonly Color Amarillo     = Hex("#FFD166"); // badges / advertencia suave
        public static readonly Color AzulOscuro   = Hex("#243B53"); // TEXTO, headers de grilla, títulos
        public static readonly Color BlancoCalido = Hex("#FFFDF9"); // superficie de forms/tarjetas
        public static readonly Color Lienzo       = Hex("#FFFDF9"); // fondo del área de trabajo (MDI): blanco cálido
        // Rediseño 12/2026 — tonos de ACCIÓN con contraste accesible (texto blanco ≥ 4.5:1).
        // El coral #FF6B6B queda para acentos (franjas, barras); los botones usan CoralAccion.
        public static readonly Color CoralAccion      = Hex("#D63C3C"); // botón primario
        public static readonly Color CoralAccionHover = Hex("#C93A36"); // hover del primario
        public static readonly Color CoralTexto       = Hex("#B93A2E"); // texto/ícono coral sobre fondo claro
        public static readonly Color Durazno          = Hex("#FFF1EC"); // selección y ítem activo del menú
        public static readonly Color VerdeAccion      = Hex("#1F7A44"); // botón/estado positivo accesible
        public static readonly Color GrisEncabezado   = Hex("#F8F9FA"); // encabezado de grilla claro
        public static readonly Color Gris100      = Hex("#F1F5F9");
        public static readonly Color Gris200      = Hex("#E2E8F0"); // bordes (outline-variant)
        public static readonly Color AzulClaro    = Hex("#D6E4F5"); // selección neutra de grilla (no es alerta)
        public static readonly Color AzulDeSeleccion  = Hex("#2680EB"); // acento de selección/navegación
        public static readonly Color AzulDeFondo      = Hex("#F3F7FC"); // fondo azul muy claro (tarjeta seleccionada)
        public static readonly Color OfertaPendiente  = Hex("#FFF4DC"); // fondo de oferta que requiere atención
        public static readonly Color BordeAdvertencia = Hex("#F2BD60"); // borde/acento de advertencia
        public static readonly Color Gris400      = Hex("#94A3B8");
        public static readonly Color Gris700      = Hex("#475569");
        public static readonly Color Verde        = Hex("#2E9E5B"); // acciones positivas
        public static readonly Color Rojo         = Hex("#E5484D"); // errores

        // Tipografía del sistema de diseño: MONTSERRAT, embebida con la app (carpeta Fonts\ junto
        // al ejecutable) y cargada vía PrivateFontCollection → no requiere instalarla en el sistema.
        // Si no se encuentra, cae a Segoe UI para no romper nada.
        private static readonly PrivateFontCollection _pfc = new PrivateFontCollection();
        public static readonly FontFamily FamiliaFuente   = CargarFamilia();
        public static readonly FontFamily FamiliaSemiBold = BuscarEnPfc("Montserrat SemiBold", FamiliaFuente);
        public static readonly string Fuente = FamiliaFuente.Name;

        private static FontFamily BuscarEnPfc(string nombre, FontFamily fallback)
        {
            try { foreach (var fam in _pfc.Families) if (fam.Name.Equals(nombre, StringComparison.OrdinalIgnoreCase)) return fam; }
            catch { }
            return fallback;
        }

        private static FontFamily CargarFamilia()
        {
            try
            {
                string dir = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "Fonts");
                if (Directory.Exists(dir))
                {
                    foreach (var ttf in Directory.GetFiles(dir, "*.ttf"))
                        try { _pfc.AddFontFile(ttf); } catch { }
                    foreach (var fam in _pfc.Families)
                        if (fam.Name.Equals("Montserrat", StringComparison.OrdinalIgnoreCase)) return fam;
                    if (_pfc.Families.Length > 0) return _pfc.Families[0];
                }
            }
            catch { }
            return new FontFamily("Segoe UI");
        }

        /// <summary>Crea una fuente Montserrat (con fallback de estilo/familia si algo no está).</summary>
        public static Font Crear(float pt, FontStyle style = FontStyle.Regular)
        {
            try { return new Font(FamiliaFuente, pt, style); }
            catch { try { return new Font(FamiliaFuente, pt, FontStyle.Regular); } catch { return new Font("Segoe UI", pt, style); } }
        }

        /// <summary>Montserrat SemiBold (peso intermedio, ideal para títulos).</summary>
        public static Font SemiBold(float pt)
        {
            try { return new Font(FamiliaSemiBold, pt, FontStyle.Regular); }
            catch { return Crear(pt, FontStyle.Bold); }
        }

        public static Font Titulo(float pt = 16f)   => SemiBold(pt);          // títulos → SemiBold
        public static Font Normal(float pt = 9.5f)  => Crear(pt, FontStyle.Regular);
        public static Font Bold(float pt = 9.5f)    => Crear(pt, FontStyle.Bold);

        // ── Swap de tipografía: reemplaza la familia de CADA control por Montserrat, conservando
        //    tamaño y estilo. Cubre incluso los fonts "Segoe UI" hardcodeados en los Designer.
        //    Saltea los controles con fuente de emoji (para no romper los íconos/emojis).
        public static void AplicarFuente(Control root)
        {
            try { root.Font = ClonarEnMontserrat(root.Font); } catch { }
            SwapFuenteRecursivo(root);
        }

        private static void SwapFuenteRecursivo(Control cont)
        {
            foreach (Control c in cont.Controls)
            {
                try
                {
                    var f = c.Font;
                    // Saltea fuentes de íconos/emoji y cualquier variante Montserrat ya asignada.
                    if (f != null && !EsFuenteEspecial(f.Name)
                                  && f.FontFamily.Name.IndexOf("Montserrat", StringComparison.OrdinalIgnoreCase) < 0)
                        c.Font = ClonarEnMontserrat(f);
                }
                catch { }
                if (c.HasChildren) SwapFuenteRecursivo(c);
            }
        }

        private static Font ClonarEnMontserrat(Font f)
            => f == null ? Crear(9f) : Crear(f.Size, f.Style);

        // Fuentes de íconos/emoji que NO deben reemplazarse por Montserrat (romperían los glifos).
        private static bool EsFuenteEspecial(string nombre)
        {
            if (string.IsNullOrEmpty(nombre)) return false;
            foreach (var k in new[] { "Emoji", "MDL2", "Fluent Icons", "Symbol", "Wingdings", "Webdings" })
                if (nombre.IndexOf(k, StringComparison.OrdinalIgnoreCase) >= 0) return true;
            return false;
        }

        private static Color Hex(string h)
        {
            h = h.TrimStart('#');
            return Color.FromArgb(
                Convert.ToInt32(h.Substring(0, 2), 16),
                Convert.ToInt32(h.Substring(2, 2), 16),
                Convert.ToInt32(h.Substring(4, 2), 16));
        }

        // ── Colores e íconos por categoría de experiencia ─────────────────────
        // Se identifican por palabra clave (tolerante a los nombres sembrados).
        public static (Color Color, string Emoji) Categoria(string nombre)
        {
            string n = (nombre ?? "").ToLowerInvariant();
            if (Contiene(n, "gastro", "cata", "cocina", "vino")) return (Naranja,        "🍷");
            if (Contiene(n, "arte", "pintura"))                  return (Hex("#F06BA8"), "🎨");
            if (Contiene(n, "teatro", "cultura", "cultural"))    return (Hex("#8B5CF6"), "🎭");
            if (Contiene(n, "aventura", "aire", "natur"))        return (Verde,          "🏕️");
            if (Contiene(n, "tecno", "código", "codigo", "dev")) return (Hex("#3B82F6"), "💻");
            if (Contiene(n, "bienestar", "yoga", "salud", "medit")) return (Hex("#14B8A6"), "🧘");
            if (Contiene(n, "educa", "taller", "clase", "curso")) return (Hex("#38BDF8"), "📚");
            if (Contiene(n, "música", "musica", "concierto"))    return (Hex("#D946EF"), "🎵");
            if (Contiene(n, "foto"))                             return (Coral,          "📷");
            if (Contiene(n, "escape"))                           return (Amarillo,       "🧩");
            return (Coral, "✨");
        }

        private static bool Contiene(string s, params string[] keys)
        { foreach (var k in keys) if (s.Contains(k)) return true; return false; }

        // ── Re-estilizador recursivo ──────────────────────────────────────────
        /// <summary>Moderniza un formulario y todos sus controles con la identidad SUNSET.</summary>
        public static void Aplicar(Control root)
        {
            if (root is Form f)
            {
                // Lienzo lavanda (#F8F9FF): las tarjetas/inputs blancos "levantan" sobre él.
                f.BackColor = Lienzo;

                // Las toolbars/franjas de edición (FlowLayoutPanel) se funden con el lienzo
                // para que solo las tarjetas y los inputs blancos destaquen (look Stitch).
                foreach (Control c in f.Controls)
                    if (c is FlowLayoutPanel flp && (flp.Dock == DockStyle.Top || flp.Dock == DockStyle.Bottom))
                        flp.BackColor = Lienzo;

                // La grilla principal (Dock.Fill) se envuelve en una tarjeta redondeada blanca.
                EnvolverGrillaEnTarjeta(f);
            }
            AplicarFuente(root);   // Montserrat en todos los controles (incluidos los del Designer)
            EstilizarRecursivo(root);
        }

        /// <summary>
        /// Reparenta la grilla principal (DataGridView Dock.Fill, hija directa del form) dentro de
        /// una <see cref="TarjetaPanel"/> redondeada, dándole el aspecto de tarjeta flotante del
        /// sistema de diseño. Idempotente y sin alterar la posición de las barras Top/Bottom.
        /// </summary>
        private static void EnvolverGrillaEnTarjeta(Form f)
        {
            DataGridView grid = null;
            foreach (Control c in f.Controls)
                if (c is DataGridView g && g.Dock == DockStyle.Fill) { grid = g; break; }

            if (grid == null || grid.Parent is TarjetaPanel) return;

            var card = new TarjetaPanel { Dock = DockStyle.Fill, Radio = 10, Padding = new Padding(12) };
            f.Controls.Add(card);
            grid.Parent = card;    // mueve la grilla dentro de la tarjeta (Dock.Fill se conserva)
            // El control Dock.Fill debe quedar en index 0 (frente) para que las barras Top/Bottom
            // reserven su borde y la tarjeta ocupe SOLO el espacio restante (sin solaparlas).
            card.BringToFront();
        }

        private static void EstilizarRecursivo(Control cont)
        {
            foreach (Control c in cont.Controls)
            {
                switch (c)
                {
                    case Button b:            EstilizarBoton(b); break;
                    case DataGridView g:      EstilizarGrid(g); break;
                    case TabControl tc:       EstilizarPestanias(tc); break;
                    case TextBox tb:          tb.BorderStyle = BorderStyle.FixedSingle; tb.BackColor = Color.White; tb.ForeColor = AzulOscuro; break;
                    case ComboBox cb:         cb.FlatStyle = FlatStyle.Flat; cb.BackColor = Color.White; cb.ForeColor = AzulOscuro; break;
                    case NumericUpDown nud:   nud.BorderStyle = BorderStyle.FixedSingle; nud.BackColor = Color.White; nud.ForeColor = AzulOscuro; break;
                    case CheckedListBox clb:  clb.BorderStyle = BorderStyle.FixedSingle; clb.BackColor = Color.White; clb.ForeColor = AzulOscuro; break;
                    case GroupBox gb:         gb.ForeColor = AzulOscuro; gb.Font = Bold(); break;
                    case Label lbl:
                        // Solo recolorear textos "por defecto" (negro/control) — respeta labels ya pintados.
                        if (lbl.ForeColor == SystemColors.ControlText || lbl.ForeColor.ToArgb() == Color.Black.ToArgb())
                            lbl.ForeColor = AzulOscuro;
                        break;
                }
                if (c.HasChildren) EstilizarRecursivo(c);
            }
        }

        // ── Botones ───────────────────────────────────────────────────────────
        private enum RolBoton { Primario, Secundario, Exito, Peligro }

        public static void EstilizarBoton(Button b)
        {
            var rol = ClasificarBoton(b);

            b.FlatStyle = FlatStyle.Flat;
            b.Font = Bold(9.5f);
            b.Cursor = Cursors.Hand;
            b.UseVisualStyleBackColor = false;
            b.Padding = new Padding(12, 0, 12, 0);

            // En barras de flujo (BarraAcciones / BarraFiltros / KPIs) el botón se AUTO-DIMENSIONA a
            // su texto: con Montserrat (más ancha que Segoe) esto evita que el texto se corte y, a la
            // vez, no desperdicia ancho — y se re-ajusta solo al cambiar de idioma. En posiciones
            // absolutas (Designer) se conserva el tamaño fijo para no solaparse con los vecinos.
            if (b.Parent is FlowLayoutPanel)
            {
                b.AutoSize = true;
                b.AutoSizeMode = AutoSizeMode.GrowAndShrink;
                b.MinimumSize = new Size(100, 34);
            }
            else
            {
                b.AutoSize = false;
                if (b.Height < 34) b.Height = 34;             // altura uniforme para todos los botones
            }

            Color bg, fg, bgHover, borde; int bordeSize;
            switch (rol)
            {
                case RolBoton.Secundario: bordeSize = 1; bg = Color.White; fg = AzulOscuro;  bgHover = Gris100;        borde = Gris200; break; // neutro → outline
                case RolBoton.Peligro:    bordeSize = 1; bg = Color.White; fg = CoralTexto;  bgHover = Durazno;        borde = Hex("#F3C4BF"); break; // destructiva → contorno rojo (no compite con el primario)
                case RolBoton.Exito:      bordeSize = 0; bg = VerdeAccion; fg = Color.White; bgHover = Hex("#19663A"); borde = VerdeAccion; break; // positiva → verde accesible
                default:                  bordeSize = 0; bg = CoralAccion; fg = Color.White; bgHover = CoralAccionHover; borde = CoralAccion; break; // principal → coral accesible
            }
            b.FlatAppearance.BorderSize = bordeSize;

            // Estado habilitado/DESHABILITADO: un botón deshabilitado se ve gris (no conserva su color),
            // para que se perciba claramente que no está disponible.
            void AplicarEstado()
            {
                if (b.Enabled) { b.BackColor = bg;      b.ForeColor = fg;      b.FlatAppearance.BorderColor = borde;  b.Cursor = Cursors.Hand; }
                else           { b.BackColor = Gris100; b.ForeColor = Gris400; b.FlatAppearance.BorderColor = Gris200; b.Cursor = Cursors.Default; }
            }
            b.EnabledChanged += (s, e) => AplicarEstado();
            b.MouseEnter += (s, e) => { if (b.Enabled) b.BackColor = bgHover; };
            b.MouseLeave += (s, e) => { if (b.Enabled) b.BackColor = bg; };
            AplicarEstado();
        }

        // Deduce el rol visual del botón a partir de su Tag ("eh.btn.xxx") o su texto.
        // Así la jerarquía de colores se aplica sola en todos los forms, sin marcar cada botón.
        private static RolBoton ClasificarBoton(Button b)
        {
            // Rol EXPLÍCITO vía AccessibleDescription (lo setea el Design System UI.*), sin pisar
            // la clave i18n que vive en Tag. Tiene prioridad sobre la inferencia por palabra.
            switch (b.AccessibleDescription)
            {
                case "rol:primario":   return RolBoton.Primario;
                case "rol:secundario": return RolBoton.Secundario;
                case "rol:peligro":    return RolBoton.Peligro;
                case "rol:exito":      return RolBoton.Exito;
            }
            if (b.DialogResult == DialogResult.Cancel)   return RolBoton.Secundario; // Cancelar de diálogo
            if ((b.Tag as string) == "secundario")       return RolBoton.Secundario;
            if ((b.Tag as string) == "primario")         return RolBoton.Primario;

            string t = TokenBoton(b);
            if (Contiene(t, "baja", "elimin", "borr", "suspend", "archiv", "purg", "quit", "rechaz", "revoc", "cancel", "desactiv"))
                return RolBoton.Peligro;
            if (Contiene(t, "activ", "reactiv", "aprob", "confirm", "desbloq", "habilit"))
                return RolBoton.Exito;
            if (Contiene(t, "guard", "crear", "reserv", "recomend", "gener", "restaur", "aplic", "agreg", "acept", "ingres", "promov", "calific", "renov", "contrat", "asign", "registrar"))
                return RolBoton.Primario;
            return RolBoton.Secundario;                  // nuevo, refrescar, buscar, limpiar, ver, cerrar, volver…
        }

        // Token normalizado (sin acentos) desde el Tag i18n del botón o, si no tiene, su texto.
        private static string TokenBoton(Button b)
        {
            string s = b.Tag as string;
            if (!string.IsNullOrEmpty(s) && s.StartsWith("eh."))
            {
                int i = s.LastIndexOf('.');
                s = i >= 0 ? s.Substring(i + 1) : s;
            }
            else s = b.Text;
            return QuitarAcentos((s ?? "").ToLowerInvariant());
        }

        private static string QuitarAcentos(string s)
        {
            var norm = s.Normalize(System.Text.NormalizationForm.FormD);
            var sb = new System.Text.StringBuilder(norm.Length);
            foreach (char ch in norm)
                if (System.Globalization.CharUnicodeInfo.GetUnicodeCategory(ch) != System.Globalization.UnicodeCategory.NonSpacingMark)
                    sb.Append(ch);
            return sb.ToString();
        }

        private static void Hover(Button b, Color entra, Color sale)
        {
            b.MouseEnter += (s, e) => b.BackColor = entra;
            b.MouseLeave += (s, e) => b.BackColor = sale;
        }

        // ── DataGridView moderno ──────────────────────────────────────────────
        public static void EstilizarGrid(DataGridView g)
        {
            g.EnableHeadersVisualStyles = false;
            g.BackgroundColor = Color.White;
            g.BorderStyle = BorderStyle.None;
            g.GridColor = Gris200;
            g.CellBorderStyle = DataGridViewCellBorderStyle.SingleHorizontal;
            g.RowHeadersVisible = false;
            g.AllowUserToAddRows = false;
            g.AllowUserToResizeRows = false;
            g.RowTemplate.Height = 36;
            g.ColumnHeadersHeight = 40;
            g.ColumnHeadersHeightSizeMode = DataGridViewColumnHeadersHeightSizeMode.DisableResizing;
            g.ColumnHeadersBorderStyle = DataGridViewHeaderBorderStyle.None;

            g.ColumnHeadersDefaultCellStyle.BackColor = GrisEncabezado; // header claro (rediseño 12/2026)
            g.ColumnHeadersDefaultCellStyle.ForeColor = Gris700;
            g.ColumnHeadersDefaultCellStyle.Font = Bold(9.5f);
            g.ColumnHeadersDefaultCellStyle.Alignment = DataGridViewContentAlignment.MiddleLeft;
            g.ColumnHeadersDefaultCellStyle.Padding = new Padding(8, 0, 0, 0);
            g.ColumnHeadersDefaultCellStyle.SelectionBackColor = GrisEncabezado;

            g.DefaultCellStyle.BackColor = Color.White;
            g.DefaultCellStyle.ForeColor = AzulOscuro;
            g.DefaultCellStyle.Font = Normal(9.5f);
            g.DefaultCellStyle.SelectionBackColor = Durazno;          // selección durazno suave (rediseño 12/2026)
            g.DefaultCellStyle.SelectionForeColor = AzulOscuro;
            g.DefaultCellStyle.Padding = new Padding(8, 4, 8, 4);
            g.AlternatingRowsDefaultCellStyle.BackColor = Color.White; // filas blancas (sin alternado)

            // Declutter automático: oculta columnas técnicas (Id*, _*, DVH) al bindear datos.
            g.DataBindingComplete -= OcultarColumnasTecnicas;
            g.DataBindingComplete += OcultarColumnasTecnicas;

            // Estados como etiquetas de color ("chips") en las columnas de estado/situación.
            g.CellPainting -= PintarChipEstado;
            g.CellPainting += PintarChipEstado;

            // Estados guardados como bool (catálogos): "True"/"False" → "Activo"/"Inactivo".
            g.CellFormatting -= FormatearEstadoBool;
            g.CellFormatting += FormatearEstadoBool;

            // Encabezados completos: ninguna columna queda más angosta que su título (antes se leía
            // "Intent", "Antigüed"…, y más en inglés). Se ajusta al pintar, así cubre también los
            // títulos que cambian después (traducción, renombres por código).
            g.CellPainting -= AsegurarAnchoEncabezado;
            g.CellPainting += AsegurarAnchoEncabezado;
        }

        private static void AsegurarAnchoEncabezado(object sender, DataGridViewCellPaintingEventArgs e)
        {
            if (e.RowIndex != -1 || e.ColumnIndex < 0) return;
            var g = (DataGridView)sender;
            var col = g.Columns[e.ColumnIndex];
            var f = g.ColumnHeadersDefaultCellStyle.Font ?? g.Font;
            int necesario = Math.Min(180, TextRenderer.MeasureText(col.HeaderText ?? "", f).Width
                                          + g.ColumnHeadersDefaultCellStyle.Padding.Horizontal + 14);
            if (col.MinimumWidth >= necesario) return;   // solo agranda: respeta un mínimo mayor puesto por la pantalla
            // Fuera del pintado: cambiar el ancho mínimo re-acomoda la grilla.
            g.BeginInvoke((Action)(() =>
            {
                var dg = col.DataGridView;
                if (dg != null && !dg.IsDisposed) col.MinimumWidth = Math.Max(2, necesario);
            }));
        }

        private static void FormatearEstadoBool(object sender, DataGridViewCellFormattingEventArgs e)
        {
            if (e.RowIndex < 0 || e.ColumnIndex < 0 || !(e.Value is bool b)) return;
            var col = ((DataGridView)sender).Columns[e.ColumnIndex];
            // Una casilla (CheckBoxColumn) espera un bool como valor formateado: esas se resuelven al pintar.
            if (col is DataGridViewCheckBoxColumn) return;
            string n = col.DataPropertyName ?? col.Name ?? "";
            if (!_columnasChip.Contains(n) && !_columnasChip.Contains(col.Name ?? "")
                && !n.Equals("Activo", StringComparison.OrdinalIgnoreCase)) return;
            e.Value = b ? I18n.T("eh.estado.activo", "Activo") : I18n.T("eh.estado.inactivo", "Inactivo");
            e.FormattingApplied = true;
        }

        // ── Pestañas (rediseño 12/2026): texto plano y subrayado coral en la activa ──────────
        private static readonly System.Runtime.CompilerServices.ConditionalWeakTable<TabControl, object> _tabsEstilizados =
            new System.Runtime.CompilerServices.ConditionalWeakTable<TabControl, object>();
        private static Font _fTab, _fTabSel;

        public static void EstilizarPestanias(TabControl tc)
        {
            if (tc == null || _tabsEstilizados.TryGetValue(tc, out _)) return;
            _tabsEstilizados.Add(tc, null);
            if (_fTab == null) { _fTab = Normal(10f); _fTabSel = SemiBold(10f); }

            int ancho = 120;
            foreach (TabPage p in tc.TabPages)
            {
                ancho = Math.Max(ancho, TextRenderer.MeasureText(p.Text ?? "", _fTabSel).Width + 36);
                p.BackColor = Lienzo;
                p.UseVisualStyleBackColor = false;
            }
            tc.DrawMode = TabDrawMode.OwnerDrawFixed;
            tc.SizeMode = TabSizeMode.Fixed;
            tc.ItemSize = new Size(Math.Min(ancho, 280), 36);
            tc.DrawItem += DibujarPestania;
            tc.ControlAdded += (s, e) => { if (e.Control is TabPage p) { p.BackColor = Lienzo; p.UseVisualStyleBackColor = false; } };
        }

        private static void DibujarPestania(object sender, DrawItemEventArgs e)
        {
            var tc = (TabControl)sender;
            if (e.Index < 0 || e.Index >= tc.TabPages.Count) return;
            var r = tc.GetTabRect(e.Index);
            bool sel = e.Index == tc.SelectedIndex;
            var fondo = Rectangle.Inflate(r, 2, 2);
            using (var b = new SolidBrush(Lienzo)) e.Graphics.FillRectangle(b, fondo);
            TextRenderer.DrawText(e.Graphics, tc.TabPages[e.Index].Text, sel ? _fTabSel : _fTab, r,
                sel ? CoralTexto : Gris700,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix);
            if (sel)
                using (var b = new SolidBrush(CoralAccion))
                    e.Graphics.FillRectangle(b, r.X + 10, r.Bottom - 3, r.Width - 20, 3);
        }

        // ── Chips de estado en grillas (rediseño 12/2026) ─────────────────────
        // Se aplica solo a columnas cuyo nombre indica un estado; el texto se conserva tal cual y el
        // color sale de palabras clave (o del ForeColor que la pantalla haya puesto a la celda).
        private static readonly HashSet<string> _columnasChip = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            { "Estado", "Situacion", "Situación", "Cuenta", "Decision", "Decisión", "Criticidad", "EstadoTexto" };
        private static readonly HashSet<string> _columnasCategoria = new HashSet<string>(StringComparer.OrdinalIgnoreCase)
            { "Categoria", "Categoría", "NombreCategoria" };
        private static Font _fuenteChip;

        // Oscurece un color (para que el texto del chip tenga contraste sobre su fondo claro).
        private static Color Oscurecer(Color c, double cuanto) => Mezclar(c, Color.Black, cuanto);

        private static void PintarChipEstado(object sender, DataGridViewCellPaintingEventArgs e)
        {
            if (e.RowIndex < 0 || e.ColumnIndex < 0) return;
            var g = sender as DataGridView;
            if (g == null) return;
            var col = g.Columns[e.ColumnIndex];
            bool esCategoria = _columnasCategoria.Contains(col.Name ?? "") || _columnasCategoria.Contains(col.DataPropertyName ?? "");
            if (!esCategoria && !_columnasChip.Contains(col.Name ?? "") && !_columnasChip.Contains(col.DataPropertyName ?? "")) return;
            string txt = e.Value is bool bEstado
                ? (bEstado ? I18n.T("eh.estado.activo", "Activo") : I18n.T("eh.estado.inactivo", "Inactivo"))
                : Convert.ToString(e.FormattedValue);
            if (string.IsNullOrWhiteSpace(txt) || txt == "—" || txt == "-") return;

            // Categoría: el color de la categoría (misma paleta que las tarjetas de experiencias).
            Color explicito = esCategoria ? Oscurecer(Categoria(txt).Color, 0.35)
                                          : g.Rows[e.RowIndex].Cells[e.ColumnIndex].Style.ForeColor;
            var (fg, bg) = TonoChip(txt, explicito);
            if (_fuenteChip == null) _fuenteChip = SemiBold(8.5f);

            e.PaintBackground(e.CellBounds, (e.State & DataGridViewElementStates.Selected) != 0);
            var flags = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPadding;
            Size med = TextRenderer.MeasureText(e.Graphics, txt, _fuenteChip, new Size(int.MaxValue, int.MaxValue), flags);
            int alto = Math.Min(24, e.CellBounds.Height - 8);
            int ancho = Math.Min(med.Width + 20, e.CellBounds.Width - 12);
            if (ancho < 24 || alto < 12) return;   // celda demasiado chica: se pinta normal
            var r = new Rectangle(e.CellBounds.X + 8, e.CellBounds.Y + (e.CellBounds.Height - alto) / 2, ancho, alto);

            var modoPrevio = e.Graphics.SmoothingMode;
            e.Graphics.SmoothingMode = System.Drawing.Drawing2D.SmoothingMode.AntiAlias;
            using (var path = Redondeado(r, alto / 2))
            using (var brocha = new SolidBrush(bg))
                e.Graphics.FillPath(brocha, path);
            e.Graphics.SmoothingMode = modoPrevio;
            TextRenderer.DrawText(e.Graphics, txt, _fuenteChip, r, fg, flags);
            e.Handled = true;
        }

        private static (Color fg, Color bg) TonoChip(string texto, Color explicito)
        {
            if (!explicito.IsEmpty && explicito.ToArgb() != AzulOscuro.ToArgb())
                return (explicito, Mezclar(explicito, Color.White, 0.86));
            string t = QuitarAcentos(texto.ToLowerInvariant());
            if (Contiene(t, "no asist", "sin suscrip", "cancel", "bloque", "vencid", "rechaz", "comprom", "incompat", "invalid", "fall",
                         // EN / PT (la grilla puede mostrar el estado traducido)
                         "declin", "expired", "fail", "blocked", "no-show", "not attend", "recus", "expirad", "bloquead"))
                return (CoralTexto, Hex("#FFE4E1"));
            if (Contiene(t, "inactiv", "desactiv", "de baja", "archivad", "inativ", "deactiv", "archiv"))   // antes que "activ"
                return (Gris700, Hex("#F3F4F6"));
            if (Contiene(t, "pendient", "por vencer", "quedan", "espera", "complet", "suspend", "oferta",
                         "pend", "expiring", "waiting", "full", "offer", "aguard", "lotad"))
                return (Hex("#8A5A00"), Hex("#FFF4D6"));
            if (Contiene(t, "activ", "confirm", "disponib", "pagad", "asisti", "integr", "aprob", "vigente", "formaliz", "ejecutad", "calificad",
                         "ativ", "paid", "pago", "attend", "approv", "valid", "availab", "rated", "formaliz", "execut"))
                return (VerdeAccion, Hex("#EAF6EC"));
            return (Gris700, Hex("#F3F4F6"));
        }

        private static Color Mezclar(Color a, Color b, double haciaB)
        {
            int M(int x, int y) => (int)Math.Round(x + (y - x) * haciaB);
            return Color.FromArgb(M(a.R, b.R), M(a.G, b.G), M(a.B, b.B));
        }

        /// <summary>Rectángulo redondeado (para chips y tarjetas pintadas a mano).</summary>
        public static System.Drawing.Drawing2D.GraphicsPath Redondeado(Rectangle r, int radio)
        {
            int d = Math.Max(1, Math.Min(radio * 2, Math.Min(r.Width, r.Height)));
            var path = new System.Drawing.Drawing2D.GraphicsPath();
            path.AddArc(r.Left, r.Top, d, d, 180, 90);
            path.AddArc(r.Right - d, r.Top, d, d, 270, 90);
            path.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90);
            path.AddArc(r.Left, r.Bottom - d, d, d, 90, 90);
            path.CloseFigure();
            return path;
        }

        private static void OcultarColumnasTecnicas(object sender, DataGridViewBindingCompleteEventArgs e)
        {
            var g = (DataGridView)sender;
            foreach (DataGridViewColumn col in g.Columns)
            {
                string n = col.Name ?? "";
                if (n.StartsWith("Id") || n.StartsWith("_") || n.IndexOf("DVH", StringComparison.OrdinalIgnoreCase) >= 0
                    || n.Equals("DuracionExperienciaMinutos") || n.Equals("FechaHoraExperiencia") || n.Equals("Suscripcion")
                    || n.Equals("Intereses") || n.Equals("Hijos"))
                    col.Visible = false;
            }
            TraducirEncabezados(g);
        }

        /// <summary>
        /// Traduce los encabezados de las grillas bindeadas a ENTIDADES usando el motor de idiomas.
        /// Se invoca al bindear datos (DataBindingComplete) y también al cambiar de idioma en caliente
        /// (desde I18n.TraducirControles), para que los títulos de columna sigan el idioma activo.
        /// Las grillas sobre DataTable/DataView ya traducen sus columnas en su propio formulario y se
        /// excluyen, para no pisarlas.
        /// </summary>
        public static void TraducirEncabezados(DataGridView g)
        {
            if (g == null) return;
            // Grillas con DataTable: solo se traducen las columnas cuyo encabezado sigue siendo el
            // nombre de la columna (no se pisa un encabezado que la pantalla ya haya puesto a mano).
            bool tabla = g.DataSource is System.Data.DataTable || g.DataSource is System.Data.DataView;
            foreach (DataGridViewColumn col in g.Columns)
                if (_encabezados.TryGetValue(col.Name ?? "", out var meta)
                    && (!tabla || string.Equals(col.HeaderText, col.Name, StringComparison.Ordinal)))
                    col.HeaderText = I18n.T(meta.Key, meta.Es);
        }

        // Encabezado de columna por nombre de propiedad → (clave i18n, texto por defecto en español).
        // Único lugar para nombrar de forma prolija y traducible las columnas de las grillas de
        // entidades (Experiencias, Reservas, Categorías, Ciudades, Organizadores, Lista de Espera,
        // Recomendaciones). Las claves col.eh.* se auto-siembran en la BD desde traducciones.tsv.
        private static readonly System.Collections.Generic.Dictionary<string, (string Key, string Es)> _encabezados =
            new System.Collections.Generic.Dictionary<string, (string Key, string Es)>(StringComparer.Ordinal)
            {
                // Comunes
                { "Nombre",            ("col.eh.nombre",            "Nombre") },
                { "Descripcion",       ("col.eh.descripcion",       "Descripción") },
                { "Estado",            ("col.eh.estado",            "Estado") },
                { "Resumen",           ("col.eh.resumen",           "Resumen") },
                { "ResumenEstado",     ("col.eh.resumen",           "Resumen") },
                // Experiencia
                { "NombreCategoria",   ("col.eh.categoria",         "Categoría") },
                { "NombreCiudad",      ("col.eh.ciudad",            "Ciudad") },
                { "Ubicacion",         ("col.eh.ubicacion",         "Ubicación") },
                { "Fecha",             ("col.eh.fecha",             "Fecha") },
                { "HoraInicio",        ("col.eh.hora",              "Hora") },
                { "DuracionMinutos",   ("col.eh.duracion",          "Duración (min)") },
                { "NombreOrganizador", ("col.eh.organizador",       "Organizador") },
                { "CupoMaximo",        ("col.eh.cupomax",           "Cupo máx.") },
                { "CupoDisponible",    ("col.eh.cupodisp",          "Cupo disp.") },
                { "EdadMinima",        ("col.eh.edadmin",           "Edad mín.") },
                { "Premium",           ("col.eh.premium",           "Premium") },
                // Reserva
                { "FechaReserva",      ("col.eh.fechareserva",      "Fecha de reserva") },
                { "FechaCancelacion",  ("col.eh.fechacancelacion",  "Fecha de cancelación") },
                { "MotivoCancelacion", ("col.eh.motivocancelacion", "Motivo de cancelación") },
                { "CantidadInvitados", ("col.eh.invitados",         "Invitados") },
                { "NombreCliente",     ("col.eh.cliente",           "Cliente") },
                { "NombreExperiencia", ("col.eh.experiencia",       "Experiencia") },
                { "NombreEmpleado",    ("col.eh.empleado",          "Empleado") },
                // Ciudad / Organizador
                { "Provincia",         ("col.eh.provincia",         "Provincia") },
                { "Contacto",          ("col.eh.contacto",          "Contacto") },
                { "Telefono",          ("col.eh.telefono",          "Teléfono") },
                { "Mail",              ("col.eh.mail",              "Mail") },
                // Lista de espera
                { "Posicion",          ("col.eh.posicion",          "Posición") },
                { "FechaIngreso",      ("col.eh.fechaingreso",      "Fecha de ingreso") },
                // Rediseño 12/2026: columnas que mostraban el nombre interno del dato o quedaban en español.
                { "FechaOferta",       ("col.eh.fechaoferta",       "Ofrecida") },
                { "Cliente",           ("col.eh.cliente",           "Cliente") },
                { "Experiencia",       ("col.eh.experiencia",       "Experiencia") },
                { "Categoria",         ("col.eh.categoria",         "Categoría") },
                { "Ciudad",            ("col.eh.ciudad",            "Ciudad") },
                { "DNI",               ("col.eh.dni",               "DNI") },
                { "Plan",              ("col.eh.plan",              "Plan") },
                { "Tipo",              ("col.eh.tipo",              "Tipo") },
                { "Importe",           ("col.eh.importe",           "Importe") },
                { "Precio",            ("col.eh.precio",            "Precio") },
                { "Numero",            ("col.eh.numero",            "N.º") },
                { "Comprobante",       ("col.eh.comprobante",       "Comprobante") },
                { "Intentos",          ("col.eh.intentos",          "Intentos") },
                { "Antiguedad",        ("col.eh.antiguedad",        "Antigüedad") },
                { "FechaPago",         ("col.eh.fechapago",         "Fecha de pago") },
                { "Situacion",         ("col.eh.situacion",         "Situación") },
                { "Puntaje",           ("col.eh.puntaje",           "Puntaje") },
                { "Cupo",              ("col.eh.cupo",              "Cupo") },
                { "ReservasMes",       ("col.eh.reservasmes",       "Reservas / mes") },
                { "FechaHoraExperiencia", ("col.eh.fechahora",      "Fecha y hora") },
                { "Ocupacion",         ("col.eh.ocupacion",         "Ocupación") },
                { "EnEspera",          ("col.eh.enespera",          "En espera") },
                { "LugaresReservados", ("col.eh.lugares",           "Lugares reservados") },
            };

        // ── Mensajes elegantes (reemplazo de MessageBox) ──────────────────────
        public enum Tono { Info, Exito, Error, Pregunta }

        public static DialogResult Info(IWin32Window owner, string titulo, string mensaje)     => Mensaje(owner, titulo, mensaje, Tono.Info);
        public static DialogResult Exito(IWin32Window owner, string titulo, string mensaje)    => Mensaje(owner, titulo, mensaje, Tono.Exito);
        public static DialogResult Error(IWin32Window owner, string titulo, string mensaje)    => Mensaje(owner, titulo, mensaje, Tono.Error);
        public static bool Confirmar(IWin32Window owner, string titulo, string mensaje)        => Mensaje(owner, titulo, mensaje, Tono.Pregunta) == DialogResult.OK;

        public static DialogResult Mensaje(IWin32Window owner, string titulo, string mensaje, Tono tono)
        {
            // Mensajes escritos en español en el código: se muestran en el idioma activo si están en el corpus.
            titulo = I18n.PorTexto(titulo);
            mensaje = I18n.PorTexto(mensaje);
            Color acento; string icono;
            switch (tono)
            {
                case Tono.Exito:    acento = Verde;    icono = "✓"; break;
                case Tono.Error:    acento = Rojo;     icono = "✕"; break;
                case Tono.Pregunta: acento = Naranja;  icono = "?"; break;
                default:            acento = Coral;    icono = "★"; break;
            }

            // El diálogo crece con el texto: se mide el mensaje (ancho 300, con corte de palabra) y se
            // agranda el Label y el Form. Mensajes cortos (≤ 70 px) quedan exactamente como antes
            // (420x210); pasado el alto máximo del Form el mensaje va en un panel con scroll.
            const int AnchoMsg = 300, AltoMsgBase = 70, AltoFormBase = 210, AltoFormMax = 480;
            const TextFormatFlags Medida = TextFormatFlags.WordBreak | TextFormatFlags.TextBoxControl;
            var fuenteMsg = Normal(10f);
            int altoTexto = TextRenderer.MeasureText(mensaje ?? "", fuenteMsg, new Size(AnchoMsg, int.MaxValue), Medida).Height + 4;
            int altoMsg   = Math.Max(AltoMsgBase, altoTexto);
            bool conScroll = AltoFormBase + (altoMsg - AltoMsgBase) > AltoFormMax;
            if (conScroll) altoMsg = AltoMsgBase + (AltoFormMax - AltoFormBase);
            int altoForm  = AltoFormBase + (altoMsg - AltoMsgBase);

            using (var dlg = new Form
            {
                FormBorderStyle = FormBorderStyle.None, StartPosition = FormStartPosition.CenterParent,
                Size = new Size(420, altoForm), BackColor = BlancoCalido, ShowInTaskbar = false
            })
            {
                var barra = new Panel { Dock = DockStyle.Top, Height = 6, BackColor = acento };
                var lblIco = new Label { Text = icono, Font = SemiBold(26f), ForeColor = acento,
                    AutoSize = false, TextAlign = ContentAlignment.MiddleCenter, Size = new Size(60, 60), Location = new Point(24, 30) };
                var lblTit = new Label { Text = titulo, Font = Bold(13f), ForeColor = AzulOscuro,
                    AutoSize = false, Location = new Point(96, 34), Size = new Size(300, 28) };
                var lblMsg = new Label { Text = mensaje, Font = fuenteMsg, ForeColor = Gris700,
                    AutoSize = false, Location = new Point(96, 66), Size = new Size(AnchoMsg, altoMsg) };

                Control areaMsg = lblMsg;
                if (conScroll)
                {
                    // Texto más alto que el máximo: el Label (al ancho útil, sin la barra) va dentro de un
                    // panel con scroll vertical del mismo tamaño que tendría el Label.
                    int anchoUtil = AnchoMsg - SystemInformation.VerticalScrollBarWidth;
                    int altoTotal = TextRenderer.MeasureText(mensaje ?? "", fuenteMsg, new Size(anchoUtil, int.MaxValue), Medida).Height + 4;
                    lblMsg.Location = Point.Empty;
                    lblMsg.Size = new Size(anchoUtil, altoTotal);
                    var panelMsg = new Panel { Location = new Point(96, 66), Size = new Size(AnchoMsg, altoMsg),
                        AutoScroll = true, BackColor = BlancoCalido };
                    panelMsg.Controls.Add(lblMsg);
                    areaMsg = panelMsg;
                }

                var ok = new Button { Text = tono == Tono.Pregunta ? I18n.T("eh.btn.confirmar", "Confirmar") : I18n.T("eh.btn.aceptar", "Aceptar"), DialogResult = DialogResult.OK,
                    Size = new Size(120, 36), Location = new Point(dlg.Width - 140, dlg.Height - 52) };
                EstilizarBoton(ok);

                dlg.Controls.Add(lblIco); dlg.Controls.Add(lblTit); dlg.Controls.Add(areaMsg);
                dlg.Controls.Add(ok); dlg.Controls.Add(barra);
                dlg.AcceptButton = ok;

                if (tono == Tono.Pregunta)
                {
                    var cancel = new Button { Text = I18n.T("eh.btn.cancelar", "Cancelar"), DialogResult = DialogResult.Cancel, Tag = "secundario",
                        Size = new Size(110, 36), Location = new Point(dlg.Width - 258, dlg.Height - 52) };
                    EstilizarBoton(cancel);
                    dlg.Controls.Add(cancel);
                    dlg.CancelButton = cancel;
                }

                return dlg.ShowDialog(owner);
            }
        }
    }
}
