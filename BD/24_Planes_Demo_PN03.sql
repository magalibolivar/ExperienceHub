/* ============================================================================
   24 - PN03: PLANES DE ACCION de demostracion (uno por estado del ciclo)
   ----------------------------------------------------------------------------
   El paso 23 sembro la HISTORIA (reservas/calificaciones) para que el motor
   dispare recomendaciones, pero la pantalla "Planes de accion" nace vacia hasta
   que alguien crea un plan. Este script siembra 4 planes de demo que recorren el
   ciclo completo, para poder VER y demostrar el recorrido de 3 etapas
   (Analizar -> Ejecutar -> Evaluar) y el comparativo Antes/Despues sin tener que
   armarlos a mano:

     A) 'Invierno en Palermo'   Borrador     (estado 0) -> recomendaciones Pendientes
     B) 'Trimestre en Córdoba'  Aprobado     (estado 1) -> decisiones tomadas (aprob/descart)
     C) 'Otoño en Rosario'      En ejecucion (estado 2) -> tareas ejecutadas + pendientes + snapshot Antes
     D) 'Verano en CABA'        Cerrado      (estado 3) -> todo ejecutado + snapshots Antes/Despues

   Las recomendaciones se arman con ENTIDADES REALES de la base (historia del 23,
   organizador 'Eventos Express', planes Basico/Estandar/Premium) y evidencia
   calculada desde los datos. Las "aprobadas sin ejecutar" usan acciones NO destructivas
   (RevisarPlan / NoReprogramar) para que el boton "Ejecutar tarea" sea seguro en
   la demo (no tocan el catalogo). IdEntidad va NULL (no es FK): es solo demo.

   Los planes se identifican por la LISTA FIJA de titulos (sin prefijos visibles; incluye
   los titulos viejos '[DEMO] ...' para limpiar bases anteriores).
   IDEMPOTENTE: borra y recrea solo los planes de esa lista
   en el Titulo (no toca los planes reales del usuario). Se puede correr N veces.
   Ejecutar DESPUES de 21_PN03_Planificacion.sql.
   ============================================================================ */
SET NOCOUNT ON;
GO

/* 0) Limpieza idempotente: borra SOLO los planes de demo previos (hijos primero). */
DELETE ks FROM KpiSnapshot ks
    JOIN PlanAccion p ON p.IdPlanAccion = ks.IdPlanAccion
    WHERE p.Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado');
DELETE rp FROM RecomendacionPlan rp
    JOIN PlanAccion p ON p.IdPlanAccion = rp.IdPlanAccion
    WHERE p.Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado');
DELETE FROM PlanAccion WHERE Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado');
GO

DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
DECLARE @desde DATE = DATEADD(MONTH, -3, @hoy);
DECLARE @idPlan INT;

/* ============================================================================
   A) BORRADOR — recomendaciones a la espera de decision (etapa 1 -> 2)
   ============================================================================ */
INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado, FechaCreacion)
VALUES (N'Invierno en Palermo', @desde, @hoy, 0, DATEADD(DAY, -2, GETDATE()));
SET @idPlan = SCOPE_IDENTITY();

/* ============================================================================
   B) APROBADO — decisiones ya tomadas (aprobadas/descartadas), falta ejecutar
   ============================================================================ */
INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado, FechaCreacion)
VALUES (N'Trimestre en Córdoba', @desde, @hoy, 1, DATEADD(DAY, -6, GETDATE()));
SET @idPlan = SCOPE_IDENTITY();

/* ============================================================================
   C) EN EJECUCION — algunas tareas ejecutadas, otras pendientes + snapshot Antes
   ============================================================================ */
INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado, FechaCreacion)
VALUES (N'Otoño en Rosario', @desde, @hoy, 2, DATEADD(DAY, -12, GETDATE()));
SET @idPlan = SCOPE_IDENTITY();
-- Snapshot "Antes" = KPIs del período analizado (se congela al crear el plan).
INSERT INTO KpiSnapshot (IdPlanAccion, Momento, Clave, Valor) VALUES
    (@idPlan, 0, 'EnEspera', 28), (@idPlan, 0, 'OfertasVencidas', 6),
    (@idPlan, 0, 'CancelacionesATiempo', 12), (@idPlan, 0, 'CancelacionesTardias', 9),
    (@idPlan, 0, 'Inasistencias', 15), (@idPlan, 0, 'Altas', 20),
    (@idPlan, 0, 'Renovaciones', 8), (@idPlan, 0, 'IngresosPlanes', 95000);

/* ============================================================================
   D) CERRADO — todo ejecutado + comparativo Antes/Despues completo (etapa 3)
   ============================================================================ */
INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado, FechaCreacion, FechaCierre)
VALUES (N'Verano en CABA', DATEADD(MONTH, -6, @hoy), DATEADD(MONTH, -3, @hoy), 3,
        DATEADD(DAY, -40, GETDATE()), DATEADD(DAY, -3, GETDATE()));
SET @idPlan = SCOPE_IDENTITY();
-- Comparativo Antes/Despues (muestra mejora tras las acciones).
INSERT INTO KpiSnapshot (IdPlanAccion, Momento, Clave, Valor) VALUES
    (@idPlan, 0, 'EnEspera', 32),  (@idPlan, 1, 'EnEspera', 11),
    (@idPlan, 0, 'OfertasVencidas', 7),  (@idPlan, 1, 'OfertasVencidas', 3),
    (@idPlan, 0, 'CancelacionesATiempo', 14), (@idPlan, 1, 'CancelacionesATiempo', 10),
    (@idPlan, 0, 'CancelacionesTardias', 11), (@idPlan, 1, 'CancelacionesTardias', 5),
    (@idPlan, 0, 'Inasistencias', 19), (@idPlan, 1, 'Inasistencias', 8),
    (@idPlan, 0, 'Altas', 18), (@idPlan, 1, 'Altas', 27),
    (@idPlan, 0, 'Renovaciones', 7), (@idPlan, 1, 'Renovaciones', 12),
    (@idPlan, 0, 'IngresosPlanes', 88000), (@idPlan, 1, 'IngresosPlanes', 121000);
GO

IF OBJECT_ID('tempdb..#cambiosDemo') IS NULL CREATE TABLE #cambiosDemo (Tabla SYSNAME, N INT);
GO
/* Recomendaciones de 'Invierno en Palermo': entidades reales del período del plan, con la evidencia
   calculada como el motor (solo se incluye la que cumple su regla). Si el plan ya tiene
   recomendaciones válidas, no se toca. */
