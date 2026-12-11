using System;
using System.Windows.Forms;

namespace GUI
{
    /// <summary>
    /// Mantiene sincronizados la fila seleccionada de una grilla ABM y el panel de edición.
    ///
    /// Problema que resuelve: al reasignar el DataSource, el DataGridView pone como fila actual la
    /// PRIMERA y dispara SelectionChanged; y ClearSelection() no quita la fila actual (CurrentRow),
    /// así que un SelectionChanged posterior volvía a cargar esa primera fila en el panel. Resultado:
    /// tras Guardar, el panel quedaba apuntando a otra entidad y un segundo Guardar la modificaba.
    ///
    /// Reglas:
    ///   • Recargar(datos, id): rebindea con los eventos suspendidos y vuelve a seleccionar por Id;
    ///     si el Id ya no está (filtro, baja) o es 0, deselecciona DE VERDAD (CurrentCell = null)
    ///     y deja el panel en modo «Nueva».
    ///   • El panel se carga SOLO desde la fila seleccionada; sin fila seleccionada, se limpia.
    ///     Mientras la grilla mueve la selección (estado intermedio sin filas seleccionadas pero con
    ///     fila actual) no se toca el panel.
    ///   • El DataGridView vuelve a la primera fila cuando se muestra, rebindea o recibe el foco sin
    ///     clic: esos cambios no son del usuario (la grilla no tiene el foco, o es la auto-selección
    ///     de OnEnter) y se restaura (en diferido) la selección deseada.
    ///   • El panel solo se recarga cuando cambia la entidad, para no pisar ediciones en curso.
    /// </summary>
    public sealed class SincronizadorSeleccion<T> where T : class
    {
        private readonly DataGridView _grid;
        private readonly Func<T, int> _id;
        private readonly Action<T> _mostrarEnPanel;
        private readonly Action _limpiarPanel;
        private int _suspendido;
        private int _idDeseado;      // entidad que DEBE estar seleccionada (0 = ninguna)
        private int _idEnPanel = -1; // entidad que muestra el panel (0 = «Nueva»; -1 = desconocido)
        private bool _entrandoSinClic; // la grilla recibe foco sin clic: su OnEnter auto-selecciona la 1ª fila

        public SincronizadorSeleccion(DataGridView grid, Func<T, int> id, Action<T> mostrarEnPanel, Action limpiarPanel)
        {
            _grid           = grid ?? throw new ArgumentNullException(nameof(grid));
            _id             = id ?? throw new ArgumentNullException(nameof(id));
            _mostrarEnPanel = mostrarEnPanel ?? throw new ArgumentNullException(nameof(mostrarEnPanel));
            _limpiarPanel   = limpiarPanel ?? throw new ArgumentNullException(nameof(limpiarPanel));

            _grid.SelectionChanged    += (s, e) => AlCambiarSeleccion();
            _grid.CurrentCellChanged  += (s, e) => AlCambiarSeleccion();
            _grid.DataBindingComplete += (s, e) => ReaplicarDiferido();
            _grid.VisibleChanged      += (s, e) => { if (_grid.Visible) ReaplicarDiferido(); };
            _grid.HandleCreated       += (s, e) => ReaplicarDiferido();
            // Al recibir el foco sin clic (apertura del formulario, Tab), DataGridView.OnEnter hace
            // actual la primera celda DESPUÉS de disparar Enter: esa auto-selección no es del usuario.
            _grid.Enter += (s, e) =>
            {
                if (Control.MouseButtons != MouseButtons.None || _grid.CurrentCell != null) return;
                _entrandoSinClic = true;
                if (_grid.IsHandleCreated)
                    _grid.BeginInvoke((Action)(() => { _entrandoSinClic = false; if (!_grid.IsDisposed) Aplicar(forzarPanel: false); }));
                else
                    _entrandoSinClic = false;
            };
        }

        /// <summary>Id de la entidad seleccionada (la que edita el panel); 0 = ninguna.</summary>
        public int IdSeleccionado => _idDeseado;

        /// <summary>Rebindea la grilla y vuelve a seleccionar <paramref name="idASeleccionar"/> (0 = ninguna).
        /// <paramref name="configurar"/> (columnas, formatos) corre con los eventos suspendidos.
        /// El panel se recarga siempre (los datos pueden haber cambiado).</summary>
        public void Recargar(object datos, int idASeleccionar, Action configurar = null)
        {
            _idDeseado = idASeleccionar;
            _suspendido++;
            try
            {
                _grid.DataSource = datos;
                configurar?.Invoke();
            }
            finally { _suspendido--; }
            Aplicar(forzarPanel: true);
        }

