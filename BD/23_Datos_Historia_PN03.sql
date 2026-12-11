/* ============================================================================
   23 - DATOS DE HISTORIA (12 meses) para el PN03 - Planificacion
   ----------------------------------------------------------------------------
   Agrega una historia de ~12 meses para que el TABLERO de planificacion y las
   4 reglas del motor de recomendaciones salgan con datos reales:
     - 11 experiencias PASADAS (Finalizada=3) repartidas mes a mes, variadas en
       categoria/ciudad/organizador, con ocupacion alta y baja.
     - Reservas en TODOS los estados: Asistio(3), NoAsistio(4),
       Cancelada a tiempo (CancelacionATiempo=1) y Cancelada tardia (=0).
     - Calificaciones con SESGO por organizador: 'Eventos Express' saca puntajes
       bajos y muchas inasistencias -> dispara "revisar organizador".
     - Lista de espera (>=6 Esperando) sobre una experiencia reciente -> dispara
       "lista de espera alta".
     - Experiencias de ocupacion < 40% -> dispara "ocupacion baja".

   Sin marcas de demo visibles: nombres, descripciones, ubicaciones, comentarios y
   motivos son reales. Las filas de historia se identifican por su NOMBRE (lista de
   abajo). Si la base tiene la version anterior ("[H] ...", 'Historia PN03 (demo).',
   organizador 'Eventos Dudosos'), el paso 0 las convierte a la version actual antes
   de sembrar, asi una reinstalacion no vuelve a crear las "[H]".
   IDEMPOTENTE (NOT EXISTS por nombre/reserva). Re-sella el DVH/DVV de
   Experiencia/Reserva/Organizador con el marcador __Reseal:<Tabla>.
   Ejecutar DESPUES de 12_Datos_Demo y 21_PN03_Planificacion.
   ============================================================================ */
USE ExperienceHubDB;
GO
SET NOCOUNT ON;
GO

/* 0) Version anterior de la historia -> nombres y textos reales. ------------ */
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

/* 0b) Organizador de calidad baja para el sesgo de la historia (idempotente). */
IF NOT EXISTS (SELECT 1 FROM Organizador WHERE Nombre = N'Eventos Express')
    INSERT INTO Organizador (Nombre, Contacto, Telefono, Mail)
    VALUES (N'Eventos Express', N'Romina Duarte', '11-5555-9000', 'contacto@eventosexpress.com');
GO