DECLARE @idPlan INT = (SELECT TOP 1 IdPlanAccion FROM PlanAccion WHERE Titulo = N'Invierno en Palermo');
IF @idPlan IS NOT NULL AND (
       NOT EXISTS (SELECT 1 FROM RecomendacionPlan WHERE IdPlanAccion = @idPlan)
    OR EXISTS (SELECT 1 FROM RecomendacionPlan r WHERE r.IdPlanAccion = @idPlan AND (r.IdEntidad IS NULL
           OR (r.Tipo IN (0, 1) AND NOT EXISTS (SELECT 1 FROM Experiencia x WHERE x.IdExperiencia = r.IdEntidad))
           OR (r.Tipo = 2 AND NOT EXISTS (SELECT 1 FROM Organizador x WHERE x.IdOrganizador = r.IdEntidad))
           OR (r.Tipo = 3 AND NOT EXISTS (SELECT 1 FROM PlanSuscripcion x WHERE x.IdPlan = r.IdEntidad)))))
BEGIN
    DECLARE @d DATE, @h DATE;
    SELECT @d = PeriodoDesde, @h = PeriodoHasta FROM PlanAccion WHERE IdPlanAccion = @idPlan;
    DECLARE @uEsp INT = ISNULL(TRY_CAST((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralListaEsperaAlta') AS INT), 5);
    DECLARE @uOcu DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralOcupacionBaja'), ',', '.') AS DECIMAL(9,2)), 40);
    DECLARE @uCal DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralCalifBaja'), ',', '.') AS DECIMAL(9,2)), 3);
    DECLARE @uIna DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralInasistencia'), ',', '.') AS DECIMAL(9,2)), 30);
    DECLARE @uPla DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralPlanSubutil'), ',', '.') AS DECIMAL(9,2)), 25);

    -- KPIs de las experiencias del período (como AnaliticaDAL.KpisExperiencia); las de historia primero.
    DECLARE @kx TABLE (Id INT, Nombre NVARCHAR(200), Cupo INT, Res INT, Esp INT, Pct DECIMAL(9,1), Hist BIT);
    INSERT INTO @kx
    SELECT e.IdExperiencia, e.Nombre, e.CupoMaximo, x.Res, x.Esp, CAST(ROUND(x.Res * 100.0 / e.CupoMaximo, 1) AS DECIMAL(9,1)),
           CASE WHEN e.Nombre IN (N'Stand-up en el Club', N'Cata de Malbec', N'Escape histórico', N'Trekking de otoño', N'Foto nocturna', N'Cena a ciegas – edición otoño', N'Taller exprés', N'Pintura libre', N'Teatro de verano', N'Cocina thai', N'Ruta del vino') THEN 1 ELSE 0 END
    FROM Experiencia e
    CROSS APPLY (SELECT ISNULL((SELECT SUM(1 + r.CantidadInvitados) FROM Reserva r WHERE r.IdExperiencia = e.IdExperiencia AND r.Estado IN (1, 3, 4)), 0) AS Res,
                        ISNULL((SELECT COUNT(*) FROM ListaEspera le WHERE le.IdExperiencia = e.IdExperiencia AND le.Estado = 0), 0) AS Esp) x
    WHERE e.CupoMaximo > 0 AND e.Fecha >= @d AND e.Fecha < DATEADD(DAY, 1, @h);
    DECLARE @c0 TABLE (Rango INT, Id INT);   -- lista de espera alta
    INSERT INTO @c0 SELECT ROW_NUMBER() OVER (ORDER BY Hist DESC, Esp DESC, Id), Id FROM @kx WHERE Esp >= @uEsp;
    DECLARE @c1 TABLE (Rango INT, Id INT);   -- ocupación baja
    INSERT INTO @c1 SELECT ROW_NUMBER() OVER (ORDER BY Hist DESC, Pct ASC, Id), Id FROM @kx WHERE Pct < @uOcu;

    -- Organizador a revisar: 'Eventos Express' en el período del plan; si en el período no cumple la
    -- regla (o no tiene datos), se usa su historial completo y la evidencia lo aclara.
    DECLARE @idOrg INT = (SELECT IdOrganizador FROM Organizador WHERE Nombre = N'Eventos Express');
    DECLARE @oCal DECIMAL(9,2), @oNCal INT, @oAs INT, @oIn INT, @oHist BIT = 0;
    SELECT @oCal = ISNULL(AVG(CAST(cal.Puntaje AS DECIMAL(9,2))), 0), @oNCal = COUNT(cal.IdCalificacion),
           @oAs = ISNULL(SUM(CASE WHEN r.Estado = 3 THEN 1 ELSE 0 END), 0), @oIn = ISNULL(SUM(CASE WHEN r.Estado = 4 THEN 1 ELSE 0 END), 0)
    FROM Experiencia e
    LEFT JOIN Reserva r ON r.IdExperiencia = e.IdExperiencia AND r.Estado IN (3, 4)
    LEFT JOIN Calificacion cal ON cal.IdReserva = r.IdReserva
    WHERE e.IdOrganizador = @idOrg AND e.Fecha >= @d AND e.Fecha < DATEADD(DAY, 1, @h);
    IF NOT ((ISNULL(@oNCal, 0) > 0 AND @oCal < @uCal) OR (ISNULL(@oAs, 0) + ISNULL(@oIn, 0) > 0 AND @oIn * 100.0 / (@oAs + @oIn) > @uIna))
    BEGIN
        SET @oHist = 1;
        SELECT @oCal = ISNULL(AVG(CAST(cal.Puntaje AS DECIMAL(9,2))), 0), @oNCal = COUNT(cal.IdCalificacion),
               @oAs = ISNULL(SUM(CASE WHEN r.Estado = 3 THEN 1 ELSE 0 END), 0), @oIn = ISNULL(SUM(CASE WHEN r.Estado = 4 THEN 1 ELSE 0 END), 0)
        FROM Experiencia e
        LEFT JOIN Reserva r ON r.IdExperiencia = e.IdExperiencia AND r.Estado IN (3, 4)
        LEFT JOIN Calificacion cal ON cal.IdReserva = r.IdReserva
        WHERE e.IdOrganizador = @idOrg;
    END
    DECLARE @oPctIn DECIMAL(9,1) = CASE WHEN ISNULL(@oAs, 0) + ISNULL(@oIn, 0) > 0 THEN ROUND(@oIn * 100.0 / (@oAs + @oIn), 1) ELSE 0 END;
    DECLARE @oCumple BIT = CASE WHEN @idOrg IS NOT NULL AND ((ISNULL(@oNCal, 0) > 0 AND @oCal < @uCal) OR @oPctIn > @uIna) THEN 1 ELSE 0 END;

    -- Plan del recorrido (Orden, Tipo, Rango del candidato, Plan, Acción, Decisión, Motivo, Ejecutada, Días de ejecución).
    DECLARE @spec TABLE (Ord INT, Tipo INT, Rango INT, PlanN NVARCHAR(100), Acc INT, Decis INT, Motivo NVARCHAR(300), Ej BIT, DiasEj INT);
    INSERT INTO @spec VALUES
        (1, 1, 1, NULL, 2, 0, NULL, 0, NULL),
        (2, 0, 1, NULL, 1, 0, NULL, 0, NULL),
        (3, 2, 1, NULL, 4, 0, NULL, 0, NULL);

    DELETE FROM RecomendacionPlan WHERE IdPlanAccion = @idPlan;
    INSERT INTO RecomendacionPlan (IdPlanAccion, Tipo, IdEntidad, NombreEntidad, Evidencia, AccionSugerida, Decision, MotivoDecision, Ejecutada, FechaEjecucion)
    SELECT @idPlan, s.Tipo, ent.Id, ent.Nombre, ent.Evid, s.Acc, s.Decis, s.Motivo, s.Ej,
           CASE WHEN s.Ej = 1 THEN DATEADD(DAY, s.DiasEj, GETDATE()) END
    FROM @spec s
    CROSS APPLY (
        SELECT k.Id, k.Nombre, CONCAT(k.Esp, N' cliente(s) en lista de espera (umbral ', @uEsp, N'); cupo ', k.Cupo, N'.') AS Evid
        FROM @c0 c JOIN @kx k ON k.Id = c.Id WHERE s.Tipo = 0 AND c.Rango = s.Rango
        UNION ALL
        SELECT k.Id, k.Nombre, CONCAT(N'Ocupación ', FORMAT(k.Pct, '0.#', 'es-AR'), N'% (umbral ', FORMAT(@uOcu, '0.##', 'es-AR'),
                                      N'%): ', k.Res, N'/', k.Cupo, N' lugares.')
        FROM @c1 c JOIN @kx k ON k.Id = c.Id WHERE s.Tipo = 1 AND c.Rango = s.Rango
        UNION ALL
        SELECT @idOrg, N'Eventos Express', CONCAT(N'Calificación ', FORMAT(@oCal, '0.0', 'es-AR'), N' (umbral ', FORMAT(@uCal, '0.0', 'es-AR'),
                                      N') e inasistencia ', FORMAT(@oPctIn, '0.#', 'es-AR'), N'% (umbral ', FORMAT(@uIna, '0.##', 'es-AR'), N'%)',
                                      CASE WHEN @oHist = 1 THEN N', según su historial.' ELSE N'.' END)
        WHERE s.Tipo = 2 AND s.Rango = 1 AND @oCumple = 1
        UNION ALL
        SELECT p.IdPlan, p.Nombre, CONCAT(N'Uso ', FORMAT(u.Pct, '0.0', 'es-AR'), N'% (umbral ', FORMAT(@uPla, '0.##', 'es-AR'), N'%): ',
                                         u.Usadas, N'/', u.Permitidas, N' reservas · ', u.Subs, N' suscripción(es).')
        FROM PlanSuscripcion p
        CROSS APPLY (SELECT z.Subs, z.Usadas, z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, @d, @h) + 1) AS Permitidas,
                    CAST(CASE WHEN z.Subs * p.ReservasMensuales > 0
                              THEN ROUND(z.Usadas * 100.0 / (z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, @d, @h) + 1)), 1)
                              ELSE 0 END AS DECIMAL(9,1)) AS Pct
             FROM (SELECT (SELECT COUNT(*) FROM Suscripcion s2 WHERE s2.IdPlan = p.IdPlan) AS Subs,
                          (SELECT COUNT(*) FROM Reserva r2
                             JOIN Suscripcion s3 ON s3.IdSuscripcion = r2.IdSuscripcion
                             JOIN Experiencia e2 ON e2.IdExperiencia = r2.IdExperiencia
                           WHERE s3.IdPlan = p.IdPlan AND r2.Estado IN (1, 3, 4)
                             AND e2.Fecha >= @d AND e2.Fecha < DATEADD(DAY, 1, @h)) AS Usadas) z) u
        WHERE s.Tipo = 3 AND p.Nombre = s.PlanN AND u.Permitidas > 0 AND u.Pct < @uPla
    ) ent
    ORDER BY s.Ord;
    DECLARE @nRec INT = @@ROWCOUNT;
    INSERT INTO #cambiosDemo VALUES ('RecomendacionPlan', @nRec);
    PRINT CONCAT('Plan de acción ', N'Invierno en Palermo', ': recomendaciones armadas con entidades reales.');