        /// <summary>Selecciona la fila con ese Id (si está visible) y la carga en el panel; si no está,
        /// deselecciona y limpia el panel. Devuelve true si la encontró.</summary>
        public bool Seleccionar(int id)
        {
            _idDeseado = id;
            return Aplicar(forzarPanel: true);
        }

        /// <summary>Sin selección: panel en modo «Nueva».</summary>
        public void Deseleccionar() => Seleccionar(0);

        // Lleva la grilla y el panel al estado deseado (_idDeseado).
        private bool Aplicar(bool forzarPanel)
        {
            DataGridViewRow fila = Buscar(_idDeseado);

            _suspendido++;
            try
            {
                if (fila != null)
                {
                    var celda = PrimeraCeldaVisible(fila);
                    if (celda != null && _grid.CurrentCell != celda) _grid.CurrentCell = celda;
                    if (_grid.SelectedRows.Count != 1 || !fila.Selected)
                    {
                        _grid.ClearSelection();
                        fila.Selected = true;
                    }
                }
                else
                {
                    if (_grid.CurrentCell != null) _grid.CurrentCell = null;   // ClearSelection solo no alcanza
                    if (_grid.SelectedRows.Count > 0 || _grid.SelectedCells.Count > 0) _grid.ClearSelection();
                }
            }
            finally { _suspendido--; }

            if (fila != null)
            {
                if (_grid.IsHandleCreated && fila.Index >= 0 && !fila.Displayed)
                    try { _grid.FirstDisplayedScrollingRowIndex = fila.Index; } catch (InvalidOperationException) { }
                MostrarSiCambio((T)fila.DataBoundItem, forzarPanel);
                return true;
            }
            _idDeseado = 0;
            LimpiarSiCambio(forzarPanel);
            return false;
        }

        // Re-aplica cuando el DataGridView pudo haber vuelto a la primera fila por su cuenta (al
        // mostrarse/crear el handle/rebindear). Diferido: corre DESPUÉS de que la grilla termine.
        private void ReaplicarDiferido()
        {
            if (_suspendido > 0) return;
            if (_grid.IsHandleCreated && !_grid.IsDisposed)
                _grid.BeginInvoke((Action)(() => { if (!_grid.IsDisposed) Aplicar(forzarPanel: false); }));
            else
                Aplicar(forzarPanel: false);
        }

        // Selección hecha por el usuario (clic, teclado): el panel sigue a la fila seleccionada.
        private void AlCambiarSeleccion()
        {
            if (_suspendido > 0 || _entrandoSinClic) return;
            // Solo el USUARIO cambia la selección: con clic (la grilla toma el foco al presionar) o con
            // teclado (tiene el foco). Si la grilla no tiene el foco, el cambio lo hizo ella sola al
            // crear el handle / rebindear (vuelve a la fila 0): se restaura la selección deseada.
            if (!_grid.ContainsFocus && Control.MouseButtons == MouseButtons.None)
            {
                if (_grid.IsHandleCreated && !_grid.IsDisposed)
                    _grid.BeginInvoke((Action)(() => { if (!_grid.IsDisposed) Aplicar(forzarPanel: false); }));
                return;
            }
            DataGridViewRow fila = _grid.SelectedRows.Count == 1 ? _grid.SelectedRows[0]
                                 : (_grid.CurrentRow != null && _grid.CurrentRow.Selected ? _grid.CurrentRow : null);
            if (fila?.DataBoundItem is T item)
            {
                _idDeseado = _id(item);
                MostrarSiCambio(item, forzar: false);
            }
            else if (_grid.CurrentRow == null && _grid.SelectedRows.Count == 0)
            {
                // Deselección real (no un estado intermedio mientras se mueve la fila actual).
                _idDeseado = 0;
                LimpiarSiCambio(forzar: false);
            }
        }

        private void MostrarSiCambio(T item, bool forzar)
        {
            int id = _id(item);
            if (!forzar && _idEnPanel == id) return;
            _idEnPanel = id;
            _mostrarEnPanel(item);
        }

        private void LimpiarSiCambio(bool forzar)
        {
            if (!forzar && _idEnPanel == 0) return;
            _idEnPanel = 0;
            _limpiarPanel();
        }

        private DataGridViewRow Buscar(int id)
        {
            if (id <= 0) return null;
            foreach (DataGridViewRow r in _grid.Rows)
                if (r.DataBoundItem is T item && _id(item) == id) return r;
            return null;
        }

        private static DataGridViewCell PrimeraCeldaVisible(DataGridViewRow fila)
        {
            foreach (DataGridViewCell c in fila.Cells)
                if (c.Visible) return c;
            return null;
        }
    }
}
