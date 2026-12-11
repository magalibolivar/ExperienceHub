using System;
using System.Collections.Generic;
using System.Data;
using System.Data.SqlClient;

namespace DAL
{
    /// <summary>
    /// Capa de Acceso a Datos — Experiencia. Opera sobre la tabla [Experiencia].
    /// Hereda de <see cref="BaseDAL{T}"/>.
    /// </summary>
    public class Experiencia : BaseDAL<BE.Experiencia>
    {
        // T07 — Dígito Verificador de esta tabla (fuente única).
        public const  string   DV_Tabla    = "Experiencia";
        public const  string   DV_Pk       = "IdExperiencia";
        public static readonly string[] DV_Columnas =
            { "Nombre", "IdCategoria", "IdCiudad", "Fecha", "HoraInicio", "CupoMaximo", "IdOrganizador", "EdadMinima", "Premium" };

        private void RecalcularDV()
        {
            try { new DigitoVerificador().RecalcularTabla(DV_Tabla, DV_Pk, DV_Columnas); }
            catch (Exception ex) { System.Diagnostics.Trace.TraceError("[DAL.Experiencia.RecalcularDV] " + ex.Message); }
        }

        private const string SELECT_BASE =
            "SELECT e.IdExperiencia, e.Nombre, e.Descripcion, e.IdCategoria, e.IdCiudad, " +
            "       e.Ubicacion, e.Fecha, e.HoraInicio, e.DuracionMinutos, e.IdOrganizador, " +
            "       e.CupoMaximo, e.CupoDisponible, e.EdadMinima, e.Premium, e.Estado, " +
            "       cat.Nombre AS NombreCategoria, ciu.Nombre AS NombreCiudad, org.Nombre AS NombreOrganizador " +
            "FROM Experiencia e " +
            "LEFT JOIN Categoria   cat ON cat.IdCategoria   = e.IdCategoria " +
            "LEFT JOIN Ciudad      ciu ON ciu.IdCiudad      = e.IdCiudad " +
            "LEFT JOIN Organizador org ON org.IdOrganizador = e.IdOrganizador ";

        public override List<BE.Experiencia> ObtenerTodos()
        {
            var lista = new List<BE.Experiencia>();
            try
            {
                DataTable tabla = acceso.Leer(SELECT_BASE + "ORDER BY e.Fecha, e.HoraInicio", null);
                foreach (DataRow row in tabla.Rows) lista.Add(Mapear(row));
            }
            catch (Exception ex) { throw new Exception("Error al obtener experiencias.", ex); }
            return lista;
        }

        /// <summary>Experiencias futuras, publicadas y con cupo (para reservar).</summary>
        public List<BE.Experiencia> ObtenerDisponibles()
        {
            var lista = new List<BE.Experiencia>();
            try
            {
                DataTable tabla = acceso.Leer(
                    SELECT_BASE +
                    "WHERE e.Estado = @Estado AND e.CupoDisponible > 0 " +
                    "AND (CAST(e.Fecha AS DATETIME) + CAST(e.HoraInicio AS DATETIME)) > GETDATE() " +
                    "ORDER BY e.Fecha, e.HoraInicio",
                    new[] { new SqlParameter("@Estado", (object)(int)BE.EstadoExperiencia.Programada) });
                foreach (DataRow row in tabla.Rows) lista.Add(Mapear(row));
            }
            catch (Exception ex) { throw new Exception("Error al obtener experiencias disponibles.", ex); }
            return lista;
        }

        /// <summary>
        /// Experiencias futuras para el módulo de Reservas: Programadas (con cupo) y Completas
        /// (sin cupo, candidatas a lista de espera). A diferencia de ObtenerDisponibles(), NO filtra
        /// por cupo, para que una experiencia completa sea seleccionable y se pueda ingresar a su
        /// lista de espera.
        /// </summary>
        public List<BE.Experiencia> ObtenerParaReserva()
        {
            var lista = new List<BE.Experiencia>();
            try
            {
                DataTable tabla = acceso.Leer(
                    SELECT_BASE +
                    "WHERE e.Estado IN (@Programada, @Completa) " +
                    "AND (CAST(e.Fecha AS DATETIME) + CAST(e.HoraInicio AS DATETIME)) > GETDATE() " +
                    "ORDER BY e.Fecha, e.HoraInicio",
                    new[]
                    {
                        new SqlParameter("@Programada", (object)(int)BE.EstadoExperiencia.Programada),
                        new SqlParameter("@Completa",   (object)(int)BE.EstadoExperiencia.Completa)
                    });
                foreach (DataRow row in tabla.Rows) lista.Add(Mapear(row));
            }
            catch (Exception ex) { throw new Exception("Error al obtener experiencias para reservar.", ex); }
            return lista;
        }

