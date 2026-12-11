/* ============================================================================
   31 - Limpiar los DATOS DE DEMOSTRACION (todo lo visible queda coherente)
   ----------------------------------------------------------------------------
   Sobre una base EXISTENTE (y anexado al final del instalador consolidado):
     A) Historia PN03: experiencias "[H] ..." sin prefijo, descripcion/ubicacion
        reales; organizador 'Eventos Dudosos' -> 'Eventos Express' (mismos datos y
        calificaciones); comentarios/motivos de demo -> texto real.
     B) 'Plan Demostración Interno': clientes de prueba (cli*@demo.experiencehub) a
        Basico/Estandar/Premium con suscripciones vigentes; reservas fuera de la
        anticipacion del plan nuevo re-fechadas o eliminadas; se elimina el plan.
     C) Planes de accion del 24/26: recomendaciones con entidades REALES y evidencia
        calculada desde los datos (un plan por estado; el Cerrado conserva su
        comparativo Antes/Despues). Titulos sin prefijo '[DEMO]' (lista fija).
     D) Experiencias del sembrado de desarrollo: organizador propio, descripcion y
        ubicacion reales, sin 'Evento Pasado N'; sufijo de edicion unificado ' — ed. N'.
     E) Emails de clientes sin 'demo' (@demo.com -> @mail.com; los del sembrado pasan a
        un dominio propio que los sigue identificando).
   Sin cambios de esquema. IDEMPOTENTE: una segunda corrida no cambia nada.
   Al final re-sella (marcador __Reseal) las tablas con DV que haya modificado.
   ============================================================================ */
SET NOCOUNT ON;
GO
IF OBJECT_ID('tempdb..#cambiosDemo') IS NOT NULL DROP TABLE #cambiosDemo;
CREATE TABLE #cambiosDemo (Tabla SYSNAME, N INT);
GO

/* ============================ A) Historia PN03 ============================ */
/* ---------------------------------------------------------------------------
   Historia PN03: nombres y textos REALES (reemplaza las marcas de demo).
   - Experiencias "[H] ..." -> nombre sin prefijo; si ese nombre ya existe, se
     numera como edición (" — ed. N"), igual que las ediciones de la app.
   - Descripcion 'Historia PN03 (demo).' / Ubicacion 'Sede demo' -> texto real.
   - Organizador 'Eventos Dudosos' -> 'Eventos Express' (mismos teléfono, estado
     y calificaciones; contacto y mail sin la marca).
   - Comentarios de calificación y motivos de cancelación de demo -> texto real.
   - Recomendaciones guardadas: el nombre de la entidad se sincroniza con el actual.
   Idempotente: si no queda ninguna marca, no cambia nada.
   --------------------------------------------------------------------------- */
SET NOCOUNT ON;
IF OBJECT_ID('tempdb..#cambiosDemo') IS NULL CREATE TABLE #cambiosDemo (Tabla SYSNAME, N INT);
DECLARE @rc INT;
DECLARE @mapH TABLE (Viejo NVARCHAR(200), Nuevo NVARCHAR(200), Descr NVARCHAR(500), Ubic NVARCHAR(200));
INSERT INTO @mapH (Viejo, Nuevo, Descr, Ubic) VALUES
    (N'[H] Stand-up en el Club', N'Stand-up en el Club', N'Noche de stand-up con tres comediantes de la escena porteña.', N'Almagro'),
    (N'[H] Cata de Malbec', N'Cata de Malbec', N'Degustación guiada de malbecs de altura con maridaje de quesos regionales.', N'Luján de Cuyo'),
    (N'[H] Escape histórico', N'Escape histórico', N'Sala de escape ambientada en el Buenos Aires de 1810: sesenta minutos para resolver el enigma.', N'San Telmo'),
    (N'[H] Trekking de otoño', N'Trekking de otoño', N'Caminata guiada de dificultad media por las Sierras Chicas, con merienda serrana.', N'Sierras Chicas'),
    (N'[H] Foto nocturna', N'Foto nocturna', N'Salida fotográfica por la costanera con técnicas de larga exposición.', N'Costanera'),
    (N'[H] Cena a ciegas', N'Cena a ciegas – edición otoño', N'Cena de pasos servida a oscuras, guiada solo por aromas, sabores y texturas.', N'Palermo'),
    (N'[H] Taller exprés', N'Taller exprés', N'Taller rápido de manualidades: en una hora te llevás tu pieza terminada.', N'Belgrano'),
    (N'[H] Pintura libre', N'Pintura libre', N'Taller abierto de pintura con modelo vivo; materiales incluidos.', N'Recoleta'),
    (N'[H] Teatro de verano', N'Teatro de verano', N'Comedia ligera en sala al aire libre, ideal para las noches de verano.', N'Parque Centenario'),
    (N'[H] Cocina thai', N'Cocina thai', N'Clase práctica de cocina tailandesa: curry verde, pad thai y rolls frescos.', N'Villa Crespo'),
    (N'[H] Ruta del vino', N'Ruta del vino', N'Recorrido por tres bodegas de Maipú con almuerzo campestre.', N'Maipú');

