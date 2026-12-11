/* ============================================================================
   33 - A03: patente "Exportar Clientes (XML)" + mapeo del botón
   ----------------------------------------------------------------------------
   - Patente mnuClientesExportar (hoja del Composite).
   - Se concede a los roles/familias que hoy ven Clientes DIRECTAMENTE (mismo criterio
     "grandfather" que las patentes de edición): Administrador y Agente de Reservas.
   - ControlMapeado Clientes.btnExportarXml -> la oculta a quien no tenga la patente
     (la BLL además la exige al exportar).
   IDEMPOTENTE. Embebido también en la migración post-restauración (DAL.Migracion).
   ============================================================================ */
SET NOCOUNT ON;
GO
IF NOT EXISTS (SELECT 1 FROM Permiso WHERE NombreMenu = N'mnuClientesExportar')
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Exportar Clientes (XML)', N'mnuClientesExportar', N'Acción', 1, 0, 0);

INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT DISTINCT r.IdPadre, e.IdPermiso
FROM PermisoRelacion r
JOIN Permiso v ON v.IdPermiso = r.IdHijo AND v.NombreMenu = N'mnuClientes'
JOIN Permiso e ON e.NombreMenu = N'mnuClientesExportar' AND ISNULL(e.EsFamilia, 0) = 0 AND ISNULL(e.EsRol, 0) = 0
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = r.IdPadre AND x.IdHijo = e.IdPermiso);

INSERT INTO ControlMapeado (IdPermiso, Formulario, NombreControl)
SELECT p.IdPermiso, N'Clientes', N'btnExportarXml'
FROM Permiso p
WHERE p.NombreMenu = N'mnuClientesExportar' AND ISNULL(p.EsFamilia, 0) = 0 AND ISNULL(p.EsRol, 0) = 0
  AND NOT EXISTS (SELECT 1 FROM ControlMapeado x WHERE x.Formulario = N'Clientes' AND x.NombreControl = N'btnExportarXml');
PRINT 'A03: patente Exportar Clientes (XML) y mapeo del botón verificados.';
GO