/* 1) Experiencias de historia (Finalizada=3), idempotentes por nombre. ------ */
DECLARE @h date = CAST(GETDATE() AS date);
;WITH perfil AS (
    SELECT * FROM (VALUES
        -- Nombre, Descripcion, Ubicacion, Cat, Ciu, Org, OffDias(neg), Cupo, Prem, Hora
        (N'Stand-up en el Club', N'Noche de stand-up con tres comediantes de la escena porteña.', N'Almagro', N'Cultural', N'CABA', N'Teatro Central', -20, 10, 0, N'19:00'),
        (N'Cata de Malbec', N'Degustación guiada de malbecs de altura con maridaje de quesos regionales.', N'Luján de Cuyo', N'Cata', N'Mendoza', N'Bodega Los Andes', -50, 20, 1, N'19:00'),
        (N'Escape histórico', N'Sala de escape ambientada en el Buenos Aires de 1810: sesenta minutos para resolver el enigma.', N'San Telmo', N'Escape Room', N'CABA', N'EscapeLab', -80, 12, 0, N'19:00'),
        (N'Trekking de otoño', N'Caminata guiada de dificultad media por las Sierras Chicas, con merienda serrana.', N'Sierras Chicas', N'Aire Libre', N'Córdoba', N'Aventura Outdoor', -110, 40, 0, N'19:00'),
        (N'Foto nocturna', N'Salida fotográfica por la costanera con técnicas de larga exposición.', N'Costanera', N'Fotografía', N'Rosario', N'Club de Arte', -140, 25, 0, N'19:00'),
        (N'Cena a ciegas – edición otoño', N'Cena de pasos servida a oscuras, guiada solo por aromas, sabores y texturas.', N'Palermo', N'Gastronomía', N'CABA', N'Eventos Express', -170, 20, 0, N'19:00'),
        (N'Taller exprés', N'Taller rápido de manualidades: en una hora te llevás tu pieza terminada.', N'Belgrano', N'Taller', N'CABA', N'Eventos Express', -200, 20, 0, N'19:00'),
        (N'Pintura libre', N'Taller abierto de pintura con modelo vivo; materiales incluidos.', N'Recoleta', N'Pintura', N'CABA', N'Club de Arte', -230, 15, 0, N'19:00'),
        (N'Teatro de verano', N'Comedia ligera en sala al aire libre, ideal para las noches de verano.', N'Parque Centenario', N'Teatro', N'CABA', N'Teatro Central', -260, 50, 0, N'19:00'),
        (N'Cocina thai', N'Clase práctica de cocina tailandesa: curry verde, pad thai y rolls frescos.', N'Villa Crespo', N'Cocina', N'CABA', N'Sabores Urbanos', -290, 18, 0, N'19:00'),
        (N'Ruta del vino', N'Recorrido por tres bodegas de Maipú con almuerzo campestre.', N'Maipú', N'Cata', N'Mendoza', N'Bodega Los Andes', -320, 24, 1, N'19:00')
    ) AS v(Nombre, Descr, Ubic, Cat, Ciu, Org, OffD, Cupo, Prem, Hora)
)
INSERT INTO Experiencia
    (Nombre, Descripcion, IdCategoria, IdCiudad, Ubicacion, Fecha, HoraInicio,
     DuracionMinutos, IdOrganizador, CupoMaximo, CupoDisponible, EdadMinima, Premium, Estado, DVH)
SELECT p.Nombre, p.Descr,
       (SELECT IdCategoria   FROM Categoria   WHERE Nombre=p.Cat),
       (SELECT IdCiudad      FROM Ciudad      WHERE Nombre=p.Ciu),
       p.Ubic, DATEADD(day, p.OffD, @h), CONVERT(time(0), p.Hora),
       120,
       (SELECT IdOrganizador FROM Organizador WHERE Nombre=p.Org),
       p.Cupo, p.Cupo, 0, p.Prem, 3 /*Finalizada*/, 0
FROM perfil p
WHERE NOT EXISTS (SELECT 1 FROM Experiencia e WHERE e.Nombre=p.Nombre)
  AND (SELECT IdCategoria FROM Categoria WHERE Nombre=p.Cat) IS NOT NULL
  AND (SELECT IdCiudad    FROM Ciudad    WHERE Nombre=p.Ciu) IS NOT NULL;
PRINT 'Historia PN03: experiencias verificadas.';
GO

/* 2) Reservas de historia (estados + cancelaciones a tiempo/tardias).
      Perfil por experiencia: nA Asistio, nI NoAsistio, nCat Cancel a tiempo,
      nCt Cancel tardia, punt = puntaje de las calificaciones de esa experiencia. */
