/* ============================================================================
   26 - PN03: MAS PLANES DE ACCION de demostracion
   ----------------------------------------------------------------------------
   Complementa a 24_Planes_Demo_PN03.sql (que sembro 1 plan por estado) con 4
   planes adicionales, tambien uno por estado, pero con mas variedad de tipos de
   accion (ProgramarEdicion/AmpliarCupo/CancelarExperiencia/SuspenderOrganizador)
   y, en el plan Cerrado, un comparativo Antes/Despues MIXTO (algunos indicadores
   mejoran, otros empeoran) en vez de una mejora pareja en todos — mas realista
   para mostrar que la evaluacion es un analisis real, no un tramite.

   Las recomendaciones se arman con ENTIDADES REALES (experiencias de la historia
   del 23 primero, el organizador 'Eventos Express' y los planes Basico/Estandar/
   Premium), con la evidencia calculada desde los datos del periodo de cada plan
   como lo hace el motor; solo se incluye la que cumple su regla.
   IDEMPOTENTE: cada plan esta guardado por "IF NOT EXISTS (...Titulo = N'...')" y
   sus recomendaciones solo se (re)arman si faltan o apuntan a algo inexistente.
   Ejecutar DESPUES de 24_Planes_Demo_PN03.sql (no lo reemplaza ni lo toca).
   ============================================================================ */
SET NOCOUNT ON;
GO

DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
DECLARE @idPlan INT;

/* ============================================================================
   A) BORRADOR — lanzamiento de experiencias de primavera
   ============================================================================ */
IF NOT EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'Lanzamiento de experiencias de primavera')
BEGIN
    INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado, FechaCreacion)
    VALUES (N'Lanzamiento de experiencias de primavera', DATEADD(MONTH, -2, @hoy), @hoy, 0, DATEADD(DAY, -1, GETDATE()));
    SET @idPlan = SCOPE_IDENTITY();
END
GO

DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
DECLARE @idPlan INT;

/* ============================================================================
   B) APROBADO — reorganización de talleres gastronómicos
   ============================================================================ */
IF NOT EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'Reorganización de talleres gastronómicos')
BEGIN
    INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado, FechaCreacion)
    VALUES (N'Reorganización de talleres gastronómicos', DATEADD(MONTH, -3, @hoy), @hoy, 1, DATEADD(DAY, -8, GETDATE()));
    SET @idPlan = SCOPE_IDENTITY();
END
GO

DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
DECLARE @idPlan INT;

/* ============================================================================
   C) EN EJECUCION — optimización de cupos en Buenos Aires
   ============================================================================ */
IF NOT EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'Optimización de cupos — Buenos Aires')
BEGIN
    INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado, FechaCreacion)
    VALUES (N'Optimización de cupos — Buenos Aires', DATEADD(MONTH, -3, @hoy), @hoy, 2, DATEADD(DAY, -15, GETDATE()));
    SET @idPlan = SCOPE_IDENTITY();
    -- Snapshot "Antes" = KPIs del período analizado (se congela al crear el plan).
    INSERT INTO KpiSnapshot (IdPlanAccion, Momento, Clave, Valor) VALUES
        (@idPlan, 0, 'EnEspera', 34), (@idPlan, 0, 'OfertasVencidas', 9),
        (@idPlan, 0, 'CancelacionesATiempo', 16), (@idPlan, 0, 'CancelacionesTardias', 10),
        (@idPlan, 0, 'Inasistencias', 21), (@idPlan, 0, 'Altas', 24),
        (@idPlan, 0, 'Renovaciones', 9), (@idPlan, 0, 'IngresosPlanes', 103000);
END
GO

DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
DECLARE @idPlan INT;

/* ============================================================================
   D) CERRADO — reestructuración de oferta de invierno (comparativo MIXTO:
      algunos indicadores mejoran, otros empeoran — no es una mejora pareja).
   ============================================================================ */
IF NOT EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'Reestructuración de oferta — invierno anterior')
BEGIN
    INSERT INTO PlanAccion (Titulo, PeriodoDesde, PeriodoHasta, Estado, FechaCreacion, FechaCierre)
    VALUES (N'Reestructuración de oferta — invierno anterior', DATEADD(MONTH, -9, @hoy), DATEADD(MONTH, -6, @hoy), 3,
            DATEADD(DAY, -50, GETDATE()), DATEADD(DAY, -10, GETDATE()));
    SET @idPlan = SCOPE_IDENTITY();
    -- Comparativo Antes/Despues MIXTO: espera/ingresos/renovaciones mejoran, pero
    -- cancelaciones e inasistencias empeoran (otros factores externos al plan).
    INSERT INTO KpiSnapshot (IdPlanAccion, Momento, Clave, Valor) VALUES
        (@idPlan, 0, 'EnEspera', 27),  (@idPlan, 1, 'EnEspera', 9),
        (@idPlan, 0, 'OfertasVencidas', 5),  (@idPlan, 1, 'OfertasVencidas', 4),
        (@idPlan, 0, 'CancelacionesATiempo', 11), (@idPlan, 1, 'CancelacionesATiempo', 15),
        (@idPlan, 0, 'CancelacionesTardias', 6),  (@idPlan, 1, 'CancelacionesTardias', 10),
        (@idPlan, 0, 'Inasistencias', 14), (@idPlan, 1, 'Inasistencias', 18),
        (@idPlan, 0, 'Altas', 16), (@idPlan, 1, 'Altas', 22),
        (@idPlan, 0, 'Renovaciones', 6), (@idPlan, 1, 'Renovaciones', 11),
        (@idPlan, 0, 'IngresosPlanes', 79000), (@idPlan, 1, 'IngresosPlanes', 98500);
