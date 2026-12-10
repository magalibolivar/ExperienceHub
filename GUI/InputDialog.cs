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
            };
            try { string ico = System.IO.Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "icon.ico"); if (System.IO.File.Exists(ico)) this.Icon = new Icon(ico); } catch { }

            var lbl = new Label { Text = prompt, Location = new Point(16, 16), Size = new Size(388, 40), AutoSize = false };

            _txt = new TextBox { Location = new Point(18, 60), Size = new Size(384, 24) };
            if (esPassword) _txt.UseSystemPasswordChar = true;

            var ok = new Button
            {
                Text = "Aceptar", DialogResult = DialogResult.OK,
                Location = new Point(196, 100), Size = new Size(100, 34), AccessibleDescription = "rol:primario",
                FlatStyle = FlatStyle.Flat, BackColor = Color.FromArgb(255, 107, 107),
                ForeColor = Color.White, Cursor = Cursors.Hand
            };
            ok.FlatAppearance.BorderSize = 0;

            var cancel = new Button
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
        }
    }
}
