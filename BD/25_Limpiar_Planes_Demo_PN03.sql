/* ============================================================================
   25 - PN03: LIMPIEZA SELECTIVA de los planes de accion de demostracion
   ----------------------------------------------------------------------------
   Borra UNICAMENTE los planes sembrados por 24_Planes_Demo_PN03.sql, es decir los
   de la LISTA FIJA de titulos de demostracion (los actuales y los viejos '[DEMO] ...'),
   junto con sus recomendaciones y
   snapshots. NO toca ningun plan real creado desde la aplicacion.

   ⚠ NO ES AUTOMATICO: este script existe para ejecutarse MANUALMENTE y con
   autorizacion. Primero MOSTRA lo que se afectaria (bloque de diagnostico) y, solo
   si estas de acuerdo, descomenta el bloque de borrado.

   Idempotente y acotado por esa lista fija de titulos → no puede afectar planes
   operativos (que nunca llevan ese prefijo). No modifica esquema.
   ============================================================================ */
SET NOCOUNT ON;
GO

-- 1) DIAGNOSTICO: que registros se afectarian (solo lectura). -------------------
PRINT '=== Planes de demostracion que se eliminarian ===';
SELECT IdPlanAccion, Titulo, Estado FROM PlanAccion WHERE Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado') ORDER BY IdPlanAccion;
SELECT
    (SELECT COUNT(*) FROM PlanAccion WHERE Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado')) AS PlanesDemo,
    (SELECT COUNT(*) FROM RecomendacionPlan r JOIN PlanAccion p ON p.IdPlanAccion=r.IdPlanAccion WHERE p.Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado')) AS RecsDemo,
    (SELECT COUNT(*) FROM KpiSnapshot k JOIN PlanAccion p ON p.IdPlanAccion=k.IdPlanAccion WHERE p.Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado')) AS SnapsDemo,
    (SELECT COUNT(*) FROM PlanAccion WHERE Titulo NOT IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado')) AS PlanesReales_SE_CONSERVAN;
GO

-- 2) BORRADO (DESCOMENTAR SOLO TRAS AUTORIZACION). -----------------------------
-- BEGIN TRANSACTION;
--     DELETE ks FROM KpiSnapshot ks JOIN PlanAccion p ON p.IdPlanAccion=ks.IdPlanAccion WHERE p.Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado');
--     DELETE rp FROM RecomendacionPlan rp JOIN PlanAccion p ON p.IdPlanAccion=rp.IdPlanAccion WHERE p.Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado');
--     DELETE FROM PlanAccion WHERE Titulo IN (N'Invierno en Palermo', N'Trimestre en Córdoba', N'Otoño en Rosario', N'Verano en CABA', N'[DEMO] Invierno Palermo — Borrador', N'[DEMO] Trimestre Córdoba — Aprobado', N'[DEMO] Otoño Rosario — En ejecución', N'[DEMO] Verano CABA — Cerrado');
-- COMMIT;   -- revisá los conteos antes de confirmar; si algo no cuadra, ROLLBACK;
-- PRINT 'Planes de demostracion eliminados. Los planes reales quedaron intactos.';
GO