END
GO
/* Recomendaciones de 'Trimestre en Córdoba': entidades reales del período del plan, con la evidencia
   calculada como el motor (solo se incluye la que cumple su regla). Si el plan ya tiene
   recomendaciones válidas, no se toca. */
DECLARE @idPlan INT = (SELECT TOP 1 IdPlanAccion FROM PlanAccion WHERE Titulo = N'Trimestre en Córdoba');
IF @idPlan IS NOT NULL AND (
       NOT EXISTS (SELECT 1 FROM RecomendacionPlan WHERE IdPlanAccion = @idPlan)
    OR EXISTS (SELECT 1 FROM RecomendacionPlan r WHERE r.IdPlanAccion = @idPlan AND (r.IdEntidad IS NULL
           OR (r.Tipo IN (0, 1) AND NOT EXISTS (SELECT 1 FROM Experiencia x WHERE x.IdExperiencia = r.IdEntidad))
           OR (r.Tipo = 2 AND NOT EXISTS (SELECT 1 FROM Organizador x WHERE x.IdOrganizador = r.IdEntidad))
           OR (r.Tipo = 3 AND NOT EXISTS (SELECT 1 FROM PlanSuscripcion x WHERE x.IdPlan = r.IdEntidad)))))
BEGIN
    DECLARE @d DATE, @h DATE;
    SELECT @d = PeriodoDesde, @h = PeriodoHasta FROM PlanAccion WHERE IdPlanAccion = @idPlan;
    DECLARE @uEsp INT = ISNULL(TRY_CAST((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralListaEsperaAlta') AS INT), 5);
    DECLARE @uOcu DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralOcupacionBaja'), ',', '.') AS DECIMAL(9,2)), 40);
    DECLARE @uCal DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralCalifBaja'), ',', '.') AS DECIMAL(9,2)), 3);
    DECLARE @uIna DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralInasistencia'), ',', '.') AS DECIMAL(9,2)), 30);
    DECLARE @uPla DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralPlanSubutil'), ',', '.') AS DECIMAL(9,2)), 25);

    -- KPIs de las experiencias del período (como AnaliticaDAL.KpisExperiencia); las de historia primero.
    DECLARE @kx TABLE (Id INT, Nombre NVARCHAR(200), Cupo INT, Res INT, Esp INT, Pct DECIMAL(9,1), Hist BIT);
    INSERT INTO @kx
    SELECT e.IdExperiencia, e.Nombre, e.CupoMaximo, x.Res, x.Esp, CAST(ROUND(x.Res * 100.0 / e.CupoMaximo, 1) AS DECIMAL(9,1)),
           CASE WHEN e.Nombre IN (N'Stand-up en el Club', N'Cata de Malbec', N'Escape histórico', N'Trekking de otoño', N'Foto nocturna', N'Cena a ciegas – edición otoño', N'Taller exprés', N'Pintura libre', N'Teatro de verano', N'Cocina thai', N'Ruta del vino') THEN 1 ELSE 0 END
    FROM Experiencia e
    CROSS APPLY (SELECT ISNULL((SELECT SUM(1 + r.CantidadInvitados) FROM Reserva r WHERE r.IdExperiencia = e.IdExperiencia AND r.Estado IN (1, 3, 4)), 0) AS Res,
                        ISNULL((SELECT COUNT(*) FROM ListaEspera le WHERE le.IdExperiencia = e.IdExperiencia AND le.Estado = 0), 0) AS Esp) x
    WHERE e.CupoMaximo > 0 AND e.Fecha >= @d AND e.Fecha < DATEADD(DAY, 1, @h);
    DECLARE @c0 TABLE (Rango INT, Id INT);   -- lista de espera alta
    INSERT INTO @c0 SELECT ROW_NUMBER() OVER (ORDER BY Hist DESC, Esp DESC, Id), Id FROM @kx WHERE Esp >= @uEsp;
    DECLARE @c1 TABLE (Rango INT, Id INT);   -- ocupación baja
    INSERT INTO @c1 SELECT ROW_NUMBER() OVER (ORDER BY Hist DESC, Pct ASC, Id), Id FROM @kx WHERE Pct < @uOcu;

    -- Organizador a revisar: 'Eventos Express' en el período del plan; si en el período no cumple la
    -- regla (o no tiene datos), se usa su historial completo y la evidencia lo aclara.
    DECLARE @idOrg INT = (SELECT IdOrganizador FROM Organizador WHERE Nombre = N'Eventos Express');
    DECLARE @oCal DECIMAL(9,2), @oNCal INT, @oAs INT, @oIn INT, @oHist BIT = 0;
    SELECT @oCal = ISNULL(AVG(CAST(cal.Puntaje AS DECIMAL(9,2))), 0), @oNCal = COUNT(cal.IdCalificacion),
           @oAs = ISNULL(SUM(CASE WHEN r.Estado = 3 THEN 1 ELSE 0 END), 0), @oIn = ISNULL(SUM(CASE WHEN r.Estado = 4 THEN 1 ELSE 0 END), 0)
    FROM Experiencia e
    LEFT JOIN Reserva r ON r.IdExperiencia = e.IdExperiencia AND r.Estado IN (3, 4)
    LEFT JOIN Calificacion cal ON cal.IdReserva = r.IdReserva
    WHERE e.IdOrganizador = @idOrg AND e.Fecha >= @d AND e.Fecha < DATEADD(DAY, 1, @h);
    IF NOT ((ISNULL(@oNCal, 0) > 0 AND @oCal < @uCal) OR (ISNULL(@oAs, 0) + ISNULL(@oIn, 0) > 0 AND @oIn * 100.0 / (@oAs + @oIn) > @uIna))
    BEGIN
        SET @oHist = 1;
        SELECT @oCal = ISNULL(AVG(CAST(cal.Puntaje AS DECIMAL(9,2))), 0), @oNCal = COUNT(cal.IdCalificacion),
               @oAs = ISNULL(SUM(CASE WHEN r.Estado = 3 THEN 1 ELSE 0 END), 0), @oIn = ISNULL(SUM(CASE WHEN r.Estado = 4 THEN 1 ELSE 0 END), 0)
        FROM Experiencia e
        LEFT JOIN Reserva r ON r.IdExperiencia = e.IdExperiencia AND r.Estado IN (3, 4)
        LEFT JOIN Calificacion cal ON cal.IdReserva = r.IdReserva
        WHERE e.IdOrganizador = @idOrg;
    END
    DECLARE @oPctIn DECIMAL(9,1) = CASE WHEN ISNULL(@oAs, 0) + ISNULL(@oIn, 0) > 0 THEN ROUND(@oIn * 100.0 / (@oAs + @oIn), 1) ELSE 0 END;
    DECLARE @oCumple BIT = CASE WHEN @idOrg IS NOT NULL AND ((ISNULL(@oNCal, 0) > 0 AND @oCal < @uCal) OR @oPctIn > @uIna) THEN 1 ELSE 0 END;

    -- Plan del recorrido (Orden, Tipo, Rango del candidato, Plan, Acción, Decisión, Motivo, Ejecutada, Días de ejecución).
    DECLARE @spec TABLE (Ord INT, Tipo INT, Rango INT, PlanN NVARCHAR(100), Acc INT, Decis INT, Motivo NVARCHAR(300), Ej BIT, DiasEj INT);
    INSERT INTO @spec VALUES
        (1, 0, 1, NULL, 1, 1, N'Hay demanda suficiente para ampliar el cupo.', 0, NULL),
        (2, 1, 1, NULL, 3, 2, N'Se mantiene una edición más.', 0, NULL),
        (3, 3, 1, N'Premium', 5, 1, N'Revisar los beneficios con Marketing.', 0, NULL);

    DELETE FROM RecomendacionPlan WHERE IdPlanAccion = @idPlan;
    INSERT INTO RecomendacionPlan (IdPlanAccion, Tipo, IdEntidad, NombreEntidad, Evidencia, AccionSugerida, Decision, MotivoDecision, Ejecutada, FechaEjecucion)
    SELECT @idPlan, s.Tipo, ent.Id, ent.Nombre, ent.Evid, s.Acc, s.Decis, s.Motivo, s.Ej,
           CASE WHEN s.Ej = 1 THEN DATEADD(DAY, s.DiasEj, GETDATE()) END
    FROM @spec s
    CROSS APPLY (
        SELECT k.Id, k.Nombre, CONCAT(k.Esp, N' cliente(s) en lista de espera (umbral ', @uEsp, N'); cupo ', k.Cupo, N'.') AS Evid
        FROM @c0 c JOIN @kx k ON k.Id = c.Id WHERE s.Tipo = 0 AND c.Rango = s.Rango
        UNION ALL
        SELECT k.Id, k.Nombre, CONCAT(N'Ocupación ', FORMAT(k.Pct, '0.#', 'es-AR'), N'% (umbral ', FORMAT(@uOcu, '0.##', 'es-AR'),
                                      N'%): ', k.Res, N'/', k.Cupo, N' lugares.')
        FROM @c1 c JOIN @kx k ON k.Id = c.Id WHERE s.Tipo = 1 AND c.Rango = s.Rango
        UNION ALL
        SELECT @idOrg, N'Eventos Express', CONCAT(N'Calificación ', FORMAT(@oCal, '0.0', 'es-AR'), N' (umbral ', FORMAT(@uCal, '0.0', 'es-AR'),
                                      N') e inasistencia ', FORMAT(@oPctIn, '0.#', 'es-AR'), N'% (umbral ', FORMAT(@uIna, '0.##', 'es-AR'), N'%)',
                                      CASE WHEN @oHist = 1 THEN N', según su historial.' ELSE N'.' END)
        WHERE s.Tipo = 2 AND s.Rango = 1 AND @oCumple = 1
        UNION ALL
        SELECT p.IdPlan, p.Nombre, CONCAT(N'Uso ', FORMAT(u.Pct, '0.0', 'es-AR'), N'% (umbral ', FORMAT(@uPla, '0.##', 'es-AR'), N'%): ',
                                         u.Usadas, N'/', u.Permitidas, N' reservas · ', u.Subs, N' suscripción(es).')
        FROM PlanSuscripcion p
        CROSS APPLY (SELECT z.Subs, z.Usadas, z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, @d, @h) + 1) AS Permitidas,
                    CAST(CASE WHEN z.Subs * p.ReservasMensuales > 0
                              THEN ROUND(z.Usadas * 100.0 / (z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, @d, @h) + 1)), 1)
                              ELSE 0 END AS DECIMAL(9,1)) AS Pct
             FROM (SELECT (SELECT COUNT(*) FROM Suscripcion s2 WHERE s2.IdPlan = p.IdPlan) AS Subs,
                          (SELECT COUNT(*) FROM Reserva r2
                             JOIN Suscripcion s3 ON s3.IdSuscripcion = r2.IdSuscripcion
                             JOIN Experiencia e2 ON e2.IdExperiencia = r2.IdExperiencia
                           WHERE s3.IdPlan = p.IdPlan AND r2.Estado IN (1, 3, 4)
                             AND e2.Fecha >= @d AND e2.Fecha < DATEADD(DAY, 1, @h)) AS Usadas) z) u
        WHERE s.Tipo = 3 AND p.Nombre = s.PlanN AND u.Permitidas > 0 AND u.Pct < @uPla
    ) ent
    ORDER BY s.Ord;
    DECLARE @nRec INT = @@ROWCOUNT;
    INSERT INTO #cambiosDemo VALUES ('RecomendacionPlan', @nRec);
    PRINT CONCAT('Plan de acción ', N'Trimestre en Córdoba', ': recomendaciones armadas con entidades reales.');
