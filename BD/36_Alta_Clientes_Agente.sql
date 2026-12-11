/* ============================================================================
   36 - Alta de clientes para el Agente de Reservas
   ----------------------------------------------------------------------------
   El Agente de Reservas veía Clientes (mnuClientes) pero no podía darlos de alta:
   BLL.Cliente exige la patente de edición mnuClientesEditar. Se le asigna.
   Si la patente no existe (base sin 03_Permisos_Granulares), se crea.
   IDEMPOTENTE. Embebido también en la migración post-restauración (DAL.Migracion).
   ============================================================================ */
SET NOCOUNT ON;
GO
IF NOT EXISTS (SELECT 1 FROM Permiso WHERE NombreMenu = N'mnuClientesEditar')
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Configurar Clientes', N'mnuClientesEditar', N'Acción', 1, 0, 0);
GO
DECLARE @editar INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE NombreMenu = N'mnuClientesEditar' ORDER BY IdPermiso);
DECLARE @agente INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Agente de Reservas' AND EsRol = 1 ORDER BY IdPermiso);

IF @editar IS NOT NULL AND @agente IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre = @agente AND IdHijo = @editar)
    INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@agente, @editar);
GO
PRINT 'Agente de Reservas: alta de clientes habilitada (mnuClientesEditar).';
GO