DECLARE @idH INT, @nuevoH NVARCHAR(200), @nH INT;
DECLARE cHist CURSOR LOCAL FAST_FORWARD FOR
    SELECT e.IdExperiencia, m.Nuevo FROM Experiencia e JOIN @mapH m ON m.Viejo = e.Nombre ORDER BY e.IdExperiencia;
OPEN cHist;
FETCH NEXT FROM cHist INTO @idH, @nuevoH;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @nH = (SELECT COUNT(*) FROM Experiencia WHERE Nombre = @nuevoH OR Nombre LIKE @nuevoH + N' — ed. %');
    UPDATE Experiencia
       SET Nombre = CASE WHEN @nH = 0 THEN @nuevoH ELSE @nuevoH + N' — ed. ' + CAST(@nH + 1 AS NVARCHAR(10)) END
     WHERE IdExperiencia = @idH;
    INSERT INTO #cambiosDemo VALUES ('Experiencia', 1);
    FETCH NEXT FROM cHist INTO @idH, @nuevoH;
END
CLOSE cHist;
DEALLOCATE cHist;

UPDATE e SET Descripcion = m.Descr, Ubicacion = m.Ubic
FROM Experiencia e JOIN @mapH m ON e.Nombre = m.Nuevo OR e.Nombre LIKE m.Nuevo + N' — ed. %'
WHERE e.Descripcion = N'Historia PN03 (demo).' OR e.Ubicacion = N'Sede demo';

IF EXISTS (SELECT 1 FROM Organizador WHERE Nombre = N'Eventos Dudosos')
   AND NOT EXISTS (SELECT 1 FROM Organizador WHERE Nombre = N'Eventos Express')
BEGIN
    UPDATE Organizador SET Nombre = N'Eventos Express' WHERE Nombre = N'Eventos Dudosos';
    SET @rc = @@ROWCOUNT; INSERT INTO #cambiosDemo VALUES ('Organizador', @rc);
END
UPDATE Organizador SET Contacto = N'Romina Duarte', Mail = N'contacto@eventosexpress.com'
WHERE Nombre = N'Eventos Express' AND (Contacto = N'R. Dudoso' OR Mail = N'contacto@eventosdudosos.com');
SET @rc = @@ROWCOUNT; IF @rc > 0 INSERT INTO #cambiosDemo VALUES ('Organizador', @rc);

UPDATE Calificacion SET Comentario = CASE Puntaje WHEN 5 THEN N'Excelente, volvería sin dudarlo.' WHEN 4 THEN N'Muy buena experiencia.' WHEN 3 THEN N'Estuvo bien, aunque esperaba más.' WHEN 2 THEN N'Desorganizado y empezó tarde.' ELSE N'Muy mala experiencia.' END
WHERE Comentario = N'Historia PN03 (demo).';
UPDATE Reserva SET MotivoCancelacion = N'El cliente no pudo asistir por un imprevisto.' WHERE MotivoCancelacion = N'Cancelación demo';
UPDATE ReservaHistorial SET ValorNuevo = N'El cliente no pudo asistir por un imprevisto.'
WHERE Campo = 'MotivoCancelacion' AND ValorNuevo = N'Cancelación demo';

-- Recomendaciones guardadas: el nombre mostrado sigue al de la entidad (Id) renombrada.
UPDATE r SET NombreEntidad = e.Nombre FROM RecomendacionPlan r JOIN Experiencia e ON e.IdExperiencia = r.IdEntidad
WHERE r.Tipo IN (0, 1) AND r.NombreEntidad <> e.Nombre;
UPDATE r SET NombreEntidad = o.Nombre FROM RecomendacionPlan r JOIN Organizador o ON o.IdOrganizador = r.IdEntidad
WHERE r.Tipo = 2 AND r.NombreEntidad <> o.Nombre;
UPDATE r SET NombreEntidad = p.Nombre FROM RecomendacionPlan r JOIN PlanSuscripcion p ON p.IdPlan = r.IdEntidad
WHERE r.Tipo = 3 AND r.NombreEntidad <> p.Nombre;
PRINT 'Historia PN03: nombres y textos reales verificados.';
GO

/* ===================== B) Plan de demostración interno ===================== */
/* ---------------------------------------------------------------------------
   B) 'Plan Demostración Interno' (lo creaba BLL/SeedDesarrollo: $1, 50 reservas, 400 días)
      - Cada cliente de prueba (sus suscripciones de ese plan) pasa a Básico, Estándar o
        Premium: el plan tiene que cubrir la anticipación de sus reservas futuras, sus
        invitados y el acceso premium; el resto se reparte entre los tres.
      - Reservas Pendientes/Confirmadas hechas antes de lo que permite el plan nuevo: se
        re-fechan al primer día permitido (con su historial); si no hay fecha válida
        (sería futura o posterior al inicio), se eliminan liberando el cupo.
        Canceladas fuera de ventana: se eliminan. Asistió/No asistió: no se tocan.
      - Si con las fechas corregidas se supera el límite mensual del plan, sube de plan.
      - Suscripción vigente (mes a mes desde su inicio) + su alta y renovaciones pagadas.
      - Recomendaciones que apuntaban a ese plan -> 'Estándar' (evidencia recalculada).
      - Se elimina el plan.
   --------------------------------------------------------------------------- */
