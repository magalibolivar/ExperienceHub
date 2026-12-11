using System;
using System.Collections.Generic;

namespace BE
{
    /// <summary>
    /// Control de cambios de Experiencia: una fila de ExperienciaHistorial, que registra el trigger
    /// TR_Experiencia_Historial (AFTER UPDATE, DELETE) con los valores anteriores y nuevos de las
    /// columnas relevantes. Solo lectura desde la app.
    /// </summary>
    public class ExperienciaCambio
    {
        public int      IdHistorial   { get; set; }
        public int      IdExperiencia { get; set; }
        public string   Operacion     { get; set; }   // "UPDATE" / "DELETE"
        public DateTime Fecha         { get; set; }
        public string   Usuario       { get; set; }

        public string    NombreAnterior        { get; set; }
        public string    NombreNuevo           { get; set; }
        public DateTime? FechaAnterior         { get; set; }
        public DateTime? FechaNueva            { get; set; }
        public TimeSpan? HoraAnterior          { get; set; }
        public TimeSpan? HoraNueva             { get; set; }
        public int?      DuracionAnterior      { get; set; }
        public int?      DuracionNueva         { get; set; }
        public int?      CupoMaximoAnterior    { get; set; }
        public int?      CupoMaximoNuevo       { get; set; }
        public int?      EdadMinimaAnterior    { get; set; }
        public int?      EdadMinimaNueva       { get; set; }
        public bool?     PremiumAnterior       { get; set; }
        public bool?     PremiumNuevo          { get; set; }
        public int?      EstadoAnterior        { get; set; }
        public int?      EstadoNuevo           { get; set; }
        public string    OrganizadorAnterior   { get; set; }   // nombre (resuelto por la DAL)
        public string    OrganizadorNuevo      { get; set; }
        public string    UbicacionAnterior     { get; set; }
        public string    UbicacionNueva        { get; set; }

        /// <summary>True si la fila registra el borrado de la experiencia.</summary>
        public bool EsBorrado => string.Equals(Operacion, "DELETE", StringComparison.OrdinalIgnoreCase);

        /// <summary>
        /// Diferencias legibles (Campo, Anterior, Nuevo) de esta fila: en una modificación, solo las
        /// columnas que cambiaron; en un borrado, todos los valores que tenía (Nuevo = null). Los
        /// nombres de campo son claves estables (Nombre, Fecha, Hora, Duracion, CupoMaximo, EdadMinima,
        /// Premium, Estado, Organizador, Ubicacion) que la GUI traduce.
        /// </summary>
        public List<(string Campo, string Anterior, string Nuevo)> Diferencias()
        {
            var lista = new List<(string, string, string)>();
            void Agregar(string campo, string anterior, string nuevo)
            {
                if (EsBorrado ? anterior != null : !string.Equals(anterior, nuevo, StringComparison.Ordinal))
                    lista.Add((campo, anterior, nuevo));
            }
            Agregar("Nombre",      NombreAnterior, NombreNuevo);
            Agregar("Fecha",       FechaAnterior?.ToString("dd/MM/yyyy"), FechaNueva?.ToString("dd/MM/yyyy"));
            Agregar("Hora",        HoraAnterior?.ToString(@"hh\:mm"), HoraNueva?.ToString(@"hh\:mm"));
            Agregar("Duracion",    DuracionAnterior?.ToString(), DuracionNueva?.ToString());
            Agregar("CupoMaximo",  CupoMaximoAnterior?.ToString(), CupoMaximoNuevo?.ToString());
            Agregar("EdadMinima",  EdadMinimaAnterior?.ToString(), EdadMinimaNueva?.ToString());
            Agregar("Premium",     SiNo(PremiumAnterior), SiNo(PremiumNuevo));
            Agregar("Estado",      NombreEstado(EstadoAnterior), NombreEstado(EstadoNuevo));
            Agregar("Organizador", OrganizadorAnterior, OrganizadorNuevo);
            Agregar("Ubicacion",   UbicacionAnterior, UbicacionNueva);
            return lista;
        }

        private static string SiNo(bool? b) => b.HasValue ? (b.Value ? "Sí" : "No") : null;

        private static string NombreEstado(int? estado)
        {
            if (!estado.HasValue) return null;
            switch ((EstadoExperiencia)estado.Value)
            {
                case EstadoExperiencia.Programada: return "Programada";
                case EstadoExperiencia.Completa:   return "Completa";
                case EstadoExperiencia.EnCurso:    return "En curso";
                case EstadoExperiencia.Finalizada: return "Finalizada";
                case EstadoExperiencia.Cancelada:  return "Cancelada";
                default:                           return estado.Value.ToString();
            }
        }
    }
}
