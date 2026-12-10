using System;
using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using System.Windows.Forms;
using Servicios.Multiidioma;

namespace GUI
{
    /// <summary>
    /// Helper de traducción para los formularios code-only de ExperienceHub.
    /// Reutiliza el motor Observer/Traductor existente: cada control cuyo Tag sea una
    /// clave "eh.*" se traduce solo. Así los forms nuevos participan del cambio de idioma
    /// en caliente igual que los formularios clásicos.
    ///
    /// Rediseño 12/2026 — TRADUCCIÓN POR TEXTO: muchos textos de pantalla estaban escritos en
    /// español directo en el código (sin clave). En vez de tocar cientos de líneas, se traducen
    /// por su texto: si el texto en español de un control figura en el corpus (traducciones.tsv),
    /// se muestra el de esa misma clave en el idioma activo. Se recuerda el texto original, así
    /// que al volver a Español se restaura. Solo actúa sobre controles SIN clave propia en el Tag.
    /// </summary>
    internal static class I18n
    {
        public static string T(string clave, string fallback)
        {
            var t = Traductor.ObtenerTraducciones(GestorIdioma.IdiomaActual);
            return t != null && t.ContainsKey(clave) ? t[clave].Texto : fallback;
        }

        /// <summary>Recorre el árbol de controles y traduce los que tengan un Tag "eh.*".</summary>
        public static void TraducirControles(Control root)
        {
            foreach (Control c in root.Controls)
            {
                if (c.Tag is string clave && clave.StartsWith("eh."))
                    c.Text = T(clave, c.Text);
                if (c is DataGridView dgv) Estilo.TraducirEncabezados(dgv);
                if (c.HasChildren) TraducirControles(c);
            }
        }

        // ══════════════════════════ Traducción por texto ══════════════════════════

        // Texto en español (normalizado) → clave del corpus.
        private static Dictionary<string, string> _claveDeTexto;
        // Claves del corpus (para saber si un Tag es una clave de traducción).
        private static HashSet<string> _claves;
        // Clave → sus textos (normalizados) en los 4 idiomas del corpus.
        private static Dictionary<string, HashSet<string>> _textosDeClave;
        // Cache del diccionario del idioma activo (ObtenerTraducciones arma un merge cada vez).
        private static string _cacheIdioma;
        private static object _cacheFuente;
        private static IDictionary<string, Traduccion> _cacheDict;

        private sealed class Estado { public string Original; public string Puesto; }
        private static readonly ConditionalWeakTable<Control, Estado> _estado = new ConditionalWeakTable<Control, Estado>();
        private static readonly ConditionalWeakTable<DataGridViewColumn, Estado> _estadoCol = new ConditionalWeakTable<DataGridViewColumn, Estado>();
        private static readonly ConditionalWeakTable<Control, object> _enganchados = new ConditionalWeakTable<Control, object>();
        [ThreadStatic] private static bool _aplicando;

        private static void CargarMapa()
        {
            if (_claveDeTexto != null) return;
            var mapa = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
            var claves = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            var textos = new Dictionary<string, HashSet<string>>(StringComparer.OrdinalIgnoreCase);
            try
            {
                foreach (var idi in Traductor.ObtenerIdiomasHardcode())
                    foreach (var kv in Traductor.ObtenerTraduccionesHardcode(idi))
                    {
                        if (!textos.TryGetValue(kv.Key, out var set))
                            textos[kv.Key] = set = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
                        set.Add(Clave(kv.Value?.Texto));
                    }
                foreach (var kv in Traductor.ObtenerTraduccionesHardcode(Traductor.ObtenerIdiomaDefault()))
                {
                    claves.Add(kv.Key);
                    string norm = Clave(kv.Value?.Texto);
                    if (norm.Length >= 2 && !mapa.ContainsKey(norm)) mapa[norm] = kv.Key;
                }
            }
            catch { }
            _claves = claves;
            _textosDeClave = textos;
            _claveDeTexto = mapa;
        }