SET NOCOUNT ON;
SET XACT_ABORT ON;
IF OBJECT_ID('tempdb..#cambiosDemo') IS NULL CREATE TABLE #cambiosDemo (Tabla SYSNAME, N INT);
DECLARE @demo INT = (SELECT IdPlan FROM PlanSuscripcion WHERE Nombre = N'Plan Demostración Interno');
IF @demo IS NULL
    PRINT 'Plan de demostración: no existe (sin cambios).';
ELSE
BEGIN
    DECLARE @hoy DATE = CAST(GETDATE() AS DATE), @ahora DATETIME = GETDATE();
    DECLARE @bas INT = (SELECT IdPlan FROM PlanSuscripcion WHERE Nombre = N'Básico'),
            @est INT = (SELECT IdPlan FROM PlanSuscripcion WHERE Nombre = N'Estándar'),
            @pre INT = (SELECT IdPlan FROM PlanSuscripcion WHERE Nombre = N'Premium');
    IF @bas IS NULL OR @est IS NULL OR @pre IS NULL
        THROW 50031, 'Faltan los planes Básico/Estándar/Premium: no se puede reasignar el plan de demostración.', 1;

    BEGIN TRANSACTION;

    IF OBJECT_ID('tempdb..#susB') IS NOT NULL DROP TABLE #susB;
    SELECT s.IdSuscripcion, s.IdCliente, s.FechaInicio,
           ROW_NUMBER() OVER (ORDER BY s.IdCliente) AS Rn,
           ISNULL((SELECT MAX(DATEDIFF(DAY, @hoy, e.Fecha)) FROM Reserva r JOIN Experiencia e ON e.IdExperiencia = r.IdExperiencia
                   WHERE r.IdCliente = s.IdCliente AND r.Estado IN (0, 1) AND e.Fecha > @hoy), 0) AS Necesidad,
           (SELECT COUNT(*) FROM Reserva r JOIN Experiencia e ON e.IdExperiencia = r.IdExperiencia
             WHERE r.IdCliente = s.IdCliente AND r.Estado IN (0, 1) AND e.Premium = 1) AS Prem,
           ISNULL((SELECT MAX(r.CantidadInvitados) FROM Reserva r WHERE r.IdCliente = s.IdCliente AND r.Estado IN (0, 1)), 0) AS MaxInv,
           CAST(NULL AS INT) AS IdPlan
    INTO #susB
    FROM Suscripcion s WHERE s.IdPlan = @demo;

    UPDATE #susB SET IdPlan =
        CASE WHEN Prem > 0 OR MaxInv > 1 OR Necesidad > 45 THEN @pre
             WHEN Necesidad > 30 OR MaxInv = 1 THEN CASE WHEN Rn % 2 = 0 THEN @est ELSE @pre END
             ELSE CASE Rn % 3 WHEN 0 THEN @bas WHEN 1 THEN @est ELSE @pre END END;

    IF OBJECT_ID('tempdb..#resB') IS NOT NULL DROP TABLE #resB;
    CREATE TABLE #resB (IdReserva INT PRIMARY KEY, IdSuscripcion INT, Estado INT, FR DATETIME, NuevoFR DATETIME,
                        IdExperiencia INT, Lugares INT, ATiempo BIT, Accion CHAR(1));
    DECLARE @pasada INT = 0;
    WHILE @pasada < 3
    BEGIN
        DELETE FROM #resB;
        INSERT INTO #resB
        SELECT r.IdReserva, s.IdSuscripcion, r.Estado, r.FechaReserva, f.NuevoFR, r.IdExperiencia, 1 + r.CantidadInvitados, r.CancelacionATiempo,
               CASE WHEN r.Estado IN (3, 4) OR DATEDIFF(DAY, r.FechaReserva, e.Fecha) <= p.AnticipacionMaximaDias THEN 'N'
                    WHEN r.Estado = 2 THEN 'D'
                    WHEN f.NuevoFR > @ahora OR f.NuevoFR >= CAST(e.Fecha AS DATETIME) + CAST(e.HoraInicio AS DATETIME) THEN 'D'
                    ELSE 'F' END
        FROM Reserva r
        JOIN #susB s ON s.IdCliente = r.IdCliente
        JOIN PlanSuscripcion p ON p.IdPlan = s.IdPlan
        JOIN Experiencia e ON e.IdExperiencia = r.IdExperiencia
        CROSS APPLY (SELECT CASE WHEN DATEDIFF(DAY, r.FechaReserva, e.Fecha) > p.AnticipacionMaximaDias
                                 THEN DATEADD(DAY, DATEDIFF(DAY, r.FechaReserva, e.Fecha) - p.AnticipacionMaximaDias, r.FechaReserva)
                                 ELSE r.FechaReserva END AS NuevoFR) f;
        -- Límite mensual del plan con las fechas corregidas (las canceladas a tiempo devuelven el cupo).
        UPDATE s SET IdPlan = CASE s.IdPlan WHEN @bas THEN @est ELSE @pre END
        FROM #susB s JOIN PlanSuscripcion p ON p.IdPlan = s.IdPlan
        WHERE s.IdPlan <> @pre
          AND EXISTS (SELECT 1 FROM #resB x
                      WHERE x.IdSuscripcion = s.IdSuscripcion AND x.Accion <> 'D' AND NOT (x.Estado = 2 AND x.ATiempo = 1)
                      GROUP BY YEAR(x.NuevoFR), MONTH(x.NuevoFR) HAVING COUNT(*) > p.ReservasMensuales);
        IF @@ROWCOUNT = 0 BREAK;
        SET @pasada += 1;
    END

    -- Eliminar las que no tienen fecha válida (las activas liberan su cupo).
    UPDATE e SET CupoDisponible = CASE WHEN e.CupoDisponible + d.L > e.CupoMaximo THEN e.CupoMaximo ELSE e.CupoDisponible + d.L END
    FROM Experiencia e JOIN (SELECT IdExperiencia, SUM(Lugares) AS L FROM #resB WHERE Accion = 'D' AND Estado IN (0, 1) GROUP BY IdExperiencia) d
      ON d.IdExperiencia = e.IdExperiencia;
    UPDATE e SET Estado = 0 FROM Experiencia e
    WHERE e.Estado = 1 AND e.CupoDisponible > 0 AND e.IdExperiencia IN (SELECT IdExperiencia FROM #resB WHERE Accion = 'D' AND Estado IN (0, 1));
    DELETE h FROM ReservaHistorial h JOIN #resB x ON x.IdReserva = h.IdReserva WHERE x.Accion = 'D';
    DELETE c FROM Calificacion c JOIN #resB x ON x.IdReserva = c.IdReserva WHERE x.Accion = 'D';
    DELETE r FROM Reserva r JOIN #resB x ON x.IdReserva = r.IdReserva WHERE x.Accion = 'D';
    DECLARE @nDel INT = @@ROWCOUNT;
    INSERT INTO #cambiosDemo VALUES ('Reserva', @nDel);

    -- Re-fechar (con el historial de alta/confirmación).
    UPDATE h SET Fecha = DATEADD(SECOND, DATEDIFF(SECOND, x.FR, x.NuevoFR), h.Fecha)
    FROM ReservaHistorial h JOIN #resB x ON x.IdReserva = h.IdReserva
    WHERE x.Accion = 'F' AND h.Accion IN ('CREAR', 'CREAR_CONFIRMAR', 'CONFIRMAR');
    UPDATE h SET ValorNuevo = CONVERT(NVARCHAR(19), x.NuevoFR, 120)
    FROM ReservaHistorial h JOIN #resB x ON x.IdReserva = h.IdReserva
    WHERE x.Accion = 'F' AND h.Campo = 'FechaReserva';
    UPDATE r SET FechaReserva = x.NuevoFR FROM Reserva r JOIN #resB x ON x.IdReserva = r.IdReserva WHERE x.Accion = 'F';

    -- Suscripción en el plan nuevo, vigente: mes a mes desde su inicio hasta pasar hoy.
    UPDATE s SET IdPlan = b.IdPlan,
                 FechaVencimiento = DATEADD(MONTH, v.Meses, b.FechaInicio),
                 Estado = 0,
                 PeriodoConsumo = DATEFROMPARTS(YEAR(@hoy), MONTH(@hoy), 1),
                 ReservasConsumidasMes = (SELECT COUNT(*) FROM Reserva r
                                          WHERE r.IdCliente = b.IdCliente AND r.FechaReserva <= @ahora
                                            AND r.FechaReserva >= DATEFROMPARTS(YEAR(@hoy), MONTH(@hoy), 1)
                                            AND r.Estado <> 4 AND NOT (r.Estado = 2 AND r.CancelacionATiempo = 1))
    FROM Suscripcion s JOIN #susB b ON b.IdSuscripcion = s.IdSuscripcion
    CROSS APPLY (SELECT CASE WHEN DATEADD(MONTH, DATEDIFF(MONTH, b.FechaInicio, @hoy), b.FechaInicio) >= @hoy
                             THEN DATEDIFF(MONTH, b.FechaInicio, @hoy) ELSE DATEDIFF(MONTH, b.FechaInicio, @hoy) + 1 END AS M) m0
    CROSS APPLY (SELECT CASE WHEN m0.M < 1 THEN 1 ELSE m0.M END AS Meses) v;
    -- IdSuscripcion entra al DVH de Reserva: si se completa, la tabla se re-sella al final.
    UPDATE r SET IdSuscripcion = b.IdSuscripcion FROM Reserva r JOIN #susB b ON b.IdCliente = r.IdCliente WHERE r.IdSuscripcion IS NULL;
    DECLARE @nSus INT = @@ROWCOUNT;
    INSERT INTO #cambiosDemo VALUES ('Reserva', @nSus);

    -- Alta y renovaciones pagadas (formalizadas) de esa suscripción, si el cliente no tiene contrataciones.
    ;WITH meses AS (SELECT 0 AS k UNION ALL SELECT k + 1 FROM meses WHERE k < 36)
    INSERT INTO Contratacion (IdCliente, IdPlan, Importe, Estado, IntentosPago, MedioPago, FechaPago, FechaComprobante, IdSuscripcion,
                              FechaAlta, Cuotas, RecargoPorcentaje, ImporteTotal, Tipo, IdSuscripcionRenovada)
    SELECT b.IdCliente, b.IdPlan, p.Precio, 3 /*Formalizada*/, 0, b.Rn % 3,
           DATEADD(HOUR, 11, CAST(DATEADD(MONTH, m.k, b.FechaInicio) AS DATETIME)),
           DATEADD(HOUR, 11, CAST(DATEADD(MONTH, m.k, b.FechaInicio) AS DATETIME)),
           b.IdSuscripcion, DATEADD(HOUR, 10, CAST(DATEADD(MONTH, m.k, b.FechaInicio) AS DATETIME)), 1, 0, p.Precio,
           CASE WHEN m.k = 0 THEN 0 ELSE 1 END, CASE WHEN m.k = 0 THEN NULL ELSE b.IdSuscripcion END
    FROM #susB b
    JOIN PlanSuscripcion p ON p.IdPlan = b.IdPlan
    JOIN Suscripcion s ON s.IdSuscripcion = b.IdSuscripcion
    JOIN meses m ON DATEADD(MONTH, m.k, b.FechaInicio) < s.FechaVencimiento
    WHERE NOT EXISTS (SELECT 1 FROM Contratacion c WHERE c.IdCliente = b.IdCliente)
    OPTION (MAXRECURSION 40);
    UPDATE ct SET NumeroComprobante = 'CMP-' + RIGHT('000000' + CAST(ct.IdContratacion AS VARCHAR(10)), 6) + '-' + FORMAT(ct.FechaPago, 'yyyyMMddHHmmss')
    FROM Contratacion ct JOIN #susB b ON b.IdCliente = ct.IdCliente
    WHERE ct.FechaPago IS NOT NULL AND ct.NumeroComprobante IS NULL;

    -- Recomendaciones que apuntaban al plan eliminado -> 'Estándar' (o se quitan si ese plan de
    -- acción ya tiene una de 'Estándar'); evidencia recalculada para el período del plan de acción.
    DELETE r FROM RecomendacionPlan r
    WHERE r.Tipo = 3 AND r.IdEntidad = @demo
      AND EXISTS (SELECT 1 FROM RecomendacionPlan x WHERE x.IdPlanAccion = r.IdPlanAccion AND x.Tipo = 3 AND x.IdEntidad = @est);
    DECLARE @uPla DECIMAL(9,2) = ISNULL(TRY_CAST(REPLACE((SELECT Valor FROM Parametro WHERE Clave = 'PN03.UmbralPlanSubutil'), ',', '.') AS DECIMAL(9,2)), 25);
    UPDATE r SET IdEntidad = p.IdPlan, NombreEntidad = p.Nombre,
           Evidencia = CONCAT(N'Uso ', FORMAT(u.Pct, '0.0', 'es-AR'), N'% (umbral ', FORMAT(@uPla, '0.##', 'es-AR'), N'%): ',
                              u.Usadas, N'/', u.Permitidas, N' reservas · ', u.Subs, N' suscripción(es).')
    FROM RecomendacionPlan r
    JOIN PlanAccion pa ON pa.IdPlanAccion = r.IdPlanAccion
    JOIN PlanSuscripcion p ON p.IdPlan = @est
    CROSS APPLY (SELECT z.Subs, z.Usadas, z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, pa.PeriodoDesde, pa.PeriodoHasta) + 1) AS Permitidas,
                    CAST(CASE WHEN z.Subs * p.ReservasMensuales > 0
                              THEN ROUND(z.Usadas * 100.0 / (z.Subs * p.ReservasMensuales * (DATEDIFF(MONTH, pa.PeriodoDesde, pa.PeriodoHasta) + 1)), 1)
                              ELSE 0 END AS DECIMAL(9,1)) AS Pct
             FROM (SELECT (SELECT COUNT(*) FROM Suscripcion s2 WHERE s2.IdPlan = p.IdPlan) AS Subs,
                          (SELECT COUNT(*) FROM Reserva r2
                             JOIN Suscripcion s3 ON s3.IdSuscripcion = r2.IdSuscripcion
                             JOIN Experiencia e2 ON e2.IdExperiencia = r2.IdExperiencia
                           WHERE s3.IdPlan = p.IdPlan AND r2.Estado IN (1, 3, 4)
                             AND e2.Fecha >= pa.PeriodoDesde AND e2.Fecha < DATEADD(DAY, 1, pa.PeriodoHasta)) AS Usadas) z) u
    WHERE r.Tipo = 3 AND r.IdEntidad = @demo;

    UPDATE Cliente SET IdPlan = NULL WHERE IdPlan = @demo;
    DELETE FROM PlanSuscripcion WHERE IdPlan = @demo;

    COMMIT TRANSACTION;
    DECLARE @nCli INT = (SELECT COUNT(*) FROM #susB), @nB INT = (SELECT COUNT(*) FROM #susB WHERE IdPlan = @bas),
            @nE INT = (SELECT COUNT(*) FROM #susB WHERE IdPlan = @est), @nP INT = (SELECT COUNT(*) FROM #susB WHERE IdPlan = @pre),
            @nF INT = (SELECT COUNT(*) FROM #resB WHERE Accion = 'F'), @nD INT = (SELECT COUNT(*) FROM #resB WHERE Accion = 'D');
    PRINT CONCAT('Plan de demostración eliminado: ', @nCli, ' cliente(s) reasignado(s) (', @nB, ' Básico, ', @nE, ' Estándar, ',
                 @nP, ' Premium); reservas re-fechadas: ', @nF, ', eliminadas: ', @nD, '.');
    DROP TABLE #resB;
    DROP TABLE #susB;
END
GO

/* ================= C) Planes de acción con entidades reales ================ */
/* C0) Planes de acción de demostración: títulos sin prefijo (lista fija). */
IF EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'[DEMO] Invierno Palermo — Borrador') AND NOT EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'Invierno en Palermo')
    UPDATE PlanAccion SET Titulo = N'Invierno en Palermo' WHERE Titulo = N'[DEMO] Invierno Palermo — Borrador';
IF EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'[DEMO] Trimestre Córdoba — Aprobado') AND NOT EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'Trimestre en Córdoba')
    UPDATE PlanAccion SET Titulo = N'Trimestre en Córdoba' WHERE Titulo = N'[DEMO] Trimestre Córdoba — Aprobado';