END
GO
/* Recomendaciones de 'Otoño en Rosario': entidades reales del período del plan, con la evidencia
   calculada como el motor (solo se incluye la que cumple su regla). Si el plan ya tiene
   recomendaciones válidas, no se toca. */
DECLARE @idPlan INT = (SELECT TOP 1 IdPlanAccion FROM PlanAccion WHERE Titulo = N'Otoño en Rosario');
IF @idPlan IS NOT NULL AND (
       NOT EXISTS (SELECT 1 FROM RecomendacionPlan WHERE IdPlanAccion = @idPlan)
    OR EXISTS (SELECT 1 FROM RecomendacionPlan r WHERE r.IdPlanAccion = @idPlan AND (r.IdEntidad IS NULL
           OR (r.Tipo IN (0, 1) AND NOT EXISTS (SELECT 1 FROM Experiencia x WHERE x.IdExperiencia = r.IdEntidad))
           OR (r.Tipo = 2 AND NOT EXISTS (SELECT 1 FROM Organizador x WHERE x.IdOrganizador = r.IdEntidad))
           OR (r.Tipo = 3 AND NOT EXISTS (SELECT 1 FROM PlanSuscripcion x WHERE x.IdPlan = r.IdEntidad)))))
BEGIN
    DECLARE @d DATE, @h DATE;
    SELECT @d = PeriodoDesde, @h = PeriodoHasta FROM PlanAccion WHERE IdPlanAccion = @idPlan;
    DECLARE @uEsp INT = ISNULL(TRY_CAST((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralListaEsperaAlta') AS INT), 5);
    DECLARE @uOcu DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralOcupacionBaja'), ',', '.') AS DECIMAL(9,2)), 40);
    DECLARE @uCal DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralCalifBaja'), ',', '.') AS DECIMAL(9,2)), 3);
    DECLARE @uIna DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralInasistencia'), ',', '.') AS DECIMAL(9,2)), 30);
    DECLARE @uPla DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralPlanSubutil'), ',', '.') AS DECIMAL(9,2)), 25);

    -- KPIs de las experiencias del período (como AnaliticaDAL.KpisExperiencia); las de historia primero.
    DECLARE @kx TABLE (Id INT, Nombre NVARCHAR(200), Cupo INT, Res INT, Esp INT, Pct DECIMAL(9,1), Hist BIT);
    INSERT INTO @kx
    SELECT e.IdExperiencia, e.Nombre, e.CupoMaximo, x.Res, x.Esp, CAST(ROUND(x.Res * 100.0 / e.CupoMaximo, 1) AS DECIMAL(9,1)),
           CASE WHEN e.Nombre IN (N'Stand-up en el Club', N'Cata de Malbec', N'Escape histórico', N'Trekking de otoño', N'Foto nocturna', N'Cena a ciegas – edición otoño', N'Taller exprés', N'Pintura libre', N'Teatro de verano', N'Cocina thai', N'Ruta del vino') THEN 1 ELSE 0 END
    FROM Experiencia e
    CROSS APPLY (SELECT ISNULL((SELECT SUM(1 + r.CantidadInvitados) FROM Reserva r WHERE r.IdExperiencia = e.IdExperiencia AND r.Estado IN (1, 3, 4)), 0) AS Res,
                        ISNULL((SELECT COUNT(*) FROM ListaEspera le WHERE le.IdExperiencia = e.IdExperiencia AND le.Estado = 0), 0) AS Esp) x
    WHERE e.CupoMaximo > 0 AND e.Fecha >= @d AND e.Fecha < DATEADD(DAY, 1, @h);
    DECLARE @c0 TABLE (Rango INT, Id INT);   -- lista de espera alta
    INSERT INTO @c0 SELECT ROW_NUMBER() OVER (ORDER BY Hist DESC, Esp DESC, Id), Id FROM @kx WHERE Esp >= @uEsp;
    DECLARE @c1 TABLE (Rango INT, Id INT);   -- ocupación baja
    INSERT INTO @c1 SELECT ROW_NUMBER() OVER (ORDER BY Hist DESC, Pct ASC, Id), Id FROM @kx WHERE Pct < @uOcu;

    -- Organizador a revisar: 'Eventos Express' en el período del plan; si en el período no cumple la
    -- regla (o no tiene datos), se usa su historial completo y la evidencia lo aclara.
    DECLARE @idOrg INT = (SELECT IdOrganizador FROM Organizador WHERE Nombre = N'Eventos Express');
    DECLARE @oCal DECIMAL(9,2), @oNCal INT, @oAs INT, @oIn INT, @oHist BIT = 0;
    SELECT @oCal = ISNULL(AVG(CAST(cal.Puntaje AS DECIMAL(9,2))), 0), @oNCal = COUNT(cal.IdCalificacion),
           @oAs = ISNULL(SUM(CASE WHEN r.Estado = 3 THEN 1 ELSE 0 END), 0), @oIn = ISNULL(SUM(CASE WHEN r.Estado = 4 THEN 1 ELSE 0 END), 0)
    FROM Experiencia e
    LEFT JOIN Reserva r ON r.IdExperiencia = e.IdExperiencia AND r.Estado IN (3, 4)
    LEFT JOIN Calificacion cal ON cal.IdReserva = r.IdReserva
    WHERE e.IdOrganizador = @idOrg AND e.Fecha >= @d AND e.Fecha < DATEADD(DAY, 1, @h);
    IF NOT ((ISNULL(@oNCal, 0) > 0 AND @oCal < @uCal) OR (ISNULL(@oAs, 0) + ISNULL(@oIn, 0) > 0 AND @oIn * 100.0 / (@oAs + @oIn) > @uIna))
    BEGIN
        SET @oHist = 1;
        SELECT @oCal = ISNULL(AVG(CAST(cal.Puntaje AS DECIMAL(9,2))), 0), @oNCal = COUNT(cal.IdCalificacion),
               @oAs = ISNULL(SUM(CASE WHEN r.Estado = 3 THEN 1 ELSE 0 END), 0), @oIn = ISNULL(SUM(CASE WHEN r.Estado = 4 THEN 1 ELSE 0 END), 0)
        FROM Experiencia e
        LEFT JOIN Reserva r ON r.IdExperiencia = e.IdExperiencia AND r.Estado IN (3, 4)
        LEFT JOIN Calificacion cal ON cal.IdReserva = r.IdReserva
        WHERE e.IdOrganizador = @idOrg;
    END
    DECLARE @oPctIn DECIMAL(9,1) = CASE WHEN ISNULL(@oAs, 0) + ISNULL(@oIn, 0) > 0 THEN ROUND(@oIn * 100.0 / (@oAs + @oIn), 1) ELSE 0 END;
    DECLARE @oCumple BIT = CASE WHEN @idOrg IS NOT NULL AND ((ISNULL(@oNCal, 0) > 0 AND @oCal < @uCal) OR @oPctIn > @uIna) THEN 1 ELSE 0 END;

    -- Plan del recorrido (Orden, Tipo, Rango del candidato, Plan, Acción, Decisión, Motivo, Ejecutada, Días de ejecución).
    DECLARE @spec TABLE (Ord INT, Tipo INT, Rango INT, PlanN NVARCHAR(100), Acc INT, Decis INT, Motivo NVARCHAR(300), Ej BIT, DiasEj INT);
    INSERT INTO @spec VALUES
        (1, 0, 1, NULL, 1, 1, N'Cupo ampliado.', 1, -5),
        (2, 3, 1, N'Básico', 5, 1, N'Revisar los beneficios.', 0, NULL),
        (3, 1, 1, NULL, 3, 1, N'Se deja una edición más.', 0, NULL);

    DELETE FROM RecomendacionPlan WHERE IdPlanAccion = @idPlan;
    INSERT INTO RecomendacionPlan (IdPlanAccion, Tipo, IdEntidad, NombreEntidad, Evidencia, AccionSugerida, Decision, MotivoDecision, Ejecutada, FechaEjecucion)
    SELECT @idPlan, s.Tipo, ent.Id, ent.Nombre, ent.Evid, s.Acc, s.Decis, s.Motivo, s.Ej,
           CASE WHEN s.Ej = 1 THEN DATEADD(DAY, s.DiasEj, GETDATE()) END
    FROM @spec s
    CROSS APPLY (
        SELECT k.Id, k.Nombre, CONCAT(k.Esp, N' cliente(s) en lista de espera (umbral ', @uEsp, N'); cupo ', k.Cupo, N'.') AS Evid
        FROM @c0 c JOIN @kx k ON k.Id = c.Id WHERE s.Tipo = 0 AND c.Rango = s.Rango
        UNION ALL
        SELECT k.Id, k.Nombre, CONCAT(N'Ocupación ', FORMAT(k.Pct, '0.#', 'es-AR'), N'% (umbral ', FORMAT(@uOcu, '0.##', 'es-AR'),
                                      N'%): ', k.Res, N'/', k.Cupo, N' lugares.')
        FROM @c1 c JOIN @kx k ON k.Id = c.Id WHERE s.Tipo = 1 AND c.Rango = s.Rango
        UNION ALL
        SELECT @idOrg, N'Eventos Express', CONCAT(N'Calificación ', FORMAT(@oCal, '0.0', 'es-AR'), N' (umbral ', FORMAT(@uCal, '0.0', 'es-AR'),
                                      N') e inasistencia ', FORMAT(@oPctIn, '0.#', 'es-AR'), N'% (umbral ', FORMAT(@uIna, '0.##', 'es-AR'), N'%)',
                                      CASE WHEN @oHist = 1 THEN N', según su historial.' ELSE N'.' END)
        WHERE s.Tipo = 2 AND s.Rango = 1 AND @oCumple = 1
        UNION ALL
        SELECT p.IdPlan, p.Nombre, CONCAT(N'Uso ', FORMAT(u.Pct, '0.0', 'es-AR'), N'% (umbral ', FORMAT(@uPla, '0.##', 'es-AR'), N'%): ',
                                         u.Usadas, N'/', u.Permitidas, N' reservas · ', u.Subs, N' suscripción(es).')
        FROM PlanSuscripcion p
        CROSS APPLY (SELECT z.Subs, z.Usadas, z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, @d, @h) + 1) AS Permitidas,
                    CAST(CASE WHEN z.Subs * p.ReservasMensuales > 0
                              THEN ROUND(z.Usadas * 100.0 / (z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, @d, @h) + 1)), 1)
                              ELSE 0 END AS DECIMAL(9,1)) AS Pct
             FROM (SELECT (SELECT COUNT(*) FROM Suscripcion s2 WHERE s2.IdPlan = p.IdPlan) AS Subs,
                          (SELECT COUNT(*) FROM Reserva r2
                             JOIN Suscripcion s3 ON s3.IdSuscripcion = r2.IdSuscripcion
                             JOIN Experiencia e2 ON e2.IdExperiencia = r2.IdExperiencia
                           WHERE s3.IdPlan = p.IdPlan AND r2.Estado IN (1, 3, 4)
                             AND e2.Fecha >= @d AND e2.Fecha < DATEADD(DAY, 1, @h)) AS Usadas) z) u
        WHERE s.Tipo = 3 AND p.Nombre = s.PlanN AND u.Permitidas > 0 AND u.Pct < @uPla
    ) ent
    ORDER BY s.Ord;
    DECLARE @nRec INT = @@ROWCOUNT;
    INSERT INTO #cambiosDemo VALUES ('RecomendacionPlan', @nRec);
    PRINT CONCAT('Plan de acción ', N'Otoño en Rosario', ': recomendaciones armadas con entidades reales.');
