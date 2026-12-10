using System;
using System.Drawing;
using System.Windows.Forms;

namespace GUI
{
    /// <summary>
    /// Diálogo simple de entrada de texto (con opción de máscara para contraseñas), reutilizable
    /// sin dependencias del Designer. Devuelve el texto en <see cref="InputText"/> y DialogResult.OK
    /// si el usuario confirma. (Equivalente al InputDialog de Stach.)
    /// </summary>
    public class InputDialog : Form
    {
        private readonly TextBox _txt;
        private readonly Label   _lbl;
        private readonly Button  _ok, _cancel;

        public string InputText => _txt.Text;

        public InputDialog(string titulo, string prompt, bool esPassword)
        {
            this.Text            = titulo;
            this.ClientSize      = new Size(420, 150);
            this.FormBorderStyle = FormBorderStyle.FixedDialog;
            this.StartPosition   = FormStartPosition.CenterParent;
            this.MaximizeBox     = false;
            this.MinimizeBox     = false;
            this.BackColor       = Color.White;
            this.Font            = Estilo.Crear(9f);
            // No hereda de FormBase: estilo del sistema + traducción de textos fijos + preferencias.
            this.Shown += (s, e) =>
            {
                try { Estilo.Aplicar(this); } catch { }
                try { I18n.TraducirPorTexto(this); } catch { }
                try { PreferenciasUI.Aplicar(this); } catch { }
                Acomodar();   // el estilo cambia fuente/padding de los botones y la traducción, los textos
            };
            try { string ico = System.IO.Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "icon.ico"); if (System.IO.File.Exists(ico)) this.Icon = new Icon(ico); } catch { }

            var lbl = _lbl = new Label { Text = prompt, Location = new Point(16, 16), Size = new Size(388, 40), AutoSize = false };

            _txt = new TextBox { Location = new Point(18, 60), Size = new Size(384, 24) };
            if (esPassword) _txt.UseSystemPasswordChar = true;

            var ok = _ok = new Button
            {
                Text = "Aceptar", DialogResult = DialogResult.OK,
                Location = new Point(196, 100), Size = new Size(100, 34), AccessibleDescription = "rol:primario",
                FlatStyle = FlatStyle.Flat, BackColor = Color.FromArgb(255, 107, 107),
                ForeColor = Color.White, Cursor = Cursors.Hand
            };
            ok.FlatAppearance.BorderSize = 0;

            var cancel = _cancel = new Button
            {
                Text = "Cancelar", DialogResult = DialogResult.Cancel,
                Location = new Point(304, 100), Size = new Size(100, 34), AccessibleDescription = "rol:secundario",
                FlatStyle = FlatStyle.Flat, BackColor = Color.White,
                ForeColor = Color.FromArgb(90, 90, 100), Cursor = Cursors.Hand
            };
            cancel.FlatAppearance.BorderColor = Color.FromArgb(226, 232, 240);

            this.Controls.AddRange(new Control[] { lbl, _txt, ok, cancel });
            this.AcceptButton = ok;
            this.CancelButton  = cancel;
            Acomodar();
        }

        // Ubica los controles según el contenido real: el mensaje crece en alto (varias líneas) y
        // cada botón toma el ancho de su texto con la fuente/padding del estilo (mínimo 110), así
        // "Cancelar"/"Aceptar" no se cortan en ningún idioma. El formulario se ajusta al resultado.
        private void Acomodar()
        {
            const int margen = 16, separacion = 8, altoBoton = 34;
            int ancho = ClientSize.Width - 2 * margen;
            int altoMsg = TextRenderer.MeasureText(_lbl.Text ?? "", _lbl.Font, new Size(ancho, int.MaxValue),
                              TextFormatFlags.WordBreak | TextFormatFlags.TextBoxControl).Height + 4;
            _lbl.SetBounds(margen, margen, ancho, Math.Max(20, altoMsg));
            _txt.SetBounds(margen + 2, _lbl.Bottom + 8, ancho - 4, _txt.Height);

            int wCancel = AnchoBoton(_cancel), wOk = AnchoBoton(_ok);
            int y = _txt.Bottom + margen;
            _cancel.SetBounds(ClientSize.Width - margen - wCancel, y, wCancel, altoBoton);
            _ok.SetBounds(_cancel.Left - separacion - wOk, y, wOk, altoBoton);
            ClientSize = new Size(ClientSize.Width, y + altoBoton + margen);
        }

        private static int AnchoBoton(Button b)
            => Math.Max(110, TextRenderer.MeasureText(b.Text ?? "", b.Font).Width + b.Padding.Horizontal + 20);
    }
}