IF EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'[DEMO] Otoño Rosario — En ejecución') AND NOT EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'Otoño en Rosario')
    UPDATE PlanAccion SET Titulo = N'Otoño en Rosario' WHERE Titulo = N'[DEMO] Otoño Rosario — En ejecución';
IF EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'[DEMO] Verano CABA — Cerrado') AND NOT EXISTS (SELECT 1 FROM PlanAccion WHERE Titulo = N'Verano en CABA')
    UPDATE PlanAccion SET Titulo = N'Verano en CABA' WHERE Titulo = N'[DEMO] Verano CABA — Cerrado';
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
/* ==================== D) Experiencias del sembrado de desarrollo ==================== *
   Las que creaba BLL/SeedDesarrollo llevaban descripción 'Dato de demostración (ExperienceHub).',
   ubicación 'Sede de prueba', nombres 'Evento Pasado N' y sufijo ' · ed. N'. Pasan a un organizador
   propio ('Agenda Porteña', criterio NO visible para identificarlas, como el dominio de mail de
   sus clientes), con descripción y ubicación reales. El sufijo de edición se unifica a ' — ed. N'
   (si choca con un nombre existente, el siguiente número libre); una experiencia del sembrado con
   el mismo nombre que otra pasa a ser una edición más.
   * ------------------------------------------------------------------------------------- */