END
GO
/* Recomendaciones de 'Verano en CABA': entidades reales del período del plan, con la evidencia
   calculada como el motor (solo se incluye la que cumple su regla). Si el plan ya tiene
   recomendaciones válidas, no se toca. */
DECLARE @idPlan INT = (SELECT TOP 1 IdPlanAccion FROM PlanAccion WHERE Titulo = N'Verano en CABA');
IF @idPlan IS NOT NULL AND (
       NOT EXISTS (SELECT 1 FROM RecomendacionPlan WHERE IdPlanAccion = @idPlan)
    OR EXISTS (SELECT 1 FROM RecomendacionPlan r WHERE r.IdPlanAccion = @idPlan AND (r.IdEntidad IS NULL
           OR (r.Tipo IN (0, 1) AND NOT EXISTS (SELECT 1 FROM Experiencia x WHERE x.IdExperiencia = r.IdEntidad))
           OR (r.Tipo = 2 AND NOT EXISTS (SELECT 1 FROM Organizador x WHERE x.IdOrganizador = r.IdEntidad))
           OR (r.Tipo = 3 AND NOT EXISTS (SELECT 1 FROM PlanSuscripcion x WHERE x.IdPlan = r.IdEntidad)))))
BEGIN
    DECLARE @d DATE, @h DATE;
    SELECT @d = PeriodoDesde, @h = PeriodoHasta FROM PlanAccion WHERE IdPlanAccion = @idPlan;
    DECLARE @uEsp INT = ISNULL(TRY_CAST((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralListaEsperaAlta') AS INT), 5);
    DECLARE @uOcu DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralOcupacionBaja'), ',', '.') AS DECIMAL(9,2)), 40);
    DECLARE @uCal DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralCalifBaja'), ',', '.') AS DECIMAL(9,2)), 3);
    DECLARE @uIna DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralInasistencia'), ',', '.') AS DECIMAL(9,2)), 30);
    DECLARE @uPla DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralPlanSubutil'), ',', '.') AS DECIMAL(9,2)), 25);

    -- KPIs de las experiencias del período (como AnaliticaDAL.KpisExperiencia); las de historia primero.
    DECLARE @kx TABLE (Id INT, Nombre NVARCHAR(200), Cupo INT, Res INT, Esp INT, Pct DECIMAL(9,1), Hist BIT);
    INSERT INTO @kx
    SELECT e.IdExperiencia, e.Nombre, e.CupoMaximo, x.Res, x.Esp, CAST(ROUND(x.Res * 100.0 / e.CupoMaximo, 1) AS DECIMAL(9,1)),
           CASE WHEN e.Nombre IN (N'Stand-up en el Club', N'Cata de Malbec', N'Escape histórico', N'Trekking de otoño', N'Foto nocturna', N'Cena a ciegas – edición otoño', N'Taller exprés', N'Pintura libre', N'Teatro de verano', N'Cocina thai', N'Ruta del vino') THEN 1 ELSE 0 END
    FROM Experiencia e
    CROSS APPLY (SELECT ISNULL((SELECT SUM(1 + r.CantidadInvitados) FROM Reserva r WHERE r.IdExperiencia = e.IdExperiencia AND r.Estado IN (1, 3, 4)), 0) AS Res,
                        ISNULL((SELECT COUNT(*) FROM ListaEspera le WHERE le.IdExperiencia = e.IdExperiencia AND le.Estado = 0), 0) AS Esp) x
    WHERE e.CupoMaximo > 0 AND e.Fecha >= @d AND e.Fecha < DATEADD(DAY, 1, @h);
    DECLARE @c0 TABLE (Rango INT, Id INT);   -- lista de espera alta
    INSERT INTO @c0 SELECT ROW_NUMBER() OVER (ORDER BY Hist DESC, Esp DESC, Id), Id FROM @kx WHERE Esp >= @uEsp;
    DECLARE @c1 TABLE (Rango INT, Id INT);   -- ocupación baja
    INSERT INTO @c1 SELECT ROW_NUMBER() OVER (ORDER BY Hist DESC, Pct ASC, Id), Id FROM @kx WHERE Pct < @uOcu;

    -- Organizador a revisar: 'Eventos Express' en el período del plan; si en el período no cumple la
    -- regla (o no tiene datos), se usa su historial completo y la evidencia lo aclara.
    DECLARE @idOrg INT = (SELECT IdOrganizador FROM Organizador WHERE Nombre = N'Eventos Express');
    DECLARE @oCal DECIMAL(9,2), @oNCal INT, @oAs INT, @oIn INT, @oHist BIT = 0;
    SELECT @oCal = ISNULL(AVG(CAST(cal.Puntaje AS DECIMAL(9,2))), 0), @oNCal = COUNT(cal.IdCalificacion),
           @oAs = ISNULL(SUM(CASE WHEN r.Estado = 3 THEN 1 ELSE 0 END), 0), @oIn = ISNULL(SUM(CASE WHEN r.Estado = 4 THEN 1 ELSE 0 END), 0)
    FROM Experiencia e
    LEFT JOIN Reserva r ON r.IdExperiencia = e.IdExperiencia AND r.Estado IN (3, 4)
    LEFT JOIN Calificacion cal ON cal.IdReserva = r.IdReserva
    WHERE e.IdOrganizador = @idOrg AND e.Fecha >= @d AND e.Fecha < DATEADD(DAY, 1, @h);
    IF NOT ((ISNULL(@oNCal, 0) > 0 AND @oCal < @uCal) OR (ISNULL(@oAs, 0) + ISNULL(@oIn, 0) > 0 AND @oIn * 100.0 / (@oAs + @oIn) > @uIna))
    BEGIN
        SET @oHist = 1;
        SELECT @oCal = ISNULL(AVG(CAST(cal.Puntaje AS DECIMAL(9,2))), 0), @oNCal = COUNT(cal.IdCalificacion),
               @oAs = ISNULL(SUM(CASE WHEN r.Estado = 3 THEN 1 ELSE 0 END), 0), @oIn = ISNULL(SUM(CASE WHEN r.Estado = 4 THEN 1 ELSE 0 END), 0)
        FROM Experiencia e
        LEFT JOIN Reserva r ON r.IdExperiencia = e.IdExperiencia AND r.Estado IN (3, 4)
        LEFT JOIN Calificacion cal ON cal.IdReserva = r.IdReserva
        WHERE e.IdOrganizador = @idOrg;
    END
    DECLARE @oPctIn DECIMAL(9,1) = CASE WHEN ISNULL(@oAs, 0) + ISNULL(@oIn, 0) > 0 THEN ROUND(@oIn * 100.0 / (@oAs + @oIn), 1) ELSE 0 END;
    DECLARE @oCumple BIT = CASE WHEN @idOrg IS NOT NULL AND ((ISNULL(@oNCal, 0) > 0 AND @oCal < @uCal) OR @oPctIn > @uIna) THEN 1 ELSE 0 END;

    -- Plan del recorrido (Orden, Tipo, Rango del candidato, Plan, Acción, Decisión, Motivo, Ejecutada, Días de ejecución).
    DECLARE @spec TABLE (Ord INT, Tipo INT, Rango INT, PlanN NVARCHAR(100), Acc INT, Decis INT, Motivo NVARCHAR(300), Ej BIT, DiasEj INT);
    INSERT INTO @spec VALUES
        (1, 0, 1, NULL, 1, 1, N'Cupo ampliado.', 1, -20),
        (2, 2, 1, NULL, 4, 2, N'Se acordó un plan de mejora con el organizador.', 0, NULL),
        (3, 1, 1, NULL, 3, 2, N'Se decidió no volver a programarla.', 0, NULL);

    DELETE FROM RecomendacionPlan WHERE IdPlanAccion = @idPlan;
    INSERT INTO RecomendacionPlan (IdPlanAccion, Tipo, IdEntidad, NombreEntidad, Evidencia, AccionSugerida, Decision, MotivoDecision, Ejecutada, FechaEjecucion)
    SELECT @idPlan, s.Tipo, ent.Id, ent.Nombre, ent.Evid, s.Acc, s.Decis, s.Motivo, s.Ej,
           CASE WHEN s.Ej = 1 THEN DATEADD(DAY, s.DiasEj, GETDATE()) END
    FROM @spec s
    CROSS APPLY (
        SELECT k.Id, k.Nombre, CONCAT(k.Esp, N' cliente(s) en lista de espera (umbral ', @uEsp, N'); cupo ', k.Cupo, N'.') AS Evid
        FROM @c0 c JOIN @kx k ON k.Id = c.Id WHERE s.Tipo = 0 AND c.Rango = s.Rango
        UNION ALL
        SELECT k.Id, k.Nombre, CONCAT(N'Ocupación ', FORMAT(k.Pct, '0.#', 'es-AR'), N'% (umbral ', FORMAT(@uOcu, '0.##', 'es-AR'),
                                      N'%): ', k.Res, N'/', k.Cupo, N' lugares.')
        FROM @c1 c JOIN @kx k ON k.Id = c.Id WHERE s.Tipo = 1 AND c.Rango = s.Rango
        UNION ALL
        SELECT @idOrg, N'Eventos Express', CONCAT(N'Calificación ', FORMAT(@oCal, '0.0', 'es-AR'), N' (umbral ', FORMAT(@uCal, '0.0', 'es-AR'),
                                      N') e inasistencia ', FORMAT(@oPctIn, '0.#', 'es-AR'), N'% (umbral ', FORMAT(@uIna, '0.##', 'es-AR'), N'%)',
                                      CASE WHEN @oHist = 1 THEN N', según su historial.' ELSE N'.' END)
        WHERE s.Tipo = 2 AND s.Rango = 1 AND @oCumple = 1
        UNION ALL
        SELECT p.IdPlan, p.Nombre, CONCAT(N'Uso ', FORMAT(u.Pct, '0.0', 'es-AR'), N'% (umbral ', FORMAT(@uPla, '0.##', 'es-AR'), N'%): ',
                                         u.Usadas, N'/', u.Permitidas, N' reservas · ', u.Subs, N' suscripción(es).')
        FROM PlanSuscripcion p
        CROSS APPLY (SELECT z.Subs, z.Usadas, z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, @d, @h) + 1) AS Permitidas,
                    CAST(CASE WHEN z.Subs * p.ReservasMensuales > 0
                              THEN ROUND(z.Usadas * 100.0 / (z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, @d, @h) + 1)), 1)
                              ELSE 0 END AS DECIMAL(9,1)) AS Pct
             FROM (SELECT (SELECT COUNT(*) FROM Suscripcion s2 WHERE s2.IdPlan = p.IdPlan) AS Subs,
                          (SELECT COUNT(*) FROM Reserva r2
                             JOIN Suscripcion s3 ON s3.IdSuscripcion = r2.IdSuscripcion
                             JOIN Experiencia e2 ON e2.IdExperiencia = r2.IdExperiencia
                           WHERE s3.IdPlan = p.IdPlan AND r2.Estado IN (1, 3, 4)
                             AND e2.Fecha >= @d AND e2.Fecha < DATEADD(DAY, 1, @h)) AS Usadas) z) u
        WHERE s.Tipo = 3 AND p.Nombre = s.PlanN AND u.Permitidas > 0 AND u.Pct < @uPla
    ) ent
    ORDER BY s.Ord;
    DECLARE @nRec INT = @@ROWCOUNT;
    INSERT INTO #cambiosDemo VALUES ('RecomendacionPlan', @nRec);
    PRINT CONCAT('Plan de acción ', N'Verano en CABA', ': recomendaciones armadas con entidades reales.');
END
GO
PRINT 'PN03: 4 planes de accion de demo sembrados (Borrador/Aprobado/EnEjecucion/Cerrado).';
GO