DECLARE @emp2 INT = (SELECT TOP 1 IdEmpleado FROM Empleado WHERE Legajo='L-001');
;WITH
nums AS (SELECT 1 i UNION ALL SELECT i+1 FROM nums WHERE i < 8),
cli AS (
    SELECT c.IdCliente, s.IdSuscripcion,
           ROW_NUMBER() OVER (ORDER BY c.IdCliente) rn
    FROM Cliente c
    CROSS APPLY (SELECT TOP 1 IdSuscripcion FROM Suscripcion s2 WHERE s2.IdCliente=c.IdCliente ORDER BY s2.FechaInicio DESC) s
    WHERE c.Activo=1
),
perfilR AS (
    SELECT * FROM (VALUES
        -- Nombre, nA, nI, nCat, nCt, punt
        (N'Stand-up en el Club', 7, 1, 0, 0, 5),
        (N'Cata de Malbec', 5, 0, 1, 1, 5),
        (N'Escape histórico', 4, 1, 0, 1, 4),
        (N'Trekking de otoño', 3, 0, 0, 0, 5),
        (N'Foto nocturna', 2, 0, 1, 0, 4),
        (N'Cena a ciegas – edición otoño', 2, 4, 0, 0, 2),
        (N'Taller exprés', 2, 3, 1, 0, 2),
        (N'Pintura libre', 5, 0, 0, 1, 5),
        (N'Teatro de verano', 4, 1, 1, 1, 5),
        (N'Cocina thai', 6, 0, 0, 0, 4),
        (N'Ruta del vino', 5, 1, 1, 1, 5)
    ) AS v(Nombre, nA, nI, nCat, nCt, punt)
),
exp AS (
    SELECT e.IdExperiencia, e.Fecha, p.nA, p.nI, p.nCat, p.nCt, p.punt,
           (p.nA + p.nI + p.nCat + p.nCt) AS N
    FROM Experiencia e JOIN perfilR p ON p.Nombre = e.Nombre
    -- Solo la experiencia de historia ORIGINAL (la de menor Id con ese nombre).
    WHERE e.IdExperiencia = (SELECT MIN(x.IdExperiencia) FROM Experiencia x WHERE x.Nombre = e.Nombre)
)
INSERT INTO Reserva
    (IdCliente, IdExperiencia, IdEmpleado, Estado, FechaReserva, CantidadInvitados,
     FechaCancelacion, MotivoCancelacion, DVH, IdSuscripcion, CancelacionATiempo)
SELECT c.IdCliente, exp.IdExperiencia, @emp2,
       CASE WHEN n.i <= exp.nA THEN 3
            WHEN n.i <= exp.nA + exp.nI THEN 4
            ELSE 2 END,
       DATEADD(day, -7, CAST(exp.Fecha AS datetime)), 0,
       CASE WHEN n.i > exp.nA + exp.nI THEN DATEADD(day, -2, CAST(exp.Fecha AS datetime)) END,
       CASE WHEN n.i > exp.nA + exp.nI THEN N'El cliente no pudo asistir por un imprevisto.' END,
       0, c.IdSuscripcion,
       CASE WHEN n.i <= exp.nA + exp.nI THEN NULL
            WHEN n.i <= exp.nA + exp.nI + exp.nCat THEN 1   -- a tiempo
            ELSE 0 END                                       -- tardia
FROM exp
JOIN nums n ON n.i <= exp.N
JOIN cli  c ON c.rn = n.i
WHERE NOT EXISTS (SELECT 1 FROM Reserva r WHERE r.IdExperiencia = exp.IdExperiencia)
OPTION (MAXRECURSION 100);
PRINT 'Historia PN03: reservas verificadas.';
GO

/* 2b) Calificaciones para las reservas Asistio, con el puntaje del perfil y un
       comentario acorde al puntaje. --------------------------------------- */
;WITH perfilR AS (
    SELECT * FROM (VALUES
        (N'Stand-up en el Club',5),(N'Cata de Malbec',5),(N'Escape histórico',4),(N'Trekking de otoño',5),(N'Foto nocturna',4),(N'Cena a ciegas – edición otoño',2),(N'Taller exprés',2),(N'Pintura libre',5),(N'Teatro de verano',5),(N'Cocina thai',4),(N'Ruta del vino',5)
    ) AS v(Nombre, punt)
)
INSERT INTO Calificacion (IdReserva, IdCliente, IdExperiencia, Puntaje, Comentario, Fecha)
SELECT r.IdReserva, r.IdCliente, r.IdExperiencia, p.punt, CASE p.punt WHEN 5 THEN N'Excelente, volvería sin dudarlo.' WHEN 4 THEN N'Muy buena experiencia.' WHEN 3 THEN N'Estuvo bien, aunque esperaba más.' WHEN 2 THEN N'Desorganizado y empezó tarde.' ELSE N'Muy mala experiencia.' END,
       DATEADD(day, 1, CAST(e.Fecha AS datetime))