SET NOCOUNT ON;
DECLARE @rc INT;
IF EXISTS (SELECT 1 FROM Experiencia WHERE Descripcion = N'Dato de demostración (ExperienceHub).' OR Ubicacion = N'Sede de prueba')
   AND NOT EXISTS (SELECT 1 FROM Organizador WHERE Nombre = N'Agenda Porteña')
BEGIN
    INSERT INTO Organizador (Nombre, Contacto, Telefono, Mail, Estado)
    VALUES (N'Agenda Porteña', N'Lucía Benítez', N'11-4800-2200', N'contacto@agendaportena.com.ar', 1);
    INSERT INTO #cambiosDemo VALUES ('Organizador', 1);
END
DECLARE @orgSeed INT = (SELECT IdOrganizador FROM Organizador WHERE Nombre = N'Agenda Porteña');

UPDATE Experiencia SET Nombre = N'Caminata por la Reserva Ecológica', Ubicacion = N'Costanera Sur'
WHERE Nombre = N'Evento Pasado 1' AND (Descripcion = N'Dato de demostración (ExperienceHub).' OR IdOrganizador = @orgSeed);
SET @rc = @@ROWCOUNT; IF @rc > 0 INSERT INTO #cambiosDemo VALUES ('Experiencia', @rc);
UPDATE Experiencia SET Nombre = N'Bicicleteada por la Costanera Sur', Ubicacion = N'Puerto Madero'
WHERE Nombre = N'Evento Pasado 2' AND (Descripcion = N'Dato de demostración (ExperienceHub).' OR IdOrganizador = @orgSeed);
SET @rc = @@ROWCOUNT; IF @rc > 0 INSERT INTO #cambiosDemo VALUES ('Experiencia', @rc);

