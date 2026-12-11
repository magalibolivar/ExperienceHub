/* ============================================================================
   32 - Eliminar columnas LEGACY heredadas de WardrobeFlow
   ----------------------------------------------------------------------------
   - PlanSuscripcion.LimitePrendas  (reemplazada por ReservasMensuales en el 05)
   - Cliente.MetodoPago              (el método de pago vive en Contratacion.MedioPago)
   Si existen, se eliminan junto con sus DEFAULT, CHECK e índices. Ningún código ni
   script posterior las usa (DAL.Cliente ya no las inserta; 01/02/12/19/29 tampoco).
   DVH/DVV: ninguna de las dos entra al cálculo (Cliente usa Nombre, Apellido, DNI,
   Email e IdCiudad; PlanSuscripcion no tiene DV), así que no hace falta re-sellar.
   IDEMPOTENTE. Embebido también en la migración post-restauración (DAL.Migracion).
   ============================================================================ */
SET NOCOUNT ON;
GO
DECLARE @cols TABLE (Tabla SYSNAME, Columna SYSNAME);
INSERT INTO @cols VALUES (N'PlanSuscripcion', N'LimitePrendas'), (N'Cliente', N'MetodoPago');

DECLARE @t SYSNAME, @c SYSNAME, @sql NVARCHAR(MAX);
DECLARE cCols CURSOR LOCAL FAST_FORWARD FOR SELECT Tabla, Columna FROM @cols;
OPEN cCols;
FETCH NEXT FROM cCols INTO @t, @c;
WHILE @@FETCH_STATUS = 0
BEGIN
    IF COL_LENGTH(@t, @c) IS NOT NULL
    BEGIN
        SET @sql = N'';
        -- DEFAULT de la columna
        SELECT @sql += N'ALTER TABLE ' + QUOTENAME(@t) + N' DROP CONSTRAINT ' + QUOTENAME(dc.name) + N'; '
        FROM sys.default_constraints dc
        JOIN sys.columns col ON col.object_id = dc.parent_object_id AND col.column_id = dc.parent_column_id
        WHERE dc.parent_object_id = OBJECT_ID(@t) AND col.name = @c;
        -- CHECK de columna
        SELECT @sql += N'ALTER TABLE ' + QUOTENAME(@t) + N' DROP CONSTRAINT ' + QUOTENAME(cc.name) + N'; '
        FROM sys.check_constraints cc
        JOIN sys.columns col ON col.object_id = cc.parent_object_id AND col.column_id = cc.parent_column_id
        WHERE cc.parent_object_id = OBJECT_ID(@t) AND col.name = @c;
        -- Índices que la incluyan (no PK)
        SELECT @sql += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON ' + QUOTENAME(@t) + N'; '
        FROM sys.indexes i
        WHERE i.object_id = OBJECT_ID(@t) AND i.is_primary_key = 0 AND i.name IS NOT NULL
          AND EXISTS (SELECT 1 FROM sys.index_columns ic JOIN sys.columns col ON col.object_id = ic.object_id AND col.column_id = ic.column_id
                      WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id AND col.name = @c);
        SET @sql += N'ALTER TABLE ' + QUOTENAME(@t) + N' DROP COLUMN ' + QUOTENAME(@c) + N';';
        EXEC sp_executesql @sql;
        PRINT CONCAT('Columna legacy eliminada: ', @t, '.', @c);
    END
    FETCH NEXT FROM cCols INTO @t, @c;
END
CLOSE cCols;
DEALLOCATE cCols;
GO