FROM Reserva r
JOIN Experiencia e ON e.IdExperiencia = r.IdExperiencia
JOIN perfilR p ON p.Nombre = e.Nombre
WHERE r.Estado = 3
  AND e.IdExperiencia = (SELECT MIN(x.IdExperiencia) FROM Experiencia x WHERE x.Nombre = e.Nombre)
  AND NOT EXISTS (SELECT 1 FROM Calificacion c WHERE c.IdReserva = r.IdReserva);
PRINT 'Historia PN03: calificaciones verificadas.';
GO

/* 3) Lista de espera (>=6 Esperando) sobre la experiencia reciente de alta
      ocupacion -> dispara "lista de espera alta" sin marcar ocupacion baja. */
IF EXISTS (SELECT 1 FROM Experiencia WHERE Nombre=N'Stand-up en el Club')
   AND NOT EXISTS (SELECT 1 FROM ListaEspera le JOIN Experiencia e ON e.IdExperiencia=le.IdExperiencia
                   WHERE e.IdExperiencia = (SELECT MIN(IdExperiencia) FROM Experiencia WHERE Nombre=N'Stand-up en el Club'))
BEGIN
    DECLARE @idExp INT = (SELECT MIN(IdExperiencia) FROM Experiencia WHERE Nombre=N'Stand-up en el Club');
    ;WITH cli AS (
        SELECT c.IdCliente, ROW_NUMBER() OVER (ORDER BY c.IdCliente) rn
        FROM Cliente c WHERE c.Activo=1
    )
    INSERT INTO ListaEspera (IdExperiencia, IdCliente, Posicion, FechaIngreso, Estado, FechaOferta, MotivoRetiro)
    SELECT @idExp, c.IdCliente, c.rn, DATEADD(day, -15, GETDATE()), 0 /*Esperando*/, NULL, NULL
    FROM cli c WHERE c.rn BETWEEN 1 AND 6;
    PRINT 'Historia PN03: lista de espera cargada (6 en espera).';
END
GO

/* 4) Recalcular cupo disponible de las experiencias de historia segun reservas. */
UPDATE e SET CupoDisponible =
    CASE WHEN e.CupoMaximo - ISNULL(r.Usados,0) < 0 THEN 0 ELSE e.CupoMaximo - ISNULL(r.Usados,0) END
FROM Experiencia e
LEFT JOIN (SELECT IdExperiencia, SUM(1 + CantidadInvitados) Usados FROM Reserva WHERE Estado IN (0,1,3,4) GROUP BY IdExperiencia) r
    ON r.IdExperiencia = e.IdExperiencia
WHERE e.Nombre IN (N'Stand-up en el Club', N'Cata de Malbec', N'Escape histórico', N'Trekking de otoño', N'Foto nocturna', N'Cena a ciegas – edición otoño', N'Taller exprés', N'Pintura libre', N'Teatro de verano', N'Cocina thai', N'Ruta del vino');
GO

/* 5) Re-sellado del DV de las tablas tocadas (la app recalcula el DVH al arrancar). */
UPDATE Experiencia SET DVH = 0;
UPDATE Reserva     SET DVH = 0;
UPDATE Organizador SET DVH = 0;
DELETE FROM DVVertical WHERE NombreTabla IN ('Experiencia','Reserva','Organizador');
INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo)
SELECT v.T, 1, GETDATE() FROM (VALUES ('__Reseal:Experiencia'),('__Reseal:Reserva'),('__Reseal:Organizador')) v(T)
WHERE NOT EXISTS (SELECT 1 FROM DVVertical d WHERE d.NombreTabla = v.T);
GO

PRINT 'Historia PN03 cargada (experiencias, reservas, calificaciones, lista de espera).';
GO