DECLARE @descS TABLE (Base NVARCHAR(200), Descr NVARCHAR(500));
INSERT INTO @descS (Base, Descr) VALUES
    (N'Masterclass de Alta Cocina', N'Menú de pasos junto a un chef invitado, con técnicas de cocina de autor.'),
    (N'Taller de Vinos Naturales', N'Introducción a los vinos naturales y de baja intervención, con degustación.'),
    (N'Escape Room: La Bóveda', N'Sesenta minutos para abrir la bóveda de un antiguo banco porteño.'),
    (N'Noche de Jazz en Vivo', N'Cuarteto de jazz en un club íntimo, con mesas a la luz de las velas.'),
    (N'Tour Gastronómico Urbano', N'Recorrido por bodegones y cafés notables con degustaciones en cada parada.'),
    (N'Cata de Cafés de Especialidad', N'Cata guiada de cafés de origen con un barista.'),
    (N'Clase de Cerámica Artesanal', N'Modelado en torno y esmaltado de una pieza propia.'),
    (N'Senderismo Fotográfico', N'Caminata con consignas de fotografía urbana y de paisaje.'),
    (N'Degustación de Chocolates', N'Chocolates de origen con maridajes de té y café.'),
    (N'Taller de Coctelería', N'Clásicos de coctelería preparados junto a un bartender.'),
    (N'Ópera al Aire Libre', N'Gala lírica al aire libre con arias y duetos del repertorio clásico.'),
    (N'Experiencia Astronómica', N'Observación del cielo con telescopios y un guía astronómico.'),
    (N'Brunch Gourmet', N'Brunch de autor con productos de estación.'),
    (N'Yoga al Amanecer', N'Práctica de yoga al aire libre al salir el sol.'),
    (N'Paseo en Velero', N'Navegación por el río con instructor y merienda a bordo.'),
    (N'Clase de Pintura al Óleo', N'Técnica de óleo para principiantes, con materiales incluidos.'),
    (N'Teatro Inmersivo', N'Obra en la que el público recorre la escena junto a los actores.'),
    (N'Ruta de Cervezas Artesanales', N'Tres cervecerías artesanales con maridaje en cada parada.'),
    (N'Taller de Sushi', N'Nigiris, makis y arroz de sushi desde cero.'),
    (N'Concierto Acústico', N'Concierto acústico en formato reducido.'),
    (N'Catamarán Nocturno', N'Paseo nocturno en catamarán con vista a la ciudad iluminada.'),
    (N'Excursión de Montaña', N'Salida de trekking de día completo con guía de montaña.'),
    (N'Taller de Perfumería', N'Creación de un perfume propio guiada por un perfumista.'),
    (N'Cena a Ciegas', N'Cena de pasos servida a oscuras, guiada por aromas y texturas.'),
    (N'Carrera de Karting', N'Carrera de karting con clasificación y podio.'),
    (N'Caminata por la Reserva Ecológica', N'Caminata guiada por la Reserva Ecológica Costanera Sur, con avistaje de aves.'),
    (N'Bicicleteada por la Costanera Sur', N'Recorrido en bicicleta por la Costanera Sur y Puerto Madero.');