        /// <summary>Experiencias de una ciudad (para respetar la ciudad del cliente).</summary>
        public List<BE.Experiencia> ObtenerPorCiudad(int idCiudad)
        {
            var lista = new List<BE.Experiencia>();
            DataTable tabla = acceso.Leer(
                SELECT_BASE + "WHERE e.IdCiudad = @IdCiudad ORDER BY e.Fecha, e.HoraInicio",
                new[] { new SqlParameter("@IdCiudad", idCiudad) });
            foreach (DataRow row in tabla.Rows) lista.Add(Mapear(row));
            return lista;
        }

        public override BE.Experiencia ObtenerPorId(int idExperiencia)
        {
            DataTable tabla = acceso.Leer(
                SELECT_BASE + "WHERE e.IdExperiencia = @Id",
                new[] { new SqlParameter("@Id", idExperiencia) });
            return tabla.Rows.Count == 0 ? null : Mapear(tabla.Rows[0]);
        }

        public int Alta(BE.Experiencia e)
        {
            var p = new List<SqlParameter>(ParamsComunes(e))
            {
                new SqlParameter("@CupoDisponible", e.CupoDisponible),
                new SqlParameter("@Estado", (int)e.Estado)
            };
            DataTable t = acceso.Leer(
                "INSERT INTO Experiencia (Nombre, Descripcion, IdCategoria, IdCiudad, Ubicacion, Fecha, HoraInicio, " +
                "DuracionMinutos, IdOrganizador, CupoMaximo, CupoDisponible, EdadMinima, Premium, Estado) " +
                "VALUES (@Nombre, @Descripcion, @IdCategoria, @IdCiudad, @Ubicacion, @Fecha, @HoraInicio, " +
                "@DuracionMinutos, @IdOrganizador, @CupoMaximo, @CupoDisponible, @EdadMinima, @Premium, @Estado); " +
                "SELECT SCOPE_IDENTITY() AS IdNuevo",
                p.ToArray());
            int id = t.Rows.Count > 0 ? Convert.ToInt32(t.Rows[0]["IdNuevo"]) : 0;
            RecalcularDV();
            return id;
        }

        /// <summary>Modifica datos descriptivos. No toca CupoDisponible (lo gestionan las reservas).</summary>
        public void Modificar(BE.Experiencia e)
        {
            var p = new List<SqlParameter>(ParamsComunes(e)) { new SqlParameter("@Id", e.IdExperiencia) };
            acceso.Escribir(
                "UPDATE Experiencia SET Nombre=@Nombre, Descripcion=@Descripcion, IdCategoria=@IdCategoria, " +
                "IdCiudad=@IdCiudad, Ubicacion=@Ubicacion, Fecha=@Fecha, HoraInicio=@HoraInicio, " +
                "DuracionMinutos=@DuracionMinutos, IdOrganizador=@IdOrganizador, CupoMaximo=@CupoMaximo, " +
                "EdadMinima=@EdadMinima, Premium=@Premium WHERE IdExperiencia=@Id",
                p.ToArray());
            RecalcularDV();
        }

        public void CambiarEstado(int idExperiencia, BE.EstadoExperiencia nuevoEstado)
        {
            acceso.Escribir("UPDATE Experiencia SET Estado=@Estado WHERE IdExperiencia=@Id",
                new[] { new SqlParameter("@Estado", (int)nuevoEstado), new SqlParameter("@Id", idExperiencia) });
            RecalcularDV();
        }

        public void RecalcularDVPublico() => RecalcularDV();