        private static string Normalizar(string s)
        {
            if (string.IsNullOrEmpty(s)) return "";
            s = UI.SinIcono(s.Trim()).Trim();
            if (s.EndsWith(":")) s = s.Substring(0, s.Length - 1).TrimEnd();
            if (s.EndsWith("*")) s = s.Substring(0, s.Length - 1).TrimEnd();
            return s;
        }

        // Forma de comparación: normalizado + mayúsculas invariantes.
        private static string Clave(string s) => Normalizar(s).ToUpperInvariant();

        private static bool EsEspanol()
        {
            var id = GestorIdioma.IdiomaActual?.Id;
            return string.IsNullOrEmpty(id) || id.Equals("ES", StringComparison.OrdinalIgnoreCase);
        }

        private static IDictionary<string, Traduccion> DictActual()
        {
            string id = GestorIdioma.IdiomaActual?.Id ?? "ES";
            object fuente = GestorIdioma.TradActuales;
            if (_cacheDict == null || _cacheIdioma != id || !ReferenceEquals(_cacheFuente, fuente))
            {
                _cacheDict = Traductor.ObtenerTraducciones(GestorIdioma.IdiomaActual);
                _cacheIdioma = id;
                _cacheFuente = fuente;
            }
            return _cacheDict;
        }

        /// <summary>Traduce un texto suelto escrito en español (mensajes, títulos de diálogo).</summary>
        public static string PorTexto(string texto)
        {
            if (string.IsNullOrEmpty(texto) || EsEspanol()) return texto;
            CargarMapa();
            string norm = Normalizar(texto);
            if (!_claveDeTexto.TryGetValue(Clave(texto), out string clave)) return texto;
            var dict = DictActual();
            if (dict == null || !dict.TryGetValue(clave, out var tr) || string.IsNullOrWhiteSpace(tr?.Texto)) return texto;
            return Reaplicar(texto, norm, tr.Texto);
        }

        // Conserva lo que rodeaba al texto (ícono adelante, ":" o "*" al final) y las MAYÚSCULAS.
        private static string Reaplicar(string original, string norm, string traducido)
        {
            string t = original.Trim();
            int i = t.IndexOf(norm, StringComparison.OrdinalIgnoreCase);
            string pre = i > 0 ? t.Substring(0, i) : "";
            string suf = i >= 0 && i + norm.Length < t.Length ? t.Substring(i + norm.Length) : "";
            bool mayus = norm.Length > 2 && norm == norm.ToUpperInvariant() && norm != norm.ToLowerInvariant();
            if (mayus) traducido = traducido.ToUpperInvariant();
            // Si la traducción ya trae el «*» o el «:» final, no se repite («Last name * *»).
            if (suf.Trim().Length > 0 && traducido.TrimEnd().EndsWith(suf.Trim(), StringComparison.Ordinal)) suf = "";
            if (pre.Trim().Length > 0 && traducido.TrimStart().StartsWith(pre.Trim(), StringComparison.Ordinal)) pre = "";
            return pre + traducido + suf;
        }

        /// <summary>
        /// Traduce por texto todo el árbol de controles y lo deja "enganchado": los controles que
        /// se agreguen o cambien de texto después también se traducen solos.
        /// </summary>
        public static void TraducirPorTexto(Control root)
        {
            if (root == null || root.IsDisposed) return;
            CargarMapa();
            Aplicar(root);
            // Sobre una copia: un TextChanged puede agregar o quitar controles mientras se recorre.
            foreach (var c in root.Controls.Cast<Control>().ToArray()) TraducirPorTexto(c);
            if (root is DataGridView g)
                foreach (DataGridViewColumn col in g.Columns) AplicarColumna(col);
            Enganchar(root);
        }

