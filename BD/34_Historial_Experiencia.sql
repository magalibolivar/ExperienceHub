/* ============================================================================
   34 - Control de cambios por TRIGGER sobre Experiencia
   ----------------------------------------------------------------------------
   - Tabla ExperienciaHistorial: una fila por cambio, con operación, fecha, usuario y
     los valores ANTERIORES y NUEVOS de las columnas relevantes (Nombre, Fecha, Hora,
     Duración, Cupo máximo, Edad mínima, Premium, Estado, Organizador, Ubicación).
   - Trigger TR_Experiencia_Historial AFTER UPDATE, DELETE:
       UPDATE -> solo si cambió alguna columna relevante (no registra CupoDisponible
                 ni DVH: varían con cada reserva y cada re-sellado).
       DELETE -> los valores que tenía la experiencia.
     Usuario = SESSION_CONTEXT('usuario') (lo publica DAL.Acceso con el usuario de la
     app); si no hay, el login de SQL (scripts, instalador).
   - Sin FK a Experiencia: el historial sobrevive al borrado de la experiencia.
   La pantalla Experiencias lo muestra (botón "Historial de cambios", solo lectura).
   IDEMPOTENTE. Embebido también en la migración post-restauración (DAL.Migracion).
   ============================================================================ */
SET NOCOUNT ON;
GO
IF OBJECT_ID(N'ExperienciaHistorial', N'U') IS NULL
BEGIN
    CREATE TABLE ExperienciaHistorial (
        IdHistorial           INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ExperienciaHistorial PRIMARY KEY,
        IdExperiencia         INT            NOT NULL,
        Operacion             NVARCHAR(10)   NOT NULL,   -- UPDATE / DELETE
        Fecha                 DATETIME       NOT NULL CONSTRAINT DF_ExperienciaHistorial_Fecha DEFAULT (GETDATE()),
        Usuario               NVARCHAR(128)  NULL,
        NombreAnterior        NVARCHAR(150)  NULL, NombreNuevo        NVARCHAR(150) NULL,
        FechaAnterior         DATE           NULL, FechaNueva         DATE          NULL,
        HoraAnterior          TIME(0)        NULL, HoraNueva          TIME(0)       NULL,
        DuracionAnterior      INT            NULL, DuracionNueva      INT           NULL,
        CupoMaximoAnterior    INT            NULL, CupoMaximoNuevo    INT           NULL,
        EdadMinimaAnterior    INT            NULL, EdadMinimaNueva    INT           NULL,
        PremiumAnterior       BIT            NULL, PremiumNuevo       BIT           NULL,
        EstadoAnterior        INT            NULL, EstadoNuevo        INT           NULL,
        IdOrganizadorAnterior INT            NULL, IdOrganizadorNuevo INT           NULL,
        UbicacionAnterior     NVARCHAR(250)  NULL, UbicacionNueva     NVARCHAR(250) NULL
    );
    CREATE INDEX IX_ExperienciaHistorial_Experiencia ON ExperienciaHistorial (IdExperiencia, Fecha DESC);
    PRINT 'Tabla ExperienciaHistorial creada.';
END
GO
CREATE OR ALTER TRIGGER dbo.TR_Experiencia_Historial
ON dbo.Experiencia
AFTER UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM deleted) RETURN;
    DECLARE @usuario NVARCHAR(128) = ISNULL(CAST(SESSION_CONTEXT(N'usuario') AS NVARCHAR(128)), SUSER_SNAME());

    -- UPDATE: solo las filas en las que cambió alguna columna relevante (comparación sin
    -- problemas con NULL vía EXCEPT).
    INSERT INTO dbo.ExperienciaHistorial (IdExperiencia, Operacion, Fecha, Usuario, NombreAnterior, NombreNuevo, FechaAnterior, FechaNueva, HoraAnterior, HoraNueva, DuracionAnterior, DuracionNueva, CupoMaximoAnterior, CupoMaximoNuevo, EdadMinimaAnterior, EdadMinimaNueva, PremiumAnterior, PremiumNuevo, EstadoAnterior, EstadoNuevo, IdOrganizadorAnterior, IdOrganizadorNuevo, UbicacionAnterior, UbicacionNueva)
    SELECT i.IdExperiencia, N'UPDATE', GETDATE(), @usuario, d.Nombre, i.Nombre, d.Fecha, i.Fecha, d.HoraInicio, i.HoraInicio, d.DuracionMinutos, i.DuracionMinutos, d.CupoMaximo, i.CupoMaximo, d.EdadMinima, i.EdadMinima, d.Premium, i.Premium, d.Estado, i.Estado, d.IdOrganizador, i.IdOrganizador, d.Ubicacion, i.Ubicacion
    FROM inserted i
    JOIN deleted d ON d.IdExperiencia = i.IdExperiencia
    WHERE EXISTS (SELECT d.Nombre, d.Fecha, d.HoraInicio, d.DuracionMinutos, d.CupoMaximo, d.EdadMinima, d.Premium, d.Estado, d.IdOrganizador, d.Ubicacion
                  EXCEPT
                  SELECT i.Nombre, i.Fecha, i.HoraInicio, i.DuracionMinutos, i.CupoMaximo, i.EdadMinima, i.Premium, i.Estado, i.IdOrganizador, i.Ubicacion);

    -- DELETE: los valores que tenía la experiencia.
    IF NOT EXISTS (SELECT 1 FROM inserted)
        INSERT INTO dbo.ExperienciaHistorial (IdExperiencia, Operacion, Fecha, Usuario, NombreAnterior, NombreNuevo, FechaAnterior, FechaNueva, HoraAnterior, HoraNueva, DuracionAnterior, DuracionNueva, CupoMaximoAnterior, CupoMaximoNuevo, EdadMinimaAnterior, EdadMinimaNueva, PremiumAnterior, PremiumNuevo, EstadoAnterior, EstadoNuevo, IdOrganizadorAnterior, IdOrganizadorNuevo, UbicacionAnterior, UbicacionNueva)
        SELECT d.IdExperiencia, N'DELETE', GETDATE(), @usuario, d.Nombre, NULL, d.Fecha, NULL, d.HoraInicio, NULL, d.DuracionMinutos, NULL, d.CupoMaximo, NULL, d.EdadMinima, NULL, d.Premium, NULL, d.Estado, NULL, d.IdOrganizador, NULL, d.Ubicacion, NULL
        FROM deleted d;
END
GO
PRINT 'Control de cambios de Experiencia (tabla + trigger) verificado.';
GO