DECLARE @barrios TABLE (I INT, Barrio NVARCHAR(100));
INSERT INTO @barrios VALUES (0, N'Palermo'), (1, N'San Telmo'), (2, N'Recoleta'), (3, N'Belgrano'), (4, N'Núñez'), (5, N'Puerto Madero'), (6, N'Villa Crespo'), (7, N'Almagro'), (8, N'Colegiales'), (9, N'Caballito');
UPDATE e SET IdOrganizador = @orgSeed,
             Descripcion = ISNULL(d.Descr, e.Descripcion),
             Ubicacion = CASE WHEN e.Ubicacion = N'Sede de prueba'
                              THEN (SELECT Barrio FROM @barrios WHERE I = e.IdExperiencia % 10) ELSE e.Ubicacion END
FROM Experiencia e
CROSS APPLY (SELECT CASE WHEN CHARINDEX(N' · ed. ', e.Nombre) > 0 THEN LEFT(e.Nombre, CHARINDEX(N' · ed. ', e.Nombre) - 1)
                         WHEN CHARINDEX(N' — ed. ', e.Nombre) > 0 THEN LEFT(e.Nombre, CHARINDEX(N' — ed. ', e.Nombre) - 1)
                         ELSE e.Nombre END AS Base) b
LEFT JOIN @descS d ON d.Base = b.Base
WHERE e.Descripcion = N'Dato de demostración (ExperienceHub).' OR e.Ubicacion = N'Sede de prueba';
SET @rc = @@ROWCOUNT; IF @rc > 0 INSERT INTO #cambiosDemo VALUES ('Experiencia', @rc);
GO

-- Sufijo de edición ' · ed. N' -> ' — ed. N' (siguiente número libre si choca); y las del sembrado que
-- repiten el nombre exacto de otra experiencia pasan a ser una edición más.
DECLARE @orgSeed INT = (SELECT IdOrganizador FROM Organizador WHERE Nombre = N'Agenda Porteña');
DECLARE @idE INT, @base NVARCHAR(200), @num INT, @nuevo NVARCHAR(220);
DECLARE cEd CURSOR LOCAL FAST_FORWARD FOR
    SELECT IdExperiencia, LEFT(Nombre, CHARINDEX(N' · ed. ', Nombre) - 1),
           TRY_CAST(SUBSTRING(Nombre, CHARINDEX(N' · ed. ', Nombre) + 7, 10) AS INT)
    FROM Experiencia WHERE CHARINDEX(N' · ed. ', Nombre) > 0
    UNION ALL
    SELECT e.IdExperiencia, e.Nombre, 2
    FROM Experiencia e
    WHERE e.IdOrganizador = @orgSeed AND CHARINDEX(N' — ed. ', e.Nombre) = 0 AND CHARINDEX(N' · ed. ', e.Nombre) = 0
      AND EXISTS (SELECT 1 FROM Experiencia x WHERE x.Nombre = e.Nombre AND x.IdExperiencia <> e.IdExperiencia AND x.IdOrganizador <> @orgSeed)
    ORDER BY 1;
