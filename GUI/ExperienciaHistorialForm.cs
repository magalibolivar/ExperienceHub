using System;
using System.Data;
using System.Drawing;
using System.Windows.Forms;
using Servicios.Multiidioma;

namespace GUI
{
    /// <summary>
    /// Control de cambios de Experiencia (solo lectura): muestra el historial que registra el trigger
    /// TR_Experiencia_Historial para la experiencia elegida — fecha, usuario, operación y, por cada
    /// columna que cambió, su valor anterior y el nuevo. Se abre desde Experiencias → "Historial de cambios".
    /// </summary>
    public class ExperienciaHistorialForm : FormBase
    {
        private readonly DataGridView _grid;

        public ExperienciaHistorialForm(int idExperiencia, string nombreExperiencia, BLL.Interfaces.IExperienciaService servicio)
        {
            if (servicio == null) throw new ArgumentNullException(nameof(servicio));

            this.Text            = I18n.T("eh.exp.hist.titulo", "Historial de cambios") +
                                   (string.IsNullOrWhiteSpace(nombreExperiencia) ? "" : " — " + nombreExperiencia);
            this.ClientSize      = new Size(860, 480);
            this.MinimumSize     = new Size(640, 360);
            this.StartPosition   = FormStartPosition.CenterParent;
            this.MinimizeBox     = false;
            this.ShowInTaskbar   = false;
            this.BackColor       = Color.White;
            this.Font            = new Font("Segoe UI", 9f);

            var subtitulo = new Label
            {
                Dock = DockStyle.Top, Height = 34, Padding = new Padding(12, 10, 12, 0),
                Text = I18n.T("eh.exp.hist.subtitulo", "Cambios registrados automáticamente sobre esta experiencia (solo lectura)."),
                ForeColor = Color.FromArgb(90, 90, 100)
            };

            _grid = UI.Grilla();
            _grid.ReadOnly = true;
            _grid.AllowUserToDeleteRows = false;
            _grid.AllowUserToResizeRows = false;
            _grid.Margin = new Padding(12);

            var cerrar = UI.Secundario("Cerrar", "eh.btn.cerrar", (s, e) => Close());
            cerrar.DialogResult = DialogResult.Cancel;
            var pie = new FlowLayoutPanel
            {
                Dock = DockStyle.Bottom, Height = 52, FlowDirection = FlowDirection.RightToLeft,
                Padding = new Padding(12, 8, 12, 8), BackColor = Color.White
            };
            pie.Controls.Add(cerrar);
            this.CancelButton = cerrar;

            this.Controls.Add(_grid);
            this.Controls.Add(subtitulo);
            this.Controls.Add(pie);

            // Encabezados traducidos y pesos: las columnas existen recién al completar el enlace.
            _grid.DataBindingComplete += (s, e) =>
            {
                if (!(_grid.DataSource is DataTable dt)) return;
                foreach (DataGridViewColumn col in _grid.Columns)
                    if (dt.Columns.Contains(col.Name)) col.HeaderText = dt.Columns[col.Name].Caption;
                if (_grid.Columns.Contains("Fecha"))     _grid.Columns["Fecha"].FillWeight = 70;
                if (_grid.Columns.Contains("Usuario"))   _grid.Columns["Usuario"].FillWeight = 60;
                if (_grid.Columns.Contains("Operacion")) _grid.Columns["Operacion"].FillWeight = 60;
                if (_grid.Columns.Contains("Campo"))     _grid.Columns["Campo"].FillWeight = 60;
            };
            _grid.DataSource = ArmarTabla(servicio.ObtenerHistorialCambios(idExperiencia));
            UI.ConectarEstadoVacio(_grid, "Esta experiencia todavía no tiene cambios registrados.", "eh.exp.hist.vacio");
        }

        // Una fila por campo cambiado (en un borrado, una por valor que tenía la experiencia).
        private static DataTable ArmarTabla(System.Collections.Generic.List<BE.ExperienciaCambio> cambios)
        {
            var t = new DataTable();
            t.Columns.Add("Fecha",     typeof(string));
            t.Columns.Add("Usuario",   typeof(string));
            t.Columns.Add("Operacion", typeof(string));
            t.Columns.Add("Campo",     typeof(string));
            t.Columns.Add("Anterior",  typeof(string));
            t.Columns.Add("Nuevo",     typeof(string));
            t.Columns["Fecha"].Caption     = I18n.T("eh.exp.hist.col.fecha", "Fecha");
            t.Columns["Usuario"].Caption   = I18n.T("eh.exp.hist.col.usuario", "Usuario");
            t.Columns["Operacion"].Caption = I18n.T("eh.exp.hist.col.operacion", "Operación");
            t.Columns["Campo"].Caption     = I18n.T("eh.exp.hist.col.campo", "Campo");
            t.Columns["Anterior"].Caption  = I18n.T("eh.exp.hist.col.anterior", "Valor anterior");
            t.Columns["Nuevo"].Caption     = I18n.T("eh.exp.hist.col.nuevo", "Valor nuevo");

            foreach (var c in cambios ?? new System.Collections.Generic.List<BE.ExperienciaCambio>())
            {
                string operacion = c.EsBorrado
                    ? I18n.T("eh.exp.hist.op.borrado", "Eliminación")
                    : I18n.T("eh.exp.hist.op.modificacion", "Modificación");
                foreach (var d in c.Diferencias())
                    t.Rows.Add(c.Fecha.ToString("dd/MM/yyyy HH:mm"), c.Usuario ?? "—", operacion,
                               NombreCampo(d.Campo), Valor(d.Anterior), c.EsBorrado ? "—" : Valor(d.Nuevo));
            }
            return t;
        }

        private static string Valor(string v) => string.IsNullOrEmpty(v) ? "—" : I18n.PorTexto(v);

        private static string NombreCampo(string campo)
        {
            switch (campo)
            {
                case "Nombre":      return I18n.T("eh.exp.hist.campo.nombre", "Nombre");
                case "Fecha":       return I18n.T("eh.exp.hist.campo.fecha", "Fecha");
                case "Hora":        return I18n.T("eh.exp.hist.campo.hora", "Hora de inicio");
                case "Duracion":    return I18n.T("eh.exp.hist.campo.duracion", "Duración (min)");
                case "CupoMaximo":  return I18n.T("eh.exp.hist.campo.cupo", "Cupo máximo");
                case "EdadMinima":  return I18n.T("eh.exp.hist.campo.edad", "Edad mínima");
                case "Premium":     return I18n.T("eh.exp.hist.campo.premium", "Premium");
                case "Estado":      return I18n.T("eh.exp.hist.campo.estado", "Estado");
                case "Organizador": return I18n.T("eh.exp.hist.campo.organizador", "Organizador");
                case "Ubicacion":   return I18n.T("eh.exp.hist.campo.ubicacion", "Ubicación");
                default:            return campo;
            }
        }
    }
}
