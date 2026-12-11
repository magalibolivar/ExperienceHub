using System.Collections.Generic;

namespace BLL.Interfaces
{
    /// <summary>
    /// Gestión de Clientes.
    /// Define las operaciones que la capa de presentación puede invocar
    /// sin conocer los detalles de implementación.
    /// </summary>
    public interface IClienteService
    {
        // Devuelve todos los clientes con plan y stock utilizado.
        List<BE.Cliente> ObtenerTodos();

        // Obtiene un cliente por su ID.
        BE.Cliente ObtenerPorId(int idCliente);

        // Registra un nuevo cliente validando datos y unicidad de DNI.
        void Alta(string modulo, BE.Cliente cliente);

        // Modifica los datos de un cliente existente.
        void Modificar(string modulo, BE.Cliente cliente);

        // Elimina un cliente si no tiene reservas activas.
        void Baja(string modulo, BE.Cliente cliente);

        // Evalúa si un cliente puede reservar la cantidad de experiencias indicada.
        BE.EstadoComercialCliente ObtenerEstadoComercial(BE.Cliente cliente, int prendasSolicitadas);

        // A03 — Exporta a XML la lista visible de clientes (DNI enmascarado). Devuelve la ruta del archivo.
        string ExportarXml(string modulo, IEnumerable<BE.Cliente> clientes);
    }
}
