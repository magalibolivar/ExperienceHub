#if DEBUG
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace GUI
{
    /// <summary>
    /// SOLO DEBUG — Herramienta de documentación: recorre todas las pantallas habilitadas y guarda
    /// una captura PNG de cada una (y de cada pestaña) para la carpeta del Trabajo de Diploma.
    /// Se activa únicamente si existe el archivo «capturar.flag» junto a GUI.exe; las imágenes
    /// quedan en la subcarpeta «capturas». No se compila en Release.
    /// </summary>
    internal static class Capturas
    {
        private static string Base => AppDomain.CurrentDomain.BaseDirectory;
        private static string Dir => Path.Combine(Base, "capturas");
        private static bool Activo => File.Exists(Path.Combine(Base, "capturar.flag"));

        public static void EngancharLogin(Form login)
        {
            if (!Activo) return;
            login.Shown += async (s, e) =>
            {
                await Task.Delay(2500);
                Directory.CreateDirectory(Dir);
                login.TopMost = true; login.Activate();       // que ninguna otra ventana la tape
                await Task.Delay(400);
                Guardar(login, "00_login", soloCliente: false);
                login.TopMost = false;
            };
        }

        public static void EngancharMenu(Form menu, Func<MenuLateral> lateral)
        {
            if (!Activo) return;
            // F12: captura manual de lo que se ve (para pasos que el recorrido no alcanza).
            menu.KeyPreview = true;
            menu.KeyDown += async (s, e) =>
            {
                if (e.KeyCode != Keys.F12) return;
                e.Handled = true;
                Directory.CreateDirectory(Dir);
                var modal = Application.OpenForms.Cast<Form>().FirstOrDefault(f => f.Modal && f.Visible);
                var destino = modal ?? menu;
                destino.TopMost = true; destino.Activate();     // que ninguna otra ventana la tape
                await Task.Delay(500);
                Guardar(destino, "manual_" + DateTime.Now.ToString("HHmmss"), soloCliente: modal == null);
                destino.TopMost = false;
            };
            // El recorrido automático corre solo si el archivo dice «recorrido» (si no, queda solo F12).
            bool recorrido = false;
            try { recorrido = File.ReadAllText(Path.Combine(Base, "capturar.flag")).IndexOf("recorrido", StringComparison.OrdinalIgnoreCase) >= 0; } catch { }
            if (!recorrido) return;
            menu.Shown += async (s, e) =>
            {
                try { await Recorrer(menu, lateral()); }
                catch (Exception ex) { Log("ERROR recorrido: " + ex); }
            };
        }

        private static async Task Recorrer(Form menu, MenuLateral lat)
        {
            Directory.CreateDirectory(Dir);
            await Task.Delay(3000);
            menu.TopMost = true;
            menu.Activate();
            Guardar(menu, "01_inicio");

            int n = 2;
            var grupos = lat?.AccesosPorGrupo() ?? new List<KeyValuePair<ToolStripMenuItem, List<ToolStripMenuItem>>>();
            foreach (var g in grupos)
            {
                foreach (var it in g.Value)
                {
                    string nombre = $"{n++:00}_{Slug(MenuLateral.Limpiar(g.Key?.Text ?? "otros"))}_{Slug(MenuLateral.Limpiar(it.Text))}";
                    // Si la opción abre un diálogo modal, el vigía lo captura y lo cierra.
                    var vigia = new Timer { Interval = 2500 };
                    vigia.Tick += (s, e) =>
                    {
                        vigia.Stop();
                        var modal = Application.OpenForms.Cast<Form>().FirstOrDefault(f => f.Modal && f.Visible);
                        if (modal != null)
                        {
                            Guardar(modal, nombre + "_dialogo", soloCliente: false);
                            modal.Close();
                        }
                    };
                    vigia.Start();
                    try { it.PerformClick(); }
                    catch (Exception ex) { Log($"ERROR {nombre}: {ex.Message}"); }
                    await Task.Delay(2800);
                    vigia.Stop(); vigia.Dispose();

                    var hijo = menu.ActiveMdiChild;
                    if (hijo == null || hijo is InicioForm) continue;
                    Guardar(menu, nombre);

                    // Una captura por pestaña (la primera ya quedó en la captura anterior).
                    var tabs = Todos(hijo).OfType<TabControl>().FirstOrDefault(t => t.Visible && t.TabCount > 1);
                    if (tabs != null)
                        for (int t = 1; t < tabs.TabCount; t++)
                        {
                            try { tabs.SelectedIndex = t; } catch { continue; }
                            await Task.Delay(1800);
                            Guardar(menu, $"{nombre}_pestania{t + 1}");
                        }

                    try { hijo.Close(); } catch { }
                    await Task.Delay(900);
                }
            }
            menu.TopMost = false;
            File.WriteAllText(Path.Combine(Dir, "_listo.txt"), DateTime.Now.ToString("s"));
        }

        private static IEnumerable<Control> Todos(Control raiz)
        {
            foreach (Control c in raiz.Controls)
            {
                yield return c;
                foreach (var h in Todos(c)) yield return h;
            }
        }

        private static void Guardar(Form f, string nombre, bool soloCliente = true)
        {
            try
            {
                f.Refresh();
                Application.DoEvents();
                // La app no declara soporte de DPI: Windows la escala y sus coordenadas son "lógicas",
                // mientras que CopyFromScreen copia píxeles físicos. Se pasa el rectángulo a físico.
                var r = soloCliente ? f.RectangleToScreen(f.ClientRectangle) : f.Bounds;
                r.Intersect(Screen.FromControl(f).Bounds);
                float k = EscalaFisica();
                r = new Rectangle((int)Math.Round(r.X * k), (int)Math.Round(r.Y * k), (int)Math.Round(r.Width * k), (int)Math.Round(r.Height * k));
                if (r.Width <= 0 || r.Height <= 0) return;
                using (var bmp = new Bitmap(r.Width, r.Height))
                using (var g = Graphics.FromImage(bmp))
                {
                    g.CopyFromScreen(r.Location, Point.Empty, r.Size);
                    bmp.Save(Path.Combine(Dir, nombre + ".png"), ImageFormat.Png);
                }
                Log("OK " + nombre);
            }
            catch (Exception ex) { Log($"ERROR guardar {nombre}: {ex.Message}"); }
        }

        [DllImport("gdi32.dll")] private static extern int GetDeviceCaps(IntPtr hdc, int index);
        private const int HORZRES = 8, DESKTOPHORZRES = 118;

        private static float EscalaFisica()
        {
            try
            {
                using (var g = Graphics.FromHwnd(IntPtr.Zero))
                {
                    IntPtr hdc = g.GetHdc();
                    try
                    {
                        int logico = GetDeviceCaps(hdc, HORZRES), fisico = GetDeviceCaps(hdc, DESKTOPHORZRES);
                        return logico > 0 && fisico > 0 ? (float)fisico / logico : 1f;
                    }
                    finally { g.ReleaseHdc(hdc); }
                }
            }
            catch { return 1f; }
        }

        private static string Slug(string s)
        {
            if (string.IsNullOrWhiteSpace(s)) return "x";
            var limpio = new string(s.Normalize(System.Text.NormalizationForm.FormD)
                .Where(ch => System.Globalization.CharUnicodeInfo.GetUnicodeCategory(ch) != System.Globalization.UnicodeCategory.NonSpacingMark)
                .Select(ch => char.IsLetterOrDigit(ch) ? char.ToLowerInvariant(ch) : '-').ToArray());
            while (limpio.Contains("--")) limpio = limpio.Replace("--", "-");
            limpio = limpio.Trim('-');
            return limpio.Length > 40 ? limpio.Substring(0, 40) : limpio;
        }

        private static void Log(string m)
        {
            try { File.AppendAllText(Path.Combine(Dir, "_log.txt"), DateTime.Now.ToString("HH:mm:ss ") + m + Environment.NewLine); } catch { }
        }
    }
}
#endif