        private static void Enganchar(Control c)
        {
            if (_enganchados.TryGetValue(c, out _)) return;
            _enganchados.Add(c, null);
            c.TextChanged += (s, e) => { if (!_aplicando) Aplicar((Control)s); };
            c.ControlAdded += (s, e) => TraducirPorTexto(e.Control);
            if (c is DataGridView g)
            {
                g.DataBindingComplete += (s, e) => { foreach (DataGridViewColumn col in g.Columns) AplicarColumna(col); };
                g.ColumnAdded += (s, e) => AplicarColumna(e.Column);
            }
        }

        private static bool Traducible(Control c)
        {
            if (c is TextBoxBase || c is ComboBox || c is ListControl || c is NumericUpDown || c is DateTimePicker
                || c is DataGridView || c is TreeView || c is ListView || c is Form || c is MdiClient || c is WebBrowser)
                return false;
            return c is Label || c is ButtonBase || c is GroupBox || c is TabPage;
        }

        private static void Aplicar(Control c)
        {
            if (c == null || c.IsDisposed || !Traducible(c)) return;
            var est = _estado.GetValue(c, k => new Estado { Original = k.Text, Puesto = k.Text });
            // Si el código cambió el texto (no fuimos nosotros), ese es el nuevo original.
            if (!string.Equals(c.Text, est.Puesto, StringComparison.Ordinal)) est.Original = c.Text;

            string nuevo;
            if (c.Tag is string tag && _claves != null && _claves.Contains(tag))
            {
                // Con clave en el Tag: se usa esa clave (algunas pantallas no la traducían solas).
                // Se respeta un prefijo de ícono que tuviera el texto original.
                // Solo si el texto ES el de la clave (en algún idioma): si trae un valor agregado
                // (por ejemplo "Pendientes: 86"), lo maneja la pantalla y no se toca.
                string tr = T(tag, null);
                string norm = Normalizar(est.Original);
                if (string.IsNullOrEmpty(tr) || !_textosDeClave.TryGetValue(tag, out var conocidos) || !conocidos.Contains(Clave(est.Original)))
                {
                    if (c.Text != null && c.Text.Contains(" & "))
                    {
                        if (c is Label l2) l2.UseMnemonic = false;
                        else if (c is ButtonBase b2) b2.UseMnemonic = false;
                    }
                    est.Puesto = c.Text;
                    return;
                }
                nuevo = Reaplicar(est.Original, norm, Normalizar(tr));
            }
            else
                nuevo = EsEspanol() ? est.Original : PorTexto(est.Original);
            // Un "&" entre espacios ("Demand & capacity") es texto, no un atajo de teclado.
            if (nuevo != null && nuevo.Contains(" & "))
            {
                if (c is Label lbl) lbl.UseMnemonic = false;
                else if (c is ButtonBase btn) btn.UseMnemonic = false;
            }
            if (!string.Equals(nuevo, c.Text, StringComparison.Ordinal))
            {
                _aplicando = true;
                try { c.Text = nuevo; } finally { _aplicando = false; }
            }
            est.Puesto = c.Text;
        }

        private static void AplicarColumna(DataGridViewColumn col)
        {
            if (col == null) return;
            var est = _estadoCol.GetValue(col, k => new Estado { Original = k.HeaderText, Puesto = k.HeaderText });
            if (!string.Equals(col.HeaderText, est.Puesto, StringComparison.Ordinal)) est.Original = col.HeaderText;
            string nuevo = EsEspanol() ? est.Original : PorTexto(est.Original);
            if (!string.Equals(nuevo, col.HeaderText, StringComparison.Ordinal)) col.HeaderText = nuevo;
            est.Puesto = col.HeaderText;
        }

        /// <summary>Retraduce por texto todos los formularios abiertos (al cambiar de idioma).</summary>
        public static void RetraducirTodo()
        {
            foreach (var f in Application.OpenForms.Cast<Form>().ToArray()) TraducirPorTexto(f);
        }
    }
}
