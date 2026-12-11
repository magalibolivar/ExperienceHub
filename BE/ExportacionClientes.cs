using System;
using System.Collections.Generic;

namespace BE
{
    /// <summary>
    /// A03 — Contrato de la exportación de clientes a XML (DataContractSerializer, POCO como
    /// <see cref="ConfiguracionInforme"/>). Lleva la lista VISIBLE de la pantalla Clientes, sin DNI
    /// en claro: el DNI va enmascarado igual que en la grilla (<see cref="Cliente.EnmascararDni"/>).
    /// </summary>
    public class ExportacionClientes
    {
        public DateTime Generado { get; set; }
        public string   Usuario  { get; set; }
        public int      Cantidad { get; set; }
        public List<ClienteExportado> Clientes { get; set; } = new List<ClienteExportado>();
    }

    /// <summary>A03 — Un cliente tal como se ve en la grilla (DNI enmascarado).</summary>
    public class ClienteExportado
    {
        public int       IdCliente      { get; set; }
        public string    Nombre         { get; set; }
        public string    Apellido       { get; set; }
        public string    Dni            { get; set; }   // enmascarado («••• 222»)
        public string    Email          { get; set; }
        public string    Ciudad         { get; set; }
        public string    Plan           { get; set; }
        public string    Reservas       { get; set; }   // "consumidas / del plan" (como la grilla)
        public DateTime  FechaAlta      { get; set; }
        public DateTime? Vencimiento    { get; set; }

        /// <summary>Arma la fila exportable de un cliente (DNI enmascarado, nunca en claro).</summary>
        public static ClienteExportado Desde(Cliente c)
        {
            if (c == null) throw new ArgumentNullException(nameof(c));
            var sus = c.Suscripcion;
            return new ClienteExportado
            {
                IdCliente   = c.IdCliente,
                Nombre      = c.Nombre,
                Apellido    = c.Apellido,
                Dni         = Cliente.EnmascararDni(c.DNI),
                Email       = c.Email,
                Ciudad      = c.NombreCiudad,
                Plan        = sus?.NombrePlan,
                Reservas    = sus != null ? $"{sus.ReservasConsumidasMes} / {sus.ReservasDelPlan}" : null,
                FechaAlta   = c.FechaAlta,
                Vencimiento = sus?.FechaVencimiento
            };
        }
    }
}
