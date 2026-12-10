/* ============================================================================
   30 - Permisos: fusionar PATENTES DUPLICADAS (mismo NombreMenu)
   ----------------------------------------------------------------------------
   Problema: el seed inicial (01) vuelve a insertar las patentes heredadas de
   WardrobeFlow (mnuPrendas, mnuPedidosVenta, mnuStockEditar...) cuando su
   NombreMenu no existe, y el 05 las RENOMBRA a las de ExperienceHub
   (mnuExperiencias, mnuReservas...). Después de la primera corrida el nombre
   viejo ya no existe, así que cada vez que se volvía a correr el script
   consolidado sobre una base existente quedaba OTRA copia de "Ver Experiencias",
   "Ver Reservas", etc., colgada de los mismos roles: el árbol de Perfiles y
   permisos mostraba patentes repetidas (Agente, Coordinador, Administrador).

   Qué hace (por cada NombreMenu con más de una patente):
     - conserva la de MENOR Id (la original);
     - le pasa todas las asignaciones de las copias (PermisoRelacion como hijo y
       como padre, RolPermiso y ControlMapeado), sin duplicar filas;
     - borra las copias.
   No cambia el esquema. No toca familias ni roles. Permiso/PermisoRelacion no
   llevan DVH. IDEMPOTENTE: si no hay duplicados no hace nada. Va anexado al
   FINAL del instalador consolidado, así cualquier reinstalación termina limpia.
   La app cachea el catálogo de permisos al iniciar: reiniciarla después de correrlo.
   ============================================================================ */
SET NOCOUNT ON;
SET XACT_ABORT ON;
GO
IF OBJECT_ID('tempdb..#dupPat') IS NOT NULL DROP TABLE #dupPat;

SELECT p.IdPermiso AS IdCopia, k.IdOriginal
INTO #dupPat
FROM Permiso p
JOIN (SELECT NombreMenu, MIN(IdPermiso) AS IdOriginal
      FROM Permiso
      WHERE ISNULL(EsFamilia, 0) = 0 AND ISNULL(EsRol, 0) = 0 AND NombreMenu IS NOT NULL
      GROUP BY NombreMenu
      HAVING COUNT(*) > 1) k
  ON k.NombreMenu = p.NombreMenu AND p.IdPermiso <> k.IdOriginal
WHERE ISNULL(p.EsFamilia, 0) = 0 AND ISNULL(p.EsRol, 0) = 0;

IF NOT EXISTS (SELECT 1 FROM #dupPat)
    PRINT 'Permisos: no hay patentes duplicadas (sin cambios).';
ELSE
BEGIN
    DECLARE @n INT = (SELECT COUNT(*) FROM #dupPat);
    BEGIN TRANSACTION;

    -- Asignaciones donde la copia es HIJA (rol/familia -> patente): pasan a la original.
    INSERT INTO PermisoRelacion (IdPadre, IdHijo)
    SELECT DISTINCT pr.IdPadre, d.IdOriginal
    FROM PermisoRelacion pr JOIN #dupPat d ON d.IdCopia = pr.IdHijo
    WHERE pr.IdPadre <> d.IdOriginal
      AND NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = pr.IdPadre AND x.IdHijo = d.IdOriginal);

    -- (Defensivo) relaciones donde la copia fuera PADRE.
    INSERT INTO PermisoRelacion (IdPadre, IdHijo)
    SELECT DISTINCT d.IdOriginal, pr.IdHijo
    FROM PermisoRelacion pr JOIN #dupPat d ON d.IdCopia = pr.IdPadre
    WHERE pr.IdHijo <> d.IdOriginal
      AND NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = d.IdOriginal AND x.IdHijo = pr.IdHijo);

    DELETE FROM PermisoRelacion
    WHERE IdHijo IN (SELECT IdCopia FROM #dupPat) OR IdPadre IN (SELECT IdCopia FROM #dupPat);

    -- Tabla heredada RolPermiso (rol por nombre -> patente).
    IF OBJECT_ID('RolPermiso', 'U') IS NOT NULL
    BEGIN
        INSERT INTO RolPermiso (Rol, IdPermiso)
        SELECT DISTINCT rp.Rol, d.IdOriginal
        FROM RolPermiso rp JOIN #dupPat d ON d.IdCopia = rp.IdPermiso
        WHERE NOT EXISTS (SELECT 1 FROM RolPermiso x WHERE x.Rol = rp.Rol AND x.IdPermiso = d.IdOriginal);
        DELETE FROM RolPermiso WHERE IdPermiso IN (SELECT IdCopia FROM #dupPat);
    END

    -- Controles de la GUI mapeados a una copia: se apuntan a la original.
    IF OBJECT_ID('ControlMapeado', 'U') IS NOT NULL
        UPDATE cm SET IdPermiso = d.IdOriginal
        FROM ControlMapeado cm JOIN #dupPat d ON d.IdCopia = cm.IdPermiso;

    DELETE FROM Permiso WHERE IdPermiso IN (SELECT IdCopia FROM #dupPat);

    COMMIT TRANSACTION;
    PRINT CONCAT('Permisos: ', @n, ' patente(s) duplicada(s) fusionada(s) con su original.');
END

DROP TABLE #dupPat;
GO