        /// <summary>
        /// Control de cambios: historial de la experiencia (ExperienciaHistorial, lo escribe el trigger
        /// TR_Experiencia_Historial), del más reciente al más viejo, con los nombres de organizador
        /// resueltos. Solo lectura.
        /// </summary>
        public List<BE.ExperienciaCambio> ObtenerHistorial(int idExperiencia)
        {
            var lista = new List<BE.ExperienciaCambio>();
            var dt = acceso.Leer(
                "SELECT h.IdHistorial, h.IdExperiencia, h.Operacion, h.Fecha, h.Usuario, " +
                "       h.NombreAnterior, h.NombreNuevo, h.FechaAnterior, h.FechaNueva, h.HoraAnterior, h.HoraNueva, " +
                "       h.DuracionAnterior, h.DuracionNueva, h.CupoMaximoAnterior, h.CupoMaximoNuevo, " +
                "       h.EdadMinimaAnterior, h.EdadMinimaNueva, h.PremiumAnterior, h.PremiumNuevo, " +
                "       h.EstadoAnterior, h.EstadoNuevo, h.UbicacionAnterior, h.UbicacionNueva, " +
                "       oa.Nombre AS OrgAnterior, onu.Nombre AS OrgNuevo " +
                "FROM ExperienciaHistorial h " +
                "LEFT JOIN Organizador oa  ON oa.IdOrganizador  = h.IdOrganizadorAnterior " +
                "LEFT JOIN Organizador onu ON onu.IdOrganizador = h.IdOrganizadorNuevo " +
                "WHERE h.IdExperiencia = @Id ORDER BY h.Fecha DESC, h.IdHistorial DESC",
                new[] { new SqlParameter("@Id", idExperiencia) });

            T? Val<T>(DataRow r, string col) where T : struct => r[col] == DBNull.Value ? (T?)null : (T)r[col];
            string Txt(DataRow r, string col) => r[col] == DBNull.Value ? null : r[col].ToString();

            foreach (DataRow r in dt.Rows)
                lista.Add(new BE.ExperienciaCambio
                {
                    IdHistorial = Convert.ToInt32(r["IdHistorial"]),
                    IdExperiencia = Convert.ToInt32(r["IdExperiencia"]),
                    Operacion = r["Operacion"].ToString(),
                    Fecha = Convert.ToDateTime(r["Fecha"]),
                    Usuario = Txt(r, "Usuario"),
                    NombreAnterior = Txt(r, "NombreAnterior"),        NombreNuevo = Txt(r, "NombreNuevo"),
                    FechaAnterior = Val<DateTime>(r, "FechaAnterior"), FechaNueva = Val<DateTime>(r, "FechaNueva"),
                    HoraAnterior = Val<TimeSpan>(r, "HoraAnterior"),   HoraNueva = Val<TimeSpan>(r, "HoraNueva"),
                    DuracionAnterior = Val<int>(r, "DuracionAnterior"), DuracionNueva = Val<int>(r, "DuracionNueva"),
                    CupoMaximoAnterior = Val<int>(r, "CupoMaximoAnterior"), CupoMaximoNuevo = Val<int>(r, "CupoMaximoNuevo"),
                    EdadMinimaAnterior = Val<int>(r, "EdadMinimaAnterior"), EdadMinimaNueva = Val<int>(r, "EdadMinimaNueva"),
                    PremiumAnterior = Val<bool>(r, "PremiumAnterior"), PremiumNuevo = Val<bool>(r, "PremiumNuevo"),
                    EstadoAnterior = Val<int>(r, "EstadoAnterior"),   EstadoNuevo = Val<int>(r, "EstadoNuevo"),
                    OrganizadorAnterior = Txt(r, "OrgAnterior"),      OrganizadorNuevo = Txt(r, "OrgNuevo"),
                    UbicacionAnterior = Txt(r, "UbicacionAnterior"),  UbicacionNueva = Txt(r, "UbicacionNueva")
                });
            return lista;
        }

        /// <summary>PN03 — Amplía el cupo: suma al CupoMaximo y al CupoDisponible la misma cantidad
        /// (los lugares nuevos quedan libres). Si estaba Completa y ahora hay cupo, vuelve a Programada.</summary>
        public void AmpliarCupo(int idExperiencia, int cantidad)
        {
            acceso.EjecutarTransaccion((conn, tx) =>
            {
                using (var up = new SqlCommand(
                    "UPDATE Experiencia SET CupoMaximo = CupoMaximo + @N, CupoDisponible = CupoDisponible + @N " +
                    "WHERE IdExperiencia=@Id", conn, tx))
                {
                    up.Parameters.AddWithValue("@N", cantidad);
                    up.Parameters.AddWithValue("@Id", idExperiencia);
                    up.ExecuteNonQuery();
                }
                using (var est = new SqlCommand(
                    "UPDATE Experiencia SET Estado=@Prog WHERE IdExperiencia=@Id AND Estado=@Comp AND CupoDisponible > 0", conn, tx))
                {
                    est.Parameters.AddWithValue("@Prog", (int)BE.EstadoExperiencia.Programada);
                    est.Parameters.AddWithValue("@Comp", (int)BE.EstadoExperiencia.Completa);
                    est.Parameters.AddWithValue("@Id", idExperiencia);
                    est.ExecuteNonQuery();
                }
            });
            RecalcularDV();
        }