END
GO

/* E) Recomendaciones con entidades reales para los 4 planes. ------------------ */
IF OBJECT_ID('tempdb..#cambiosDemo') IS NULL CREATE TABLE #cambiosDemo (Tabla SYSNAME, N INT);
GO
/* Recomendaciones de 'Lanzamiento de experiencias de primavera': entidades reales del período del plan, con la evidencia
   calculada como el motor (solo se incluye la que cumple su regla). Si el plan ya tiene
   recomendaciones válidas, no se toca. */
DECLARE @idPlan INT = (SELECT TOP 1 IdPlanAccion FROM PlanAccion WHERE Titulo = N'Lanzamiento de experiencias de primavera');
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
        (1, 0, 1, NULL, 0, 0, NULL, 0, NULL),
        (2, 0, 2, NULL, 1, 0, NULL, 0, NULL),
        (3, 1, 1, NULL, 2, 0, NULL, 0, NULL),
        (4, 1, 2, NULL, 3, 0, NULL, 0, NULL),
        (5, 2, 1, NULL, 4, 0, NULL, 0, NULL),
        (6, 3, 1, N'Básico', 5, 0, NULL, 0, NULL);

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
    PRINT CONCAT('Plan de acción ', N'Lanzamiento de experiencias de primavera', ': recomendaciones armadas con entidades reales.');
END
GO
/* Recomendaciones de 'Reorganización de talleres gastronómicos': entidades reales del período del plan, con la evidencia
   calculada como el motor (solo se incluye la que cumple su regla). Si el plan ya tiene
   recomendaciones válidas, no se toca. */
DECLARE @idPlan INT = (SELECT TOP 1 IdPlanAccion FROM PlanAccion WHERE Titulo = N'Reorganización de talleres gastronómicos');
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
        (1, 0, 1, NULL, 0, 1, N'Hay demanda sostenida: se abre una nueva edición.', 0, NULL),
        (2, 0, 2, NULL, 1, 1, N'Se amplía el cupo sin abrir una edición nueva.', 0, NULL),
        (3, 1, 1, NULL, 3, 1, N'Baja demanda: no se vuelve a programar.', 0, NULL),
        (4, 1, 2, NULL, 3, 2, N'Se mantiene una edición más antes de decidir.', 0, NULL),
        (5, 2, 1, NULL, 4, 2, N'Se acordó un plan de mejora con el organizador antes de suspenderlo.', 0, NULL),
        (6, 3, 1, N'Estándar', 5, 1, N'Revisar los beneficios con Marketing.', 0, NULL);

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
    PRINT CONCAT('Plan de acción ', N'Reorganización de talleres gastronómicos', ': recomendaciones armadas con entidades reales.');
END
GO
/* Recomendaciones de 'Optimización de cupos — Buenos Aires': entidades reales del período del plan, con la evidencia
   calculada como el motor (solo se incluye la que cumple su regla). Si el plan ya tiene
   recomendaciones válidas, no se toca. */
DECLARE @idPlan INT = (SELECT TOP 1 IdPlanAccion FROM PlanAccion WHERE Titulo = N'Optimización de cupos — Buenos Aires');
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
        (1, 0, 1, NULL, 0, 1, N'Nueva edición programada.', 1, -9),
        (2, 0, 2, NULL, 1, 1, N'Cupo ampliado.', 1, -7),
        (3, 1, 1, NULL, 3, 1, N'Se decidió no volver a programarla.', 1, -4),
        (4, 2, 1, NULL, 4, 2, N'Se acordó un plan de mejora con el organizador.', 0, NULL),
        (5, 1, 2, NULL, 3, 1, N'Pendiente de confirmar con el organizador.', 0, NULL),
        (6, 3, 1, N'Premium', 5, 1, N'Pendiente de revisión con Marketing.', 0, NULL);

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
    PRINT CONCAT('Plan de acción ', N'Optimización de cupos — Buenos Aires', ': recomendaciones armadas con entidades reales.');
END
GO
/* Recomendaciones de 'Reestructuración de oferta — invierno anterior': entidades reales del período del plan, con la evidencia
   calculada como el motor (solo se incluye la que cumple su regla). Si el plan ya tiene
   recomendaciones válidas, no se toca. */
DECLARE @idPlan INT = (SELECT TOP 1 IdPlanAccion FROM PlanAccion WHERE Titulo = N'Reestructuración de oferta — invierno anterior');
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
        (1, 0, 1, NULL, 0, 1, N'Nueva edición programada.', 1, -35),
        (2, 0, 2, NULL, 1, 1, N'Cupo ampliado.', 1, -30),
        (3, 1, 1, NULL, 3, 1, N'Se decidió no volver a programarla.', 1, -25),
        (4, 1, 2, NULL, 3, 1, N'Se decidió no volver a programarla.', 1, -24),
        (5, 2, 1, NULL, 4, 2, N'Se acordó un plan de mejora con el organizador.', 0, NULL),
        (6, 3, 1, N'Estándar', 5, 2, N'Se mantienen los beneficios sin cambios.', 0, NULL);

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
    PRINT CONCAT('Plan de acción ', N'Reestructuración de oferta — invierno anterior', ': recomendaciones armadas con entidades reales.');
END
GO
PRINT 'PN03: hasta 4 planes de accion adicionales sembrados (si no existian).';
GO