OPEN cEd;
FETCH NEXT FROM cEd INTO @idE, @base, @num;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @num = ISNULL(@num, 2);
    WHILE EXISTS (SELECT 1 FROM Experiencia WHERE Nombre = @base + N' — ed. ' + CAST(@num AS NVARCHAR(10)) AND IdExperiencia <> @idE)
        SET @num += 1;
    SET @nuevo = @base + N' — ed. ' + CAST(@num AS NVARCHAR(10));
    UPDATE Experiencia SET Nombre = @nuevo WHERE IdExperiencia = @idE AND Nombre <> @nuevo;
    IF @@ROWCOUNT > 0 INSERT INTO #cambiosDemo VALUES ('Experiencia', 1);
    FETCH NEXT FROM cEd INTO @idE, @base, @num;
END
CLOSE cEd;
DEALLOCATE cEd;

-- Recomendaciones guardadas: el nombre mostrado sigue al de la experiencia renombrada.
UPDATE r SET NombreEntidad = e.Nombre FROM RecomendacionPlan r JOIN Experiencia e ON e.IdExperiencia = r.IdEntidad
WHERE r.Tipo IN (0, 1) AND r.NombreEntidad <> e.Nombre;
PRINT 'Experiencias del sembrado: organizador propio, textos reales y ediciones unificadas.';
GO

/* ============================ E) Emails de clientes ============================ *
   - Clientes demo '...@demo.com' -> '...@mail.com' (el dominio que usan los demás).
   - Clientes del sembrado 'cliN@demo.experiencehub' -> 'nombre.apellidoN@correoweb.com.ar': el dominio
     sigue identificándolos (lo usa BLL/SeedDesarrollo), sin palabras de demo a la vista.
   Email entra al DVH de Cliente: se re-sella al final.
   * ------------------------------------------------------------------------------ */
SET NOCOUNT ON;
DECLARE @rc INT;
UPDATE c SET Email = REPLACE(c.Email, N'@demo.com', N'@mail.com')
FROM Cliente c
WHERE c.Email LIKE N'%@demo.com'
  AND NOT EXISTS (SELECT 1 FROM Cliente x WHERE x.Email = REPLACE(c.Email, N'@demo.com', N'@mail.com'));
SET @rc = @@ROWCOUNT; IF @rc > 0 INSERT INTO #cambiosDemo VALUES ('Cliente', @rc);
UPDATE c SET Email = REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(LOWER(c.Nombre), N'á', N'a'), N'é', N'e'), N'í', N'i'), N'ó', N'o'), N'ú', N'u'), N'ñ', N'n'), N'ü', N'u'), N' ', N'') + N'.' + REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(LOWER(c.Apellido), N'á', N'a'), N'é', N'e'), N'í', N'i'), N'ó', N'o'), N'ú', N'u'), N'ñ', N'n'), N'ü', N'u'), N' ', N'')
                     + SUBSTRING(c.Email, 4, CHARINDEX(N'@', c.Email) - 4) + N'@correoweb.com.ar'
FROM Cliente c
WHERE c.Email LIKE N'cli%@demo.experiencehub';
SET @rc = @@ROWCOUNT; IF @rc > 0 INSERT INTO #cambiosDemo VALUES ('Cliente', @rc);
PRINT 'Emails de clientes sin marcas de demo.';
GO

/* ---------------------------------------------------------------------------
   DVH/DVV: re-sellado autorizado de las tablas con DV que este script cambió
   (Experiencia: nombres/organizador; Organizador: nombre/mail/alta; Reserva: filas
   eliminadas o suscripción; Cliente: email).
   La app lo aplica al arrancar (mismo mecanismo que las migraciones 21/23/29).
   --------------------------------------------------------------------------- */
INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo)
SELECT DISTINCT '__Reseal:' + c.Tabla, 1, GETDATE()
FROM #cambiosDemo c
WHERE c.N > 0 AND c.Tabla IN ('Experiencia', 'Organizador', 'Reserva', 'Cliente')
  AND NOT EXISTS (SELECT 1 FROM DVVertical d WHERE d.NombreTabla = '__Reseal:' + c.Tabla);
DECLARE @nTot INT = ISNULL((SELECT SUM(N) FROM #cambiosDemo), 0);
PRINT CONCAT('Limpieza de datos de demo: ', @nTot, ' cambio(s).');
DROP TABLE #cambiosDemo;
GO