        /// <summary>
        /// CU01-COO — Cancela una experiencia EN CASCADA, todo en UNA transacción atómica:
        ///   1. cancela cada reserva activa (Estado=Cancelada, fecha + motivo con prefijo de origen,
        ///      CancelacionATiempo=1: no es tardía, la cancela la empresa);
        ///   2. devuelve el beneficio mensual del plan de cada reserva (no es culpa del cliente);
        ///   3. graba el historial (ReservaHistorial) de cada cancelación;
        ///   4. cierra la lista de espera (Esperando/Ofrecido → Retirado);
        ///   5. marca la experiencia como Cancelada;
        ///   6. recalcula DVH/DVV de Reserva y Experiencia DENTRO de la misma transacción.
        /// Si algo falla, rollback total: la experiencia no queda a medio cancelar.
        /// </summary>
        public void CancelarEnCascada(int idExperiencia, string motivo,
            List<(int IdReserva, int IdSuscripcion, List<BE.ReservaHistorial> Historial)> reservas)
        {
            // El motivo de cada reserva lleva el prefijo de "cancelación de la experiencia" (idempotente)
            // para que la analítica distinga el origen: no es una cancelación del cliente.
            string motivoReserva = BE.Reserva.MotivoCancelacionPorExperiencia(motivo);
            acceso.EjecutarTransaccion((conn, tx) =>
            {
                foreach (var r in reservas)
                {
                    // CancelacionATiempo = 1: la cancela la empresa y se devuelve el beneficio del plan,
                    // así que NUNCA es tardía. Entra al DVH → se re-sella abajo en la misma transacción.
                    using (var upd = new SqlCommand(
                        "UPDATE Reserva SET Estado=@Cancel, FechaCancelacion=@Fecha, MotivoCancelacion=@Motivo, " +
                        "CancelacionATiempo=1 WHERE IdReserva=@Id", conn, tx))
                    {
                        upd.Parameters.AddWithValue("@Cancel", (int)BE.EstadoReserva.Cancelada);
                        upd.Parameters.AddWithValue("@Fecha", DateTime.Now);
                        upd.Parameters.AddWithValue("@Motivo", motivoReserva);
                        upd.Parameters.AddWithValue("@Id", r.IdReserva);
                        upd.ExecuteNonQuery();
                    }

                    // Devolución del beneficio del plan (no por debajo de 0).
                    if (r.IdSuscripcion > 0)
                    {
                        using (var cons = new SqlCommand(
                            "UPDATE Suscripcion SET ReservasConsumidasMes = " +
                            "CASE WHEN ReservasConsumidasMes > 0 THEN ReservasConsumidasMes - 1 ELSE 0 END " +
                            "WHERE IdSuscripcion=@IdSus", conn, tx))
                        {
                            cons.Parameters.AddWithValue("@IdSus", r.IdSuscripcion);
                            cons.ExecuteNonQuery();
                        }
                    }

                    if (r.Historial != null && r.Historial.Count > 0)
                        ReservaHistorial.InsertarEnTransaccion(conn, tx, r.Historial);
                }

                // Cerrar la lista de espera: las entradas activas (Esperando/Ofrecido) pasan a Retirado,
                // con MotivoRetiro = CierreExperiencia (KPIs de demanda insatisfecha de PN03).
                using (var le = new SqlCommand(
                    "UPDATE ListaEspera SET Estado=@Retirado, MotivoRetiro='CierreExperiencia' " +
                    "WHERE IdExperiencia=@IdExp AND Estado IN (@Esp,@Ofr)", conn, tx))
                {
                    le.Parameters.AddWithValue("@Retirado", (int)BE.EstadoListaEspera.Retirado);
                    le.Parameters.AddWithValue("@Esp", (int)BE.EstadoListaEspera.Esperando);
                    le.Parameters.AddWithValue("@Ofr", (int)BE.EstadoListaEspera.Ofrecido);
                    le.Parameters.AddWithValue("@IdExp", idExperiencia);
                    le.ExecuteNonQuery();
                }

                // Marcar la experiencia como Cancelada (estado final).
                using (var ex = new SqlCommand(
                    "UPDATE Experiencia SET Estado=@Cancel WHERE IdExperiencia=@IdExp", conn, tx))
                {
                    ex.Parameters.AddWithValue("@Cancel", (int)BE.EstadoExperiencia.Cancelada);
                    ex.Parameters.AddWithValue("@IdExp", idExperiencia);
                    ex.ExecuteNonQuery();
                }

                // Recalcular DVH/DVV de las dos tablas protegidas tocadas, en la MISMA transacción.
                DigitoVerificador.RecalcularTablaEnTransaccion(conn, tx, Reserva.DV_Tabla, Reserva.DV_Pk, Reserva.DV_Columnas);
                DigitoVerificador.RecalcularTablaEnTransaccion(conn, tx, DV_Tabla, DV_Pk, DV_Columnas);
            });
        }

