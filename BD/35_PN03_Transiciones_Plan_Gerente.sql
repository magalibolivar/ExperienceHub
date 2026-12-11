/* ============================================================================
   35 - PN03: transiciones del plan de acción a cargo del Gerente de Operaciones
   ----------------------------------------------------------------------------
   CU03-GER: el Gerente aprueba el plan, lo pone en ejecución y lo cierra. El
   Coordinador de Experiencias solo ejecuta las recomendaciones aprobadas (CU04-CO).
   - mnuPlanAccionAprobar: aprobar, poner en ejecución y cerrar el plan (Gerente).
   - mnuPlanAccionEjecutar: ejecutar las recomendaciones aprobadas (Coordinador).
   - El Gerente tiene mnuPlanAccionAprobar; el Coordinador no.
   IDEMPOTENTE. Embebido también en la migración post-restauración (DAL.Migracion).
   ============================================================================ */
SET NOCOUNT ON;
GO
UPDATE Permiso SET Nombre = N'Planificación - Aprobar, poner en ejecución y cerrar plan'
WHERE NombreMenu = N'mnuPlanAccionAprobar'
  AND Nombre <> N'Planificación - Aprobar, poner en ejecución y cerrar plan';

UPDATE Permiso SET Nombre = N'Planificación - Ejecutar recomendaciones aprobadas'
WHERE NombreMenu = N'mnuPlanAccionEjecutar'
  AND Nombre <> N'Planificación - Ejecutar recomendaciones aprobadas';
GO
DECLARE @aprobar  INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE NombreMenu = N'mnuPlanAccionAprobar' ORDER BY IdPermiso);
DECLARE @rolGer   INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Gerente de Operaciones'      AND EsRol = 1 ORDER BY IdPermiso);
DECLARE @rolCoord INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Coordinador de Experiencias' AND EsRol = 1 ORDER BY IdPermiso);

IF @aprobar IS NOT NULL AND @rolGer IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre = @rolGer AND IdHijo = @aprobar)
    INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@rolGer, @aprobar);

IF @aprobar IS NOT NULL AND @rolCoord IS NOT NULL
    DELETE FROM PermisoRelacion WHERE IdPadre = @rolCoord AND IdHijo = @aprobar;
GO
PRINT 'PN03: transiciones del plan de acción asignadas al Gerente de Operaciones (CU03-GER).';
GO