        /// <summary>
        /// Mantenimiento por fecha: marca como Finalizada las experiencias cuyo horario ya terminó
        /// y como EnCurso las que están ocurriendo. No toca las Canceladas. Devuelve filas finalizadas.
        /// </summary>
        public int ActualizarEstadosPorFecha()
        {
            const string FIN = "DATEADD(MINUTE, DuracionMinutos, CAST(Fecha AS DATETIME) + CAST(HoraInicio AS DATETIME))";
            var pFin = new[]
            {
                new SqlParameter("@Fin",   (object)(int)BE.EstadoExperiencia.Finalizada),
                new SqlParameter("@Prog",  (object)(int)BE.EstadoExperiencia.Programada),
                new SqlParameter("@Comp",  (object)(int)BE.EstadoExperiencia.Completa),
                new SqlParameter("@Curso", (object)(int)BE.EstadoExperiencia.EnCurso)
            };
            int finalizadas = acceso.Escribir(
                "UPDATE Experiencia SET Estado = @Fin " +
                "WHERE Estado IN (@Prog, @Comp, @Curso) AND " + FIN + " < GETDATE()", pFin);

            acceso.Escribir(
                "UPDATE Experiencia SET Estado = @Curso " +
                "WHERE Estado IN (@Prog, @Comp) " +
                "AND (CAST(Fecha AS DATETIME) + CAST(HoraInicio AS DATETIME)) <= GETDATE() " +
                "AND " + FIN + " >= GETDATE()",
                new[]
                {
                    new SqlParameter("@Curso", (object)(int)BE.EstadoExperiencia.EnCurso),
                    new SqlParameter("@Prog",  (object)(int)BE.EstadoExperiencia.Programada),
                    new SqlParameter("@Comp",  (object)(int)BE.EstadoExperiencia.Completa)
                });

            if (finalizadas > 0) RecalcularDV();
            return finalizadas;
        }

        private static SqlParameter[] ParamsComunes(BE.Experiencia e) => new[]
        {
            new SqlParameter("@Nombre", e.Nombre),
            new SqlParameter("@Descripcion", (object)e.Descripcion ?? DBNull.Value),
            new SqlParameter("@IdCategoria", e.IdCategoria),
            new SqlParameter("@IdCiudad", e.IdCiudad),
            new SqlParameter("@Ubicacion", (object)e.Ubicacion ?? DBNull.Value),
            new SqlParameter("@Fecha", e.Fecha.Date),
            new SqlParameter("@HoraInicio", e.HoraInicio),
            new SqlParameter("@DuracionMinutos", e.DuracionMinutos),
            new SqlParameter("@IdOrganizador", e.IdOrganizador),
            new SqlParameter("@CupoMaximo", e.CupoMaximo),
            new SqlParameter("@EdadMinima", e.EdadMinima),
            new SqlParameter("@Premium", e.Premium ? 1 : 0)
        };

        private BE.Experiencia Mapear(DataRow row) => new BE.Experiencia
        {
            IdExperiencia     = Convert.ToInt32(row["IdExperiencia"]),
            Nombre            = row["Nombre"].ToString(),
            Descripcion       = row["Descripcion"] != DBNull.Value ? row["Descripcion"].ToString() : null,
            IdCategoria       = Convert.ToInt32(row["IdCategoria"]),
            NombreCategoria   = row["NombreCategoria"] != DBNull.Value ? row["NombreCategoria"].ToString() : null,
            IdCiudad          = Convert.ToInt32(row["IdCiudad"]),
            NombreCiudad      = row["NombreCiudad"] != DBNull.Value ? row["NombreCiudad"].ToString() : null,
            Ubicacion         = row["Ubicacion"] != DBNull.Value ? row["Ubicacion"].ToString() : null,
            Fecha             = Convert.ToDateTime(row["Fecha"]),
            HoraInicio        = (TimeSpan)row["HoraInicio"],
            DuracionMinutos   = Convert.ToInt32(row["DuracionMinutos"]),
            IdOrganizador     = Convert.ToInt32(row["IdOrganizador"]),
            NombreOrganizador = row["NombreOrganizador"] != DBNull.Value ? row["NombreOrganizador"].ToString() : null,
            CupoMaximo        = Convert.ToInt32(row["CupoMaximo"]),
            CupoDisponible    = Convert.ToInt32(row["CupoDisponible"]),
            EdadMinima        = Convert.ToInt32(row["EdadMinima"]),
            Premium           = Convert.ToBoolean(row["Premium"]),
            Estado            = (BE.EstadoExperiencia)Convert.ToInt32(row["Estado"])
        };
    }
}
