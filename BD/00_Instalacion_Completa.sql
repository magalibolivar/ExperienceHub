-- =====================================================================
-- ExperienceHub - Script UNICO de instalacion de base de datos (A01)
--
-- Crea la base ExperienceHubDB completa (esquema + datos iniciales) de
-- una sola pasada, para que el instalador (Instalador\DbInstaller.exe,
-- cliente SQL embebido ADO.NET) la ejecute sin depender de sqlcmd ni de
-- herramientas externas.
--
-- Es la CONCATENACION, en el orden probado 01 -> 09, de los scripts
-- modulares de BD/ (se omiten el 04 de diagnostico/limpieza y los
-- limpiar_/corregir_ que son correcciones puntuales, no parte de una
-- instalacion limpia). Todos los modulos son idempotentes (IF NOT EXISTS
-- / WHERE NOT EXISTS), asi que re-ejecutarlo es seguro.
--
-- Datos iniciales que deja listos para el primer login:
--   - Usuario 'admin' (clave hasheada PBKDF2; ver Credenciales_Iniciales.txt)
--   - Usuario 'caja' con rol Caja (demo de la separacion Venta/Caja, PN01)
--   - Roles/patentes y relaciones de permisos (Composite), ya depurados
--   - Planes de suscripcion
--   - Idiomas y traducciones base
-- Las Experiencias NO se siembran: se cargan desde la app (modulo Experiencias).
--
-- Codificacion: UTF-8 sin BOM. El DbInstaller lo lee como UTF-8.
-- NO editar a mano: regenerar concatenando los modulos de BD/ si cambian.
-- =====================================================================
GO

-- ===================================================================
-- MODULO: 01_Crear_BaseDeDatos.sql
-- ===================================================================
-- ============================================================
-- ExperienceHub — 01. CREAR BASE DE DATOS DE CERO
-- ------------------------------------------------------------
-- Crea la base ExperienceHubDB completa: estructura + datos
-- semilla (permisos, roles, usuarios, idiomas) + árbol Composite.
-- Idempotente: se puede re-ejecutar sin romper datos existentes.
--
-- Usuarios semilla (ver Contraseñas.txt):
--   admin/administrador1!   supervisor/supervisor1!
--   vendedor/vendedor1!     stock/controladorstock1!   operador/operador1!
--
-- Para ACTUALIZAR una BD ya existente, usar: 02_Actualizar_BaseDeDatos.sql
--
-- Orden: 1) crear BD  2) tablas  3) seeds  4) migración Composite  5) datos demo
--
-- NOTA DE CODIFICACIÓN: este archivo es UTF-8 y contiene acentos (Básico, Lucía…).
--   • En SSMS se ejecuta sin problemas.
--   • Con sqlcmd usar el codepage UTF-8:  sqlcmd -S .\SQLEXPRESS -E -f 65001 -i 01_Crear_BaseDeDatos.sql
-- ============================================================

IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = 'ExperienceHubDB')
BEGIN
    CREATE DATABASE ExperienceHubDB;
    PRINT 'Base de datos ExperienceHubDB creada.';
END
ELSE
    PRINT 'Base de datos ExperienceHubDB ya existe — se actualiza su contenido.';
GO

USE ExperienceHubDB;
GO

-- ============================================================
-- TABLAS BASE
-- ============================================================

-- Usuario
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Usuario')
BEGIN
    CREATE TABLE Usuario (
        IdUsuario        INT           IDENTITY(1,1) PRIMARY KEY,
        Username         NVARCHAR(100) NOT NULL,
        Clave            NVARCHAR(500) NOT NULL,
        Rol              NVARCHAR(100) NULL,
        Perfil           NVARCHAR(100) NULL,
        Estado           BIT           NOT NULL DEFAULT 1,
        IntentosFallidos INT           NOT NULL DEFAULT 0,
        DVH              INT           NULL,
        IdIdioma         VARCHAR(5)    NULL,
        Activo           BIT           NOT NULL DEFAULT 1,   -- RF-10: 1=activo, 0=archivado (baja lógica)
        FechaBaja        DATETIME      NULL,                 -- RF-10: fecha de archivado (para purga >1 año)
        CantidadBloqueos INT           NOT NULL DEFAULT 0,   -- Bloqueo progresivo: nº de bloqueos (define duración)
        FechaBloqueo     DATETIME      NULL,                 -- Bloqueo progresivo: instante del último bloqueo
        RequiereCambioClave BIT        NOT NULL DEFAULT 0,   -- 1 = clave temporal/generada pendiente de cambio
        Nombre           NVARCHAR(100) NULL,                 -- ABM: datos administrativos NO sensibles
        Apellido         NVARCHAR(100) NULL,
        FechaNacimiento  DATE          NULL,
        Email            NVARCHAR(200) NULL,
        CONSTRAINT UQ_Usuario_Username UNIQUE (Username)
    );
    PRINT 'Tabla Usuario creada.';
END
ELSE
    PRINT 'Tabla Usuario ya existe — sin cambios.';
GO

-- DVVertical (T07 Dígitos Verificadores)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'DVVertical')
BEGIN
    CREATE TABLE DVVertical (
        Id           INT          IDENTITY(1,1) PRIMARY KEY,
        NombreTabla  VARCHAR(100) NOT NULL,
        DVV          INT          NOT NULL,
        FechaCalculo DATETIME     NOT NULL DEFAULT GETDATE(),
        CONSTRAINT UQ_DVVertical_Tabla UNIQUE (NombreTabla)
    );
    PRINT 'Tabla DVVertical creada.';
END
ELSE
    PRINT 'Tabla DVVertical ya existe — sin cambios.';
GO

-- PlanSuscripcion
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PlanSuscripcion')
BEGIN
    CREATE TABLE PlanSuscripcion (
        IdPlan        INT            IDENTITY(1,1) PRIMARY KEY,
        Nombre        NVARCHAR(100)  NOT NULL,
        Precio        DECIMAL(10, 2) NOT NULL DEFAULT 0,
        Estado        BIT            NOT NULL DEFAULT 1
    );
    PRINT 'Tabla PlanSuscripcion creada.';
END
ELSE
    PRINT 'Tabla PlanSuscripcion ya existe — sin cambios.';
GO

-- Permiso (T04 Composite — EsFamilia discrimina Familia vs Patente)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Permiso')
BEGIN
    CREATE TABLE Permiso (
        IdPermiso       INT           IDENTITY(1,1) PRIMARY KEY,
        Nombre          NVARCHAR(100) NOT NULL,
        NombreMenu      NVARCHAR(100) NULL,
        TipoComponente  NVARCHAR(100) NULL,
        Estado          BIT           NOT NULL DEFAULT 1,
        EsFamilia       BIT           NOT NULL DEFAULT 0,
        EsRol           BIT           NOT NULL DEFAULT 0
    );
    PRINT 'Tabla Permiso creada.';
END
ELSE
BEGIN
    -- Si ya existe, asegurar que EsFamilia esté presente (migración v6.0)
    IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_NAME = 'Permiso' AND COLUMN_NAME = 'EsFamilia')
    BEGIN
        ALTER TABLE Permiso ADD EsFamilia BIT NOT NULL DEFAULT 0;
        PRINT 'Columna EsFamilia agregada a Permiso (migración).';
    END
    -- EsRol: marca los nodos-rol del Composite (migración v7.0 — T04)
    IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_NAME = 'Permiso' AND COLUMN_NAME = 'EsRol')
    BEGIN
        ALTER TABLE Permiso ADD EsRol BIT NOT NULL DEFAULT 0;
        PRINT 'Columna EsRol agregada a Permiso (migración).';
    END
END
GO

-- Idioma (T05 Multiidioma)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Idioma')
BEGIN
    CREATE TABLE Idioma (
        IdIdioma  INT IDENTITY(1,1) PRIMARY KEY,
        Codigo    VARCHAR(5)    NOT NULL,
        Nombre    NVARCHAR(50)  NOT NULL,
        Activo    BIT           NOT NULL DEFAULT 1,
        EsDefault BIT           NOT NULL DEFAULT 0,
        CONSTRAINT UQ_Idioma_Codigo UNIQUE (Codigo)
    );
    PRINT 'Tabla Idioma creada.';
END
ELSE
    PRINT 'Tabla Idioma ya existe — sin cambios.';
GO

-- Control (claves de traducción — T05)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Control')
BEGIN
    CREATE TABLE Control (
        IdControl  INT IDENTITY(1,1) PRIMARY KEY,
        Clave      VARCHAR(100) NOT NULL,
        Formulario VARCHAR(50)  NOT NULL DEFAULT 'General',
        CONSTRAINT UQ_Control_Clave UNIQUE (Clave)
    );
    PRINT 'Tabla Control creada.';
END
ELSE
    PRINT 'Tabla Control ya existe — sin cambios.';
GO

-- ============================================================
-- TABLAS CON FK
-- ============================================================

-- Bitacora (sistema — refs Usuario)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Bitacora')
BEGIN
    CREATE TABLE Bitacora (
        Id         INT            IDENTITY(1,1) PRIMARY KEY,
        fecha      DATETIME       NOT NULL DEFAULT GETDATE(),
        usuario    INT            NULL REFERENCES Usuario(IdUsuario),
        modulo     NVARCHAR(100)  NULL,
        actividad  NVARCHAR(200)  NULL,
        detalle    NVARCHAR(1000) NULL,
        criticidad INT            NOT NULL DEFAULT 0,
        ip         NVARCHAR(50)   NULL
    );
    PRINT 'Tabla Bitacora creada.';
END
ELSE
    PRINT 'Tabla Bitacora ya existe — sin cambios.';
GO

-- Empleado (refs Usuario — FK nullable: empleado puede no tener usuario del sistema)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Empleado')
BEGIN
    CREATE TABLE Empleado (
        IdEmpleado   INT           IDENTITY(1,1) PRIMARY KEY,
        Nombre       NVARCHAR(100) NOT NULL,
        Apellido     NVARCHAR(100) NOT NULL,
        DNI          NVARCHAR(200) NOT NULL,  -- T03: almacena el DNI CIFRADO (AES Base64)
        Email        NVARCHAR(200) NULL,
        FechaIngreso DATETIME      NOT NULL DEFAULT GETDATE(),
        Puesto       NVARCHAR(100) NULL,
        Legajo       NVARCHAR(50)  NULL,
        IdUsuario    INT           NULL REFERENCES Usuario(IdUsuario),
        DVH          INT           NULL              -- T07: dígito verificador horizontal
    );
    PRINT 'Tabla Empleado creada.';
END
ELSE
    PRINT 'Tabla Empleado ya existe — sin cambios.';
GO

-- Cliente (refs PlanSuscripcion)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Cliente')
BEGIN
    CREATE TABLE Cliente (
        IdCliente        INT           IDENTITY(1,1) PRIMARY KEY,
        Nombre           NVARCHAR(100) NOT NULL,
        Apellido         NVARCHAR(100) NOT NULL,
        DNI              NVARCHAR(200) NOT NULL,  -- T03: almacena el DNI CIFRADO (AES Base64)
        Email            NVARCHAR(200) NULL,
        IdPlan           INT           NULL REFERENCES PlanSuscripcion(IdPlan),
        FechaAlta        DATETIME      NOT NULL DEFAULT GETDATE(),
        FechaNacimiento  DATE          NOT NULL,  -- obligatoria: validar mayoría de edad
        Activo           BIT           NOT NULL DEFAULT 1,
        DVH              INT           NULL              -- T07: dígito verificador horizontal
    );
    PRINT 'Tabla Cliente creada.';
END
ELSE
    PRINT 'Tabla Cliente ya existe — sin cambios.';
GO





-- BitacoraNegocio (eventos de negocio — refs Usuario, Pedido, Prenda, Cliente)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'BitacoraNegocio')
BEGIN
    CREATE TABLE BitacoraNegocio (
        IdEvento    INT           IDENTITY(1,1) PRIMARY KEY,
        Fecha       DATETIME      NOT NULL DEFAULT GETDATE(),
        Tipo        NVARCHAR(100) NOT NULL,
        IdUsuario   INT           NULL REFERENCES Usuario(IdUsuario),
        IdReserva     INT           NULL,
        IdExperiencia INT           NULL,
        IdCliente   INT           NULL REFERENCES Cliente(IdCliente),
        Descripcion NVARCHAR(500) NOT NULL
    );
    PRINT 'Tabla BitacoraNegocio creada.';
END
ELSE
    PRINT 'Tabla BitacoraNegocio ya existe — sin cambios.';
GO

-- RolPermiso (asignación PLANA rol→patente) — LEGACY / SOLO SEED-BOOTSTRAP.
-- Se usa únicamente para sembrar el árbol: desde estas asignaciones se generan los nodos-rol y
-- las aristas de [PermisoRelacion], que es la ÚNICA fuente de verdad de autorización en runtime.
-- El sistema NO escribe esta tabla en runtime y solo la lee en fallbacks para BDs sin migrar.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RolPermiso')
BEGIN
    CREATE TABLE RolPermiso (
        Rol       NVARCHAR(100) NOT NULL,
        IdPermiso INT           NOT NULL REFERENCES Permiso(IdPermiso),
        CONSTRAINT PK_RolPermiso PRIMARY KEY (Rol, IdPermiso)
    );
    PRINT 'Tabla RolPermiso creada.';
END
ELSE
    PRINT 'Tabla RolPermiso ya existe — sin cambios.';
GO

-- PermisoRelacion (árbol Composite padre → hijo — T04)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PermisoRelacion')
BEGIN
    CREATE TABLE PermisoRelacion (
        IdPadre INT NOT NULL REFERENCES Permiso(IdPermiso),
        IdHijo  INT NOT NULL REFERENCES Permiso(IdPermiso),
        CONSTRAINT PK_PermisoRelacion PRIMARY KEY (IdPadre, IdHijo)
    );
    PRINT 'Tabla PermisoRelacion creada.';
END
ELSE
    PRINT 'Tabla PermisoRelacion ya existe — sin cambios.';
GO

-- Traduccion (PK compuesta — T05)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Traduccion')
BEGIN
    CREATE TABLE Traduccion (
        IdControl INT            NOT NULL REFERENCES Control(IdControl),
        IdIdioma  INT            NOT NULL REFERENCES Idioma(IdIdioma),
        Texto     NVARCHAR(1000) NOT NULL DEFAULT '',
        CONSTRAINT PK_Traduccion PRIMARY KEY (IdControl, IdIdioma)
    );
    PRINT 'Tabla Traduccion creada.';
END
ELSE
    PRINT 'Tabla Traduccion ya existe — sin cambios.';
GO

-- HistorialUsuario (snapshots de cambios de usuarios — T06)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'HistorialUsuario')
BEGIN
    CREATE TABLE HistorialUsuario (
        IdVersion    INT           IDENTITY(1,1) PRIMARY KEY,
        IdUsuario    INT           NOT NULL REFERENCES Usuario(IdUsuario),
        Fecha        DATETIME      NOT NULL DEFAULT GETDATE(),
        Actor        NVARCHAR(100) NOT NULL,
        Detalle      NVARCHAR(500) NOT NULL,
        UsernameSnap NVARCHAR(100) NOT NULL,
        NombreSnap   NVARCHAR(100) NULL,        -- Snapshots de datos administrativos NO sensibles
        ApellidoSnap NVARCHAR(100) NULL,
        FechaNacSnap DATE          NULL,
        EmailSnap    NVARCHAR(200) NULL,
        ClaveSnap    NVARCHAR(500) NOT NULL,    -- Trazabilidad interna: nunca se muestra ni se restaura
        EstadoSnap   BIT           NOT NULL,
        IntentosSnap INT           NOT NULL
    );
    PRINT 'Tabla HistorialUsuario creada.';
END
ELSE
    PRINT 'Tabla HistorialUsuario ya existe — sin cambios.';
GO

-- HistorialIntegridad (historial de verificaciones de integridad DV — T07)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'HistorialIntegridad')
BEGIN
    CREATE TABLE HistorialIntegridad (
        Id                INT          IDENTITY(1,1) PRIMARY KEY,
        NombreTabla       VARCHAR(100) NOT NULL,
        DVVAlmacenado     INT          NULL,
        DVVCalculado      INT          NOT NULL,
        Resultado         BIT          NOT NULL,
        FilasCorruptas    INT          NOT NULL DEFAULT 0,
        FechaVerificacion DATETIME     NOT NULL DEFAULT GETDATE(),
        DisparadoPor      VARCHAR(50)  NOT NULL
            CONSTRAINT CHK_HistInteg_Origen CHECK (DisparadoPor IN ('Arranque', 'Timer', 'Manual'))
    );
    PRINT 'Tabla HistorialIntegridad creada.';
END
ELSE
    PRINT 'Tabla HistorialIntegridad ya existe — sin cambios.';
GO

-- ClaveRecuperacion (claves de emergencia de 1 solo uso para desbloquear un Administrador)
-- Las claves se guardan HASHEADAS (PBKDF2); el .txt con las claves en texto plano es la
-- copia física del admin (como los códigos de respaldo de Steam / 2FA).
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ClaveRecuperacion')
BEGIN
    CREATE TABLE ClaveRecuperacion (
        IdClave       INT           IDENTITY(1,1) PRIMARY KEY,
        ClaveHash     NVARCHAR(500) NOT NULL,            -- PBKDF2-SHA256 (igual que Usuario.Clave)
        Usada         BIT           NOT NULL DEFAULT 0,  -- 1 = ya consumida (uso único)
        UsadaPor      NVARCHAR(100) NULL,                -- username del admin que la canjeó
        FechaUso      DATETIME      NULL,
        FechaCreacion DATETIME      NOT NULL DEFAULT GETDATE()
    );
    PRINT 'Tabla ClaveRecuperacion creada.';
END
ELSE
    PRINT 'Tabla ClaveRecuperacion ya existe — sin cambios.';
GO

-- Preferencia (preferencias de UI por usuario: fuente, tamaño, tema, formato de fecha…).
-- ON DELETE CASCADE: al purgar físicamente un usuario, su fila de preferencias se borra sola.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Preferencia')
BEGIN
    CREATE TABLE Preferencia (
        IdUsuario      INT          NOT NULL PRIMARY KEY,
        FuenteFamilia  NVARCHAR(50) NULL,            -- "Segoe UI", "Verdana", "Calibri"…
        FuenteTamano   VARCHAR(10)  NULL,            -- 'Chico' / 'Normal' / 'Grande'
        Tema           VARCHAR(20)  NULL,            -- 'Claro' / 'Oscuro'
        FormatoFecha   VARCHAR(20)  NULL,            -- 'dd/MM/yyyy', 'yyyy-MM-dd'…
        Notificaciones BIT          NULL,            -- placeholder (se guarda; sin efecto funcional aún)
        CONSTRAINT FK_Preferencia_Usuario FOREIGN KEY (IdUsuario)
            REFERENCES Usuario(IdUsuario) ON DELETE CASCADE
    );
    PRINT 'Tabla Preferencia creada.';
END
ELSE
    PRINT 'Tabla Preferencia ya existe — sin cambios.';
GO

-- ============================================================
-- SEEDS INICIALES
-- ============================================================

-- ── Permisos: PATENTES (permisos simples) ───────────────────────────────────
INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
SELECT v.Nombre, v.NombreMenu, v.Tipo, 1, 0, 0
FROM (VALUES
    ('Gestionar Usuarios',          'mnuUsuarios',           'Sistema'),
    ('Ver Auditoria',               'mnuAuditoria',          'Sistema'),
    ('Ver Prendas',                 'mnuPrendas',            'Inventario'),
    ('Ver Outfits',                 'mnuOutfits',            'Inventario'),
    ('Ver Categorias',              'mnuCategorias',         'Inventario'),
    ('Gestionar Stock',             'mnuStock',              'Inventario'),
    ('Gestionar Clientes',          'mnuClientes',           'Ventas'),
    ('Gestionar PlanSuscripciones', 'mnuPlanSuscripciones',  'Ventas'),
    ('Realizar Ventas',             'mnuPedidosVenta',       'Ventas'),
    ('Ver Pedidos Realizados',      'mnuPedidosRealizados',  'Ventas')
) AS v(Nombre, NombreMenu, Tipo)
WHERE NOT EXISTS (SELECT 1 FROM Permiso p
                  WHERE p.NombreMenu = v.NombreMenu AND ISNULL(p.EsFamilia,0) = 0);
PRINT 'Patentes (permisos simples) inicializadas.';
GO

-- ── Asignación rol → patente (RolPermiso) ────────────────────────────────────
-- Se asigna por NombreMenu para no depender de IDs de identidad.
INSERT INTO RolPermiso (Rol, IdPermiso)
SELECT r.Rol, p.IdPermiso
FROM (VALUES
    -- Administrador: acceso total
    ('Administrador','mnuUsuarios'),('Administrador','mnuAuditoria'),
    ('Administrador','mnuPrendas'),('Administrador','mnuOutfits'),
    ('Administrador','mnuCategorias'),('Administrador','mnuStock'),
    ('Administrador','mnuClientes'),('Administrador','mnuPlanSuscripciones'),
    ('Administrador','mnuPedidosVenta'),('Administrador','mnuPedidosRealizados'),
    -- Supervisor: auditoría + mismos permisos que Vendedor
    ('Supervisor','mnuAuditoria'),
    ('Supervisor','mnuPrendas'),('Supervisor','mnuClientes'),
    ('Supervisor','mnuPlanSuscripciones'),('Supervisor','mnuPedidosVenta'),
    -- Vendedor: prendas + clientes + planes + ventas
    ('Vendedor','mnuPrendas'),('Vendedor','mnuClientes'),
    ('Vendedor','mnuPlanSuscripciones'),('Vendedor','mnuPedidosVenta'),
    -- ControladorDeStock: prendas + stock
    ('ControladorDeStock','mnuPrendas'),('ControladorDeStock','mnuStock'),
    -- OperadorDeInventario: solo despacho
    ('OperadorDeInventario','mnuPedidosRealizados')
) AS r(Rol, NombreMenu)
JOIN Permiso p ON p.NombreMenu = r.NombreMenu AND ISNULL(p.EsFamilia,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM RolPermiso x WHERE x.Rol = r.Rol AND x.IdPermiso = p.IdPermiso);
PRINT 'Asignaciones rol→patente inicializadas.';
GO

-- ── Usuarios iniciales (clave hasheada PBKDF2; ver Contraseñas.txt) ───────────
-- admin/administrador1!  supervisor/supervisor1!  vendedor/vendedor1!
-- operador/operador1!     stock/controladorstock1!
-- DVH=0 → la app recalcula el DV en el primer arranque.
INSERT INTO Usuario (Username, Clave, Rol, Perfil, Estado, IntentosFallidos, DVH, IdIdioma)
SELECT v.Username, v.Clave, v.Rol, v.Perfil, 1, 0, 0, 'ES'
FROM (VALUES
    ('admin',      '3ZTrmLBPYN+Dr4uWxFV6gfhtzhqVjnLEaPuUd2v+MNHwAaWlmPPfHwmMMwS0bZuP', 'Administrador',        'Administrador'),
    ('supervisor', 'k2GSNeiFtFw7m/Ipaok3XUqzWKFidcIy9agOxXKfs3MAiTD+1wF1kyFPcB2iYlaj', 'Supervisor',           'Supervisor'),
    ('vendedor',   'VWyQxHK8Dxr+BBWgw63IMTgFG91ZeDZSxRtj5FIpH9qxHbayJVLUBFpErIgLdOmZ', 'Vendedor',             'Vendedor'),
    ('stock',      'jkBe/qjMTd/g8kS1BAZEGO0gp+U2xIXev6mTuPrlTTSXz/aWWjPAyKcqNGrJwstR', 'ControladorDeStock',   'Controlador de Stock'),
    ('operador',   'EMy1Imvv5SfGsRX8ZIW2F6J0u6j86jbqhXXCPeVAloOX790eWYOGIHfUg5hcrOlR', 'OperadorDeInventario', 'Operador de Inventario')
) AS v(Username, Clave, Rol, Perfil)
WHERE NOT EXISTS (SELECT 1 FROM Usuario u WHERE u.Username = v.Username);
PRINT 'Usuarios iniciales creados.';
GO

-- Idiomas (ES, EN, RU)
INSERT INTO Idioma (Codigo, Nombre, Activo, EsDefault)
SELECT v.Codigo, v.Nombre, v.Activo, v.EsDefault
FROM (VALUES
    ('ES', N'Español', 1, 1),
    ('EN', N'English', 1, 0),
    ('PT', N'Português', 1, 0),
    ('RU', N'Русский', 1, 0)
) AS v(Codigo, Nombre, Activo, EsDefault)
WHERE NOT EXISTS (SELECT 1 FROM Idioma WHERE Codigo = v.Codigo);
PRINT 'Idiomas inicializados (ES, EN, RU).';
GO

-- DVV inicial para la tabla Usuario (en 0 — recalcular desde la app)
IF NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Usuario')
BEGIN
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo)
    VALUES ('Usuario', 0, GETDATE());
    PRINT 'DVV inicial insertado para tabla Usuario.';
END
GO

-- DVH = 0 para usuarios existentes sin DVH
UPDATE Usuario SET DVH = 0 WHERE DVH IS NULL;
GO

-- IdIdioma = ES para usuarios existentes sin preferencia
UPDATE Usuario SET IdIdioma = 'ES' WHERE IdIdioma IS NULL;
GO

-- ============================================================
-- MIGRACIÓN COMPOSITE (T04)
-- Genera nodos Familia desde TipoComponente si no existen aún.
-- ============================================================

IF NOT EXISTS (SELECT 1 FROM Permiso WHERE EsFamilia = 1)
BEGIN
    DECLARE @mapa TABLE (Grupo NVARCHAR(100), IdFamilia INT);

    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia)
    OUTPUT INSERTED.Nombre, INSERTED.IdPermiso INTO @mapa (Grupo, IdFamilia)
    SELECT DISTINCT
        TipoComponente,
        TipoComponente,
        TipoComponente,
        1,
        1
    FROM Permiso
    WHERE TipoComponente IS NOT NULL
      AND LTRIM(RTRIM(TipoComponente)) <> ''
      AND EsFamilia = 0;

    INSERT INTO PermisoRelacion (IdPadre, IdHijo)
    SELECT m.IdFamilia, p.IdPermiso
    FROM   Permiso p
    INNER JOIN @mapa m ON p.TipoComponente = m.Grupo
    WHERE  p.EsFamilia = 0;

    PRINT 'Árbol Composite generado desde grupos TipoComponente.';
END
ELSE
    PRINT 'Árbol Composite ya inicializado — sin cambios.';
GO

-- ============================================================
-- MIGRACIÓN COMPOSITE (T04) — Roles como NODOS del árbol
-- A partir de v7.0 [PermisoRelacion] es la única fuente de verdad de la
-- composición. Se crea un nodo-rol por cada rol de [RolPermiso] y se migran
-- las asignaciones planas a aristas rol→permiso.
-- ============================================================

-- Crear nodo-rol faltante por cada rol existente en RolPermiso
INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
SELECT DISTINCT rp.Rol, rp.Rol, 'Rol', 1, 1, 1
FROM   RolPermiso rp
WHERE  NOT EXISTS (SELECT 1 FROM Permiso p WHERE p.Nombre = rp.Rol AND p.EsRol = 1);

-- Migrar asignaciones planas a aristas Composite (idempotente)
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT pr.IdPermiso, rp.IdPermiso
FROM   RolPermiso rp
INNER JOIN Permiso pr ON pr.Nombre = rp.Rol AND pr.EsRol = 1 AND pr.IdPermiso <> rp.IdPermiso
WHERE  NOT EXISTS (SELECT 1 FROM PermisoRelacion x
                   WHERE x.IdPadre = pr.IdPermiso AND x.IdHijo = rp.IdPermiso);
PRINT 'Nodos-rol y aristas rol→permiso migrados (T04 v7.0).';
GO

-- ============================================================
-- JERARQUÍA DE ROLES (T04) — roles nuevos con vistas + rol-dentro-de-rol
-- Idempotente. Crea los nodos-rol nuevos, les asigna sus patentes (vistas)
-- propias y arma las aristas rol→rol para que el padre HEREDE recursivamente
-- las vistas del hijo (demostración real del Composite con jerarquía de roles).
--
--   Auditor                                → Auditoría
--   GerenteComercial  ⊃ Vendedor           → (Vendedor) + Pedidos Realizados
--   EncargadoDeStock  ⊃ OperadorLogistico  → (despacho) + Prendas + Stock
--   GerenteInventario ⊃ EncargadoDeStock   → (lo anterior) + Categorías + Outfits
-- ============================================================

-- 1) Nodos-rol para los roles nuevos (si faltan).
INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
SELECT v.Rol, v.Rol, 'Rol', 1, 1, 1
FROM (VALUES
    ('Auditor'), ('GerenteComercial'), ('OperadorLogistico'),
    ('EncargadoDeStock'), ('GerenteInventario')
) AS v(Rol)
WHERE NOT EXISTS (SELECT 1 FROM Permiso p WHERE p.Nombre = v.Rol AND p.EsRol = 1);
GO

-- 2) Patentes PROPIAS (vistas directas) de cada rol nuevo (aristas rol→patente).
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT rol.IdPermiso, pat.IdPermiso
FROM (VALUES
    ('Auditor',           'mnuAuditoria'),
    ('GerenteComercial',  'mnuPedidosRealizados'),
    ('OperadorLogistico', 'mnuPedidosRealizados'),
    ('EncargadoDeStock',  'mnuPrendas'),
    ('EncargadoDeStock',  'mnuStock'),
    ('GerenteInventario', 'mnuCategorias'),
    ('GerenteInventario', 'mnuOutfits')
) AS v(Rol, NombreMenu)
INNER JOIN Permiso rol ON rol.Nombre = v.Rol AND rol.EsRol = 1
INNER JOIN Permiso pat ON pat.NombreMenu = v.NombreMenu
                       AND ISNULL(pat.EsFamilia,0) = 0 AND ISNULL(pat.EsRol,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x
                  WHERE x.IdPadre = rol.IdPermiso AND x.IdHijo = pat.IdPermiso);
GO

-- 3) Jerarquía rol→rol: el padre hereda recursivamente las vistas del hijo.
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT padre.IdPermiso, hijo.IdPermiso
FROM (VALUES
    ('GerenteComercial',  'Vendedor'),
    ('EncargadoDeStock',  'OperadorLogistico'),
    ('GerenteInventario', 'EncargadoDeStock')
) AS v(Padre, Hijo)
INNER JOIN Permiso padre ON padre.Nombre = v.Padre AND padre.EsRol = 1
INNER JOIN Permiso hijo  ON hijo.Nombre  = v.Hijo  AND hijo.EsRol  = 1
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x
                  WHERE x.IdPadre = padre.IdPermiso AND x.IdHijo = hijo.IdPermiso);
GO

-- ============================================================
-- USUARIOS DEMO DE LOS ROLES NUEVOS + SUPERVISOR COMPUESTO
-- Idempotente. Crea un usuario por rol nuevo (claves en Contraseñas.txt) y convierte a
-- Supervisor en rol COMPUESTO (Supervisor ⊃ Vendedor) conservando su Auditoría propia:
-- mismos permisos efectivos que antes, pero ahora obtenidos por HERENCIA (no copiados).
-- Las claves se guardan hasheadas (PBKDF2). Texto plano: usuario1! (ver Contraseñas.txt).
-- ============================================================

INSERT INTO Usuario (Username, Clave, Rol, Perfil, Estado, IntentosFallidos, DVH, IdIdioma, Activo)
SELECT v.Username, v.Clave, v.Rol, v.Perfil, 1, 0, 0, 'ES', 1
FROM (VALUES
  ('auditor',     'SmnGp5hqSC+FXdbLiccYieNpC6vEaWn6nVpgZFrlyyeOXqx8yTjJYOgaw+oXAP7B', 'Auditor',           'Auditor'),
  ('gcomercial',  '1KWgyl8MkMcuisigf4fRBDb2f803LIsA/hvfKpzfwcMbRboUiS5CwuvFQq64GJft', 'GerenteComercial',  'GerenteComercial'),
  ('ginventario', 'G89lxogCulMeAK+WA5rNHSyWpuz5QKF/DBH8PSfiPbUv5SBKStFVQYXylikq+OMw', 'GerenteInventario', 'GerenteInventario'),
  ('encargado',   'H9LyJ5OBv0m2atrETHrimO5mBcVpKLn46uy/hiTgw4130wCo2H7/sgqAoZ/zroA8', 'EncargadoDeStock',  'EncargadoDeStock'),
  ('logistico',   'U3g703lDqDJfLgaXpOaNiAQpDOaBSq1LUMzEu3X7x8hh6097jTcMUNAsPfl1SCVG', 'OperadorLogistico', 'OperadorLogistico')
) AS v(Username, Clave, Rol, Perfil)
WHERE NOT EXISTS (SELECT 1 FROM Usuario u WHERE u.Username = v.Username);
PRINT 'Usuarios demo de roles nuevos inicializados.';
GO

-- ── Datos administrativos (NO sensibles) de los usuarios semilla — ABM ───────
-- Solo completa los que estén vacíos (idempotente). Habilita búsqueda por nombre/apellido/email.
UPDATE u SET u.Nombre = v.Nombre, u.Apellido = v.Apellido, u.Email = v.Email, u.FechaNacimiento = v.FechaNac
FROM Usuario u
JOIN (VALUES
    ('admin',       N'Admin',     N'Sistema',      'admin@experiencehub.com',       '1985-01-15'),
    ('vendedor',    N'Valentina', N'Bolívar',      'vendedor@experiencehub.com',    '1995-06-20'),
    ('operador',    N'Oscar',     N'Pérez',        'operador@experiencehub.com',    '1990-03-10'),
    ('auditor',     N'Ana',       N'Díaz',         'auditor@experiencehub.com',     '1988-09-05'),
    ('gcomercial',  N'Gabriel',   N'Morán',        'gcomercial@experiencehub.com',  '1983-11-25'),
    ('ginventario', N'Gisela',    N'Ortiz',        'ginventario@experiencehub.com', '1986-07-30'),
    ('logistico',   N'Lucas',     N'Gómez',        'logistico@experiencehub.com',   '1992-02-18')
) AS v(Username, Nombre, Apellido, Email, FechaNac) ON u.Username = v.Username
WHERE u.Nombre IS NULL AND u.Apellido IS NULL;
PRINT 'Datos administrativos de usuarios semilla aplicados.';
GO

-- Supervisor → COMPUESTO: se quitan las patentes de Vendedor asignadas directo (quedan por
-- herencia) y se agrega la arista Supervisor → Vendedor; conserva su Auditoría propia.
DELETE r FROM PermisoRelacion r
JOIN Permiso sup ON sup.IdPermiso = r.IdPadre AND sup.Nombre = 'Supervisor' AND sup.EsRol = 1
JOIN Permiso pat ON pat.IdPermiso = r.IdHijo
                AND pat.NombreMenu IN ('mnuPrendas','mnuClientes','mnuPlanSuscripciones','mnuPedidosVenta');
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT sup.IdPermiso, ven.IdPermiso
FROM Permiso sup JOIN Permiso ven ON ven.Nombre = 'Vendedor' AND ven.EsRol = 1
WHERE sup.Nombre = 'Supervisor' AND sup.EsRol = 1
  AND NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = sup.IdPermiso AND x.IdHijo = ven.IdPermiso);
PRINT 'Supervisor convertido en rol compuesto (Supervisor → Vendedor).';
GO

-- ============================================================
-- CONSOLIDACIÓN DE ROLES (v8) — decisión de diseño 2da entrega
-- Lleva la jerarquía al ESTADO OBJETIVO (idempotente, sin importar el estado previo):
--   • Inventario — dos operadores con responsabilidades CLARAS, sin duplicados:
--       - OperadorLogistico    → pedidos / despacho       (Ver Pedidos Realizados)
--       - OperadorDeInventario → mantenimiento de prendas (Ver Prendas + Gestionar Stock)
--       - GerenteInventario ⊃ AMBOS                       (+ Categorías + Outfits)
--     Se RETIRAN EncargadoDeStock y ControladorDeStock (eran redundantes con lo anterior).
--   • Comercial — se RETIRA Supervisor; el jefe es GerenteComercial ⊃ Vendedor.
-- Este bloque SUPERSEDE los bloques previos para los nodos afectados.
-- ============================================================

-- (a) Asegurar el nodo-rol OperadorDeInventario (por si la BD no lo tenía).
INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
SELECT 'OperadorDeInventario', 'OperadorDeInventario', 'Rol', 1, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM Permiso WHERE Nombre = 'OperadorDeInventario' AND EsRol = 1);
GO

-- (b) OperadorDeInventario: sus patentes propias deben ser EXACTAMENTE Prendas + Stock.
--     Se quita cualquier patente vieja (p. ej. el legacy 'Ver Pedidos Realizados') y se agregan las nuevas.
DELETE r FROM PermisoRelacion r
JOIN Permiso rol ON rol.IdPermiso = r.IdPadre AND rol.Nombre = 'OperadorDeInventario' AND rol.EsRol = 1
JOIN Permiso pat ON pat.IdPermiso = r.IdHijo  AND ISNULL(pat.EsRol,0) = 0
WHERE pat.NombreMenu NOT IN ('mnuPrendas','mnuStock');
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT rol.IdPermiso, pat.IdPermiso
FROM (VALUES ('mnuPrendas'), ('mnuStock')) AS v(NombreMenu)
JOIN Permiso rol ON rol.Nombre = 'OperadorDeInventario' AND rol.EsRol = 1
JOIN Permiso pat ON pat.NombreMenu = v.NombreMenu AND ISNULL(pat.EsFamilia,0) = 0 AND ISNULL(pat.EsRol,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = rol.IdPermiso AND x.IdHijo = pat.IdPermiso);
GO

-- (c) GerenteInventario ⊃ OperadorLogistico + OperadorDeInventario (y se quita la arista vieja a EncargadoDeStock).
DELETE r FROM PermisoRelacion r
JOIN Permiso gi ON gi.IdPermiso = r.IdPadre AND gi.Nombre = 'GerenteInventario' AND gi.EsRol = 1
JOIN Permiso ed ON ed.IdPermiso = r.IdHijo  AND ed.Nombre = 'EncargadoDeStock'  AND ed.EsRol = 1;
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT gi.IdPermiso, h.IdPermiso
FROM (VALUES ('OperadorLogistico'), ('OperadorDeInventario')) AS v(Hijo)
JOIN Permiso gi ON gi.Nombre = 'GerenteInventario' AND gi.EsRol = 1
JOIN Permiso h  ON h.Nombre  = v.Hijo AND h.EsRol = 1
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = gi.IdPermiso AND x.IdHijo = h.IdPermiso);
GO

-- (d) Migrar usuarios de los roles que se retiran ANTES de desactivarlos.
DECLARE @rolesCambiados INT = 0;
UPDATE Usuario SET Rol = 'OperadorDeInventario', Perfil = 'OperadorDeInventario'
WHERE Rol IN ('EncargadoDeStock','ControladorDeStock') OR Perfil IN ('EncargadoDeStock','ControladorDeStock','Controlador de Stock');
SET @rolesCambiados = @rolesCambiados + @@ROWCOUNT;
UPDATE Usuario SET Rol = 'GerenteComercial', Perfil = 'GerenteComercial'
WHERE Rol = 'Supervisor' OR Perfil = 'Supervisor';
SET @rolesCambiados = @rolesCambiados + @@ROWCOUNT;

-- (e) Retirar los roles redundantes: quitar TODAS sus aristas (como padre o como hijo) y desactivar el nodo.
DELETE r FROM PermisoRelacion r
JOIN Permiso p ON (p.IdPermiso = r.IdPadre OR p.IdPermiso = r.IdHijo)
WHERE p.EsRol = 1 AND p.Nombre IN ('EncargadoDeStock','ControladorDeStock','Supervisor');
UPDATE Permiso SET Estado = 0 WHERE EsRol = 1 AND Nombre IN ('EncargadoDeStock','ControladorDeStock','Supervisor');

-- (f) Si cambió el Rol de algún usuario, el DVH (que incluye el Rol) quedó desfasado:
--     resetear el DV de Usuario para que la app lo recalcule limpio en el próximo arranque.
IF @rolesCambiados > 0
BEGIN
    UPDATE Usuario SET DVH = 0;
    UPDATE DVVertical SET DVV = 0 WHERE NombreTabla = 'Usuario';
    PRINT 'Roles consolidados; DV de Usuario reseteado para recálculo en el próximo arranque.';
END
PRINT 'Consolidación de roles (v8) aplicada.';
GO

-- ============================================================
-- Simplificación de Permisos — ELIMINAR FAMILIAS del árbol Composite
-- Decisión de revisión: los permisos (patentes) son un catálogo fijo y las FAMILIAS se
-- retiran de la experiencia. Para no perder permisos efectivos: (1) se materializan las
-- relaciones Rol→Patente alcanzables a través de familias, (2) se quitan las aristas que
-- tocan familias y (3) se desactivan los nodos Familia. El anidamiento Rol→Rol se preserva,
-- de modo que el patrón Composite sigue vigente (Rol = nodo compuesto, Patente = hoja).
-- Idempotente: si no hay familias activas, no hace nada.
-- ============================================================
IF EXISTS (SELECT 1 FROM Permiso WHERE ISNULL(EsFamilia,0)=1 AND ISNULL(EsRol,0)=0 AND Estado=1)
BEGIN
    -- (1) Patentes alcanzables desde cada Rol descendiendo SOLO por familias (no por roles).
    ;WITH Arbol AS (
        SELECT r.IdPermiso AS IdRol, pr.IdHijo AS IdNodo
        FROM Permiso r
        JOIN PermisoRelacion pr ON pr.IdPadre = r.IdPermiso
        WHERE r.EsRol = 1
        UNION ALL
        SELECT a.IdRol, pr.IdHijo
        FROM Arbol a
        JOIN Permiso n ON n.IdPermiso = a.IdNodo AND ISNULL(n.EsFamilia,0)=1 AND ISNULL(n.EsRol,0)=0
        JOIN PermisoRelacion pr ON pr.IdPadre = a.IdNodo
    )
    INSERT INTO PermisoRelacion (IdPadre, IdHijo)
    SELECT DISTINCT a.IdRol, a.IdNodo
    FROM Arbol a
    JOIN Permiso p ON p.IdPermiso = a.IdNodo AND ISNULL(p.EsFamilia,0)=0 AND ISNULL(p.EsRol,0)=0
    WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre=a.IdRol AND x.IdHijo=a.IdNodo)
    OPTION (MAXRECURSION 50);

    -- (2) Quitar todas las aristas que toquen una Familia (como padre o como hijo).
    DELETE r FROM PermisoRelacion r
    JOIN Permiso p ON (p.IdPermiso = r.IdPadre OR p.IdPermiso = r.IdHijo)
    WHERE ISNULL(p.EsFamilia,0)=1 AND ISNULL(p.EsRol,0)=0;

    -- (3) Desactivar los nodos Familia (no se borran: conservan trazabilidad/FKs).
    UPDATE Permiso SET Estado = 0 WHERE ISNULL(EsFamilia,0)=1 AND ISNULL(EsRol,0)=0;

    PRINT 'Familias eliminadas del Composite: roles aplanados a Rol->Patente.';
END
ELSE
    PRINT 'No hay familias activas — árbol ya aplanado.';
GO

-- ============================================================
-- Etapa 4 — Permisos a nivel de CONTROL (mapeo patente ↔ control de un formulario)
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ControlMapeado')
BEGIN
    CREATE TABLE ControlMapeado (
        IdControlMapeado INT           IDENTITY(1,1) PRIMARY KEY,
        IdPermiso        INT           NOT NULL,
        Formulario       NVARCHAR(100) NOT NULL,
        NombreControl    NVARCHAR(100) NOT NULL,
        CONSTRAINT FK_ControlMapeado_Permiso FOREIGN KEY (IdPermiso) REFERENCES Permiso(IdPermiso),
        CONSTRAINT UQ_ControlMapeado UNIQUE (Formulario, NombreControl)
    );
    PRINT 'Tabla ControlMapeado creada (Etapa 4 - permisos por control).';
END
ELSE
    PRINT 'Tabla ControlMapeado ya existe — sin cambios.';
GO

-- Seed inicial: mapea cada patente con NombreMenu al item de menu correspondiente del Menu
-- principal, como punto de partida coherente con la visibilidad actual. Idempotente.
INSERT INTO ControlMapeado (IdPermiso, Formulario, NombreControl)
SELECT p.IdPermiso, v.Formulario, v.NombreControl
FROM (VALUES
    ('mnuPrendas',           'Menu', 'prendasToolStripMenuItem'),
    ('mnuClientes',          'Menu', 'clientesToolStripMenuItem'),
    ('mnuPlanSuscripciones', 'Menu', 'planesToolStripMenuItem'),
    ('mnuPedidosVenta',      'Menu', 'pedidosVentaToolStripMenuItem'),
    ('mnuPedidosRealizados', 'Menu', 'pedidosRealizadosToolStripMenuItem'),
    ('mnuUsuarios',          'Menu', 'usuariosToolStripMenuItem'),
    ('mnuAuditoria',         'Menu', 'bitacoraToolStripMenuItem')
) AS v(NombreMenu, Formulario, NombreControl)
INNER JOIN Permiso p ON p.NombreMenu = v.NombreMenu
                    AND ISNULL(p.EsFamilia,0) = 0 AND ISNULL(p.EsRol,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM ControlMapeado x
                  WHERE x.Formulario = v.Formulario AND x.NombreControl = v.NombreControl);
PRINT 'Seed de ControlMapeado (mapeos de menu) aplicado.';
GO

-- Si se insertaron usuarios nuevos en una BD ya inicializada, resetear el DV para que la app
-- lo recalcule limpio en el próximo arranque (evita una falsa alarma de integridad por mezcla).
IF EXISTS (SELECT 1 FROM Usuario WHERE Username IN ('auditor','gcomercial','ginventario','encargado','logistico') AND DVH = 0)
   AND EXISTS (SELECT 1 FROM Usuario WHERE DVH <> 0)
BEGIN
    UPDATE Usuario SET DVH = 0;
    UPDATE DVVertical SET DVV = 0 WHERE NombreTabla = 'Usuario';
    PRINT 'DV de Usuario reseteado para recálculo en el próximo arranque.';
END
GO

-- ============================================================
-- MIGRACIONES INCREMENTALES
-- ============================================================

-- FechaVencimiento en Cliente (suscripción con fecha de vencimiento)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME = 'Cliente' AND COLUMN_NAME = 'FechaVencimiento')
BEGIN
    ALTER TABLE Cliente ADD FechaVencimiento DATE NULL;
    PRINT 'Columna FechaVencimiento agregada a Cliente.';
END
ELSE
    PRINT 'FechaVencimiento ya existe en Cliente — sin cambios.';
GO

-- FechaNacimiento en Cliente — OBLIGATORIA (NOT NULL) para validar mayoría de edad.
-- 1) Agregar la columna como NULL si todavía no existe.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME = 'Cliente' AND COLUMN_NAME = 'FechaNacimiento')
BEGIN
    ALTER TABLE Cliente ADD FechaNacimiento DATE NULL;
    PRINT 'Columna FechaNacimiento agregada a Cliente.';
END
GO
-- 2) Backfill de filas legacy sin fecha (placeholder mayor de edad) para poder imponer NOT NULL.
UPDATE Cliente SET FechaNacimiento = '1990-01-01' WHERE FechaNacimiento IS NULL;
GO
-- 3) Imponer NOT NULL si la columna todavía admite nulos.
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
           WHERE TABLE_NAME='Cliente' AND COLUMN_NAME='FechaNacimiento' AND IS_NULLABLE='YES')
BEGIN
    ALTER TABLE Cliente ALTER COLUMN FechaNacimiento DATE NOT NULL;
    PRINT 'Cliente.FechaNacimiento ahora es NOT NULL (obligatoria).';
END
ELSE
    PRINT 'Cliente.FechaNacimiento ya es NOT NULL — sin cambios.';
GO


-- ============================================================
-- DATOS DEMO (presentación / pruebas)
-- ------------------------------------------------------------
-- Idempotente: cada bloque sólo inserta si el registro falta.
-- El DNI se guarda en TEXTO PLANO; la app lo tolera (TryDesencriptar
-- acepta registros legacy sin cifrar) y lo muestra tal cual.
-- DVH=0 → recalcular el DV desde la app (Usuarios → Recalcular DV)
-- antes del primer uso para que la verificación de integridad cierre.
-- ============================================================

-- Planes de suscripción
INSERT INTO PlanSuscripcion (Nombre, Precio, Estado)
SELECT v.Nombre, v.Precio, 1
FROM (VALUES
    (N'Básico',   5,  8000.00),
    (N'Estándar', 15, 15000.00),
    (N'Premium',  30, 25000.00)
) AS v(Nombre, Limite, Precio)
WHERE NOT EXISTS (SELECT 1 FROM PlanSuscripcion p WHERE p.Nombre = v.Nombre);
PRINT 'Demo: planes de suscripción.';
GO

-- Empleados (vinculados a los usuarios del sistema por Username)
INSERT INTO Empleado (Nombre, Apellido, DNI, Email, FechaIngreso, Puesto, Legajo, IdUsuario, DVH)
SELECT v.Nombre, v.Apellido, v.DNI, v.Email, GETDATE(), v.Puesto, v.Legajo,
       (SELECT TOP 1 IdUsuario FROM Usuario u WHERE u.Username = v.Username), 0
FROM (VALUES
    (N'Valentina', N'Morana', '33111000', 'vendedor@experiencehub.com', N'Vendedora',           'L-001', 'vendedor'),
    (N'Bruno',     N'Díaz',   '31222000', 'operador@experiencehub.com', N'Operador Inventario', 'L-002', 'operador'),
    (N'Carla',     N'Méndez', '32333000', 'stock@experiencehub.com',    N'Controlador Stock',   'L-003', 'stock')
) AS v(Nombre, Apellido, DNI, Email, Puesto, Legajo, Username)
WHERE NOT EXISTS (SELECT 1 FROM Empleado e WHERE e.Legajo = v.Legajo);
PRINT 'Demo: empleados.';
GO

-- Clientes (todos mayores de edad; FechaNacimiento obligatoria)
INSERT INTO Cliente (Nombre, Apellido, DNI, Email, IdPlan, FechaAlta, FechaNacimiento, Activo, DVH)
SELECT v.Nombre, v.Apellido, v.DNI, v.Email,
       (SELECT TOP 1 IdPlan FROM PlanSuscripcion p WHERE p.Nombre = v.PlanNom),
       GETDATE(), v.FechaNac, 1, 0
FROM (VALUES
    (N'Lucía',  N'Fernández', '30111222', 'lucia.fernandez@mail.com', 'Efectivo',      N'Premium',  CONVERT(date,'1990-03-15')),
    (N'Martín', N'Gómez',     '28999111', 'martin.gomez@mail.com',    'Crédito',       N'Estándar', CONVERT(date,'1985-07-22')),
    (N'Sofía',  N'Rossi',     '35444555', 'sofia.rossi@mail.com',     'Débito',        N'Básico',   CONVERT(date,'1998-11-02')),
    (N'Diego',  N'Paz',       '27333444', 'diego.paz@mail.com',       'Transferencia', N'Estándar', CONVERT(date,'1982-01-30')),
    (N'Camila', N'Torres',    '40222333', 'camila.torres@mail.com',   'Efectivo',      N'Premium',  CONVERT(date,'2001-06-10'))
) AS v(Nombre, Apellido, DNI, Email, MetodoPago, PlanNom, FechaNac)
WHERE NOT EXISTS (SELECT 1 FROM Cliente c WHERE c.Nombre = v.Nombre AND c.Apellido = v.Apellido);
PRINT 'Demo: clientes.';
GO



-- ============================================================
-- ÍNDICES NO-CLUSTERED Y RESTRICCIONES DE INTEGRIDAD
-- Idempotente: solo crea lo que falta. Mejoran los joins por FK y los filtros por fecha,
-- y el CHECK respalda en el motor la prohibición de auto-referencia del árbol Composite.
-- ============================================================

-- Índices sobre columnas FK que NO son la columna LÍDER de su PK (la PK ya indexa su primera
-- columna) y sobre columnas usadas para filtrar/ordenar (fechas).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Bitacora_fecha' AND object_id = OBJECT_ID('Bitacora'))
    CREATE NONCLUSTERED INDEX IX_Bitacora_fecha ON Bitacora(fecha);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Bitacora_usuario' AND object_id = OBJECT_ID('Bitacora'))
    CREATE NONCLUSTERED INDEX IX_Bitacora_usuario ON Bitacora(usuario);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_BitacoraNegocio_Fecha' AND object_id = OBJECT_ID('BitacoraNegocio'))
    CREATE NONCLUSTERED INDEX IX_BitacoraNegocio_Fecha ON BitacoraNegocio(Fecha);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_PermisoRelacion_IdHijo' AND object_id = OBJECT_ID('PermisoRelacion'))
    CREATE NONCLUSTERED INDEX IX_PermisoRelacion_IdHijo ON PermisoRelacion(IdHijo);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_RolPermiso_IdPermiso' AND object_id = OBJECT_ID('RolPermiso'))
    CREATE NONCLUSTERED INDEX IX_RolPermiso_IdPermiso ON RolPermiso(IdPermiso);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Traduccion_IdIdioma' AND object_id = OBJECT_ID('Traduccion'))
    CREATE NONCLUSTERED INDEX IX_Traduccion_IdIdioma ON Traduccion(IdIdioma);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_HistorialUsuario_IdUsuario' AND object_id = OBJECT_ID('HistorialUsuario'))
    CREATE NONCLUSTERED INDEX IX_HistorialUsuario_IdUsuario ON HistorialUsuario(IdUsuario);
PRINT 'Índices no-clustered verificados/creados.';
GO

-- CHECK anti auto-referencia del árbol Composite: un permiso no puede ser su propio hijo.
-- (La validación de ciclos completa vive en BE.Familia; esto la respalda en el motor por si
-- alguien escribe por SQL directo.) Se limpian filas inválidas preexistentes para que no falle.
IF EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre = IdHijo)
BEGIN
    DELETE FROM PermisoRelacion WHERE IdPadre = IdHijo;
    PRINT 'PermisoRelacion: filas auto-referenciadas (IdPadre = IdHijo) eliminadas.';
END
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_PermisoRelacion_NoAutoref')
BEGIN
    ALTER TABLE PermisoRelacion ADD CONSTRAINT CK_PermisoRelacion_NoAutoref CHECK (IdPadre <> IdHijo);
    PRINT 'CHECK CK_PermisoRelacion_NoAutoref agregado (IdPadre <> IdHijo).';
END
ELSE
    PRINT 'CHECK CK_PermisoRelacion_NoAutoref ya existe — sin cambios.';
GO

PRINT '';
PRINT '=== ExperienceHubDB deploy completo. ===';
PRINT 'IMPORTANTE: Ejecutar recálculo de DVH/DVV desde la aplicación';
PRINT '            antes del primer uso (Administrar → Usuarios → Recalcular DV).';
PRINT 'Las traducciones se seedean automáticamente en el primer uso de la app.';
GO

GO

-- ===================================================================
-- MODULO: 02_Actualizar_BaseDeDatos.sql
-- ===================================================================
-- ============================================================
-- ExperienceHub — 02. ACTUALIZAR BASE DE DATOS EXISTENTE
-- ------------------------------------------------------------
-- Aplica de forma IDEMPOTENTE todas las migraciones sobre una
-- ExperienceHubDB ya creada:
--   • columnas nuevas (Permiso.EsFamilia/EsRol, Cliente.FechaVencimiento, etc.)
--   • tablas nuevas (PermisoRelacion, Control, Idioma, Traduccion,
--     HistorialUsuario, HistorialIntegridad, MantenimientoPrenda, …)
--   • migración Composite T04: nodos-rol + RolPermiso → PermisoRelacion.
-- NO inserta datos semilla base (la BD existente ya los tiene).
--
-- Para crear la BD de cero, usar: 01_Crear_BaseDeDatos.sql
--
-- NOTA DE CODIFICACIÓN: este archivo es UTF-8 y contiene acentos (Básico, Lucía…).
--   • En SSMS se ejecuta sin problemas.
--   • Con sqlcmd usar el codepage UTF-8:  sqlcmd -S .\SQLEXPRESS -E -f 65001 -i 02_Actualizar_BaseDeDatos.sql
-- ============================================================

USE ExperienceHubDB;
GO

-- ============================================================
-- TABLAS BASE
-- ============================================================

-- Usuario
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Usuario')
BEGIN
    CREATE TABLE Usuario (
        IdUsuario        INT           IDENTITY(1,1) PRIMARY KEY,
        Username         NVARCHAR(100) NOT NULL,
        Clave            NVARCHAR(500) NOT NULL,
        Rol              NVARCHAR(100) NULL,
        Perfil           NVARCHAR(100) NULL,
        Estado           BIT           NOT NULL DEFAULT 1,
        IntentosFallidos INT           NOT NULL DEFAULT 0,
        DVH              INT           NULL,
        IdIdioma         VARCHAR(5)    NULL,
        CONSTRAINT UQ_Usuario_Username UNIQUE (Username)
    );
    PRINT 'Tabla Usuario creada.';
END
ELSE
    PRINT 'Tabla Usuario ya existe — sin cambios.';
GO

-- DVVertical (T07 Dígitos Verificadores)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'DVVertical')
BEGIN
    CREATE TABLE DVVertical (
        Id           INT          IDENTITY(1,1) PRIMARY KEY,
        NombreTabla  VARCHAR(100) NOT NULL,
        DVV          INT          NOT NULL,
        FechaCalculo DATETIME     NOT NULL DEFAULT GETDATE(),
        CONSTRAINT UQ_DVVertical_Tabla UNIQUE (NombreTabla)
    );
    PRINT 'Tabla DVVertical creada.';
END
ELSE
    PRINT 'Tabla DVVertical ya existe — sin cambios.';
GO

-- Usuario_Seguridad (T07 — tabla ESPEJO de integridad)
-- Copia sombra de los campos que entran al DVH de cada usuario, más su DVH.
-- Se mantiene en sincronía con cada escritura LEGÍTIMA (la app la actualiza junto al DVH).
-- Permite, ante una manipulación: (1) diagnosticar QUÉ campo cambió comparando contra el
-- espejo y (2) REPARAR restaurando el valor legítimo sin necesitar un backup completo.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Usuario_Seguridad')
BEGIN
    CREATE TABLE Usuario_Seguridad (
        IdUsuario          INT           PRIMARY KEY,   -- mismo Id que Usuario (NO identity: lo fija la app)
        Username           NVARCHAR(100) NOT NULL,
        Clave              NVARCHAR(500) NOT NULL,
        Rol                NVARCHAR(100) NULL,
        Perfil             NVARCHAR(100) NULL,
        Estado             BIT           NOT NULL DEFAULT 1,
        IntentosFallidos   INT           NOT NULL DEFAULT 0,
        DVH                INT           NULL,
        FechaActualizacion DATETIME      NOT NULL DEFAULT GETDATE()
    );
    PRINT 'Tabla Usuario_Seguridad (espejo de integridad) creada.';
END
ELSE
    PRINT 'Tabla Usuario_Seguridad ya existe — sin cambios.';
GO

-- PlanSuscripcion
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PlanSuscripcion')
BEGIN
    CREATE TABLE PlanSuscripcion (
        IdPlan        INT            IDENTITY(1,1) PRIMARY KEY,
        Nombre        NVARCHAR(100)  NOT NULL,
        Precio        DECIMAL(10, 2) NOT NULL DEFAULT 0,
        Estado        BIT            NOT NULL DEFAULT 1
    );
    PRINT 'Tabla PlanSuscripcion creada.';
END
ELSE
    PRINT 'Tabla PlanSuscripcion ya existe — sin cambios.';
GO

-- Permiso (T04 Composite — EsFamilia discrimina Familia vs Patente)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Permiso')
BEGIN
    CREATE TABLE Permiso (
        IdPermiso       INT           IDENTITY(1,1) PRIMARY KEY,
        Nombre          NVARCHAR(100) NOT NULL,
        NombreMenu      NVARCHAR(100) NULL,
        TipoComponente  NVARCHAR(100) NULL,
        Estado          BIT           NOT NULL DEFAULT 1,
        EsFamilia       BIT           NOT NULL DEFAULT 0,
        EsRol           BIT           NOT NULL DEFAULT 0
    );
    PRINT 'Tabla Permiso creada.';
END
ELSE
BEGIN
    -- Si ya existe, asegurar que EsFamilia esté presente (migración v6.0)
    IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_NAME = 'Permiso' AND COLUMN_NAME = 'EsFamilia')
    BEGIN
        ALTER TABLE Permiso ADD EsFamilia BIT NOT NULL DEFAULT 0;
        PRINT 'Columna EsFamilia agregada a Permiso (migración).';
    END
    -- EsRol: marca los nodos-rol del Composite (migración v7.0 — T04)
    IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
                   WHERE TABLE_NAME = 'Permiso' AND COLUMN_NAME = 'EsRol')
    BEGIN
        ALTER TABLE Permiso ADD EsRol BIT NOT NULL DEFAULT 0;
        PRINT 'Columna EsRol agregada a Permiso (migración).';
    END
END
GO

-- Idioma (T05 Multiidioma)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Idioma')
BEGIN
    CREATE TABLE Idioma (
        IdIdioma  INT IDENTITY(1,1) PRIMARY KEY,
        Codigo    VARCHAR(5)    NOT NULL,
        Nombre    NVARCHAR(50)  NOT NULL,
        Activo    BIT           NOT NULL DEFAULT 1,
        EsDefault BIT           NOT NULL DEFAULT 0,
        CONSTRAINT UQ_Idioma_Codigo UNIQUE (Codigo)
    );
    PRINT 'Tabla Idioma creada.';
END
ELSE
    PRINT 'Tabla Idioma ya existe — sin cambios.';
GO

-- Control (claves de traducción — T05)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Control')
BEGIN
    CREATE TABLE Control (
        IdControl  INT IDENTITY(1,1) PRIMARY KEY,
        Clave      VARCHAR(100) NOT NULL,
        Formulario VARCHAR(50)  NOT NULL DEFAULT 'General',
        CONSTRAINT UQ_Control_Clave UNIQUE (Clave)
    );
    PRINT 'Tabla Control creada.';
END
ELSE
    PRINT 'Tabla Control ya existe — sin cambios.';
GO

-- ============================================================
-- TABLAS CON FK
-- ============================================================

-- Bitacora (sistema — refs Usuario)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Bitacora')
BEGIN
    CREATE TABLE Bitacora (
        Id         INT            IDENTITY(1,1) PRIMARY KEY,
        fecha      DATETIME       NOT NULL DEFAULT GETDATE(),
        usuario    INT            NULL REFERENCES Usuario(IdUsuario),
        modulo     NVARCHAR(100)  NULL,
        actividad  NVARCHAR(200)  NULL,
        detalle    NVARCHAR(1000) NULL,
        criticidad INT            NOT NULL DEFAULT 0,
        ip         NVARCHAR(50)   NULL
    );
    PRINT 'Tabla Bitacora creada.';
END
ELSE
    PRINT 'Tabla Bitacora ya existe — sin cambios.';
GO

-- Empleado (refs Usuario — FK nullable: empleado puede no tener usuario del sistema)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Empleado')
BEGIN
    CREATE TABLE Empleado (
        IdEmpleado   INT           IDENTITY(1,1) PRIMARY KEY,
        Nombre       NVARCHAR(100) NOT NULL,
        Apellido     NVARCHAR(100) NOT NULL,
        DNI          NVARCHAR(200) NOT NULL,  -- T03: almacena el DNI CIFRADO (AES Base64)
        Email        NVARCHAR(200) NULL,
        FechaIngreso DATETIME      NOT NULL DEFAULT GETDATE(),
        Puesto       NVARCHAR(100) NULL,
        Legajo       NVARCHAR(50)  NULL,
        IdUsuario    INT           NULL REFERENCES Usuario(IdUsuario),
        DVH          INT           NULL              -- T07: dígito verificador horizontal
    );
    PRINT 'Tabla Empleado creada.';
END
ELSE
    PRINT 'Tabla Empleado ya existe — sin cambios.';
GO

-- Cliente (refs PlanSuscripcion)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Cliente')
BEGIN
    CREATE TABLE Cliente (
        IdCliente   INT           IDENTITY(1,1) PRIMARY KEY,
        Nombre      NVARCHAR(100) NOT NULL,
        Apellido    NVARCHAR(100) NOT NULL,
        DNI         NVARCHAR(200) NOT NULL,  -- T03: almacena el DNI CIFRADO (AES Base64)
        Email       NVARCHAR(200) NULL,
        IdPlan      INT           NULL REFERENCES PlanSuscripcion(IdPlan),
        FechaAlta   DATETIME      NOT NULL DEFAULT GETDATE(),
        Activo      BIT           NOT NULL DEFAULT 1,
        DVH         INT           NULL              -- T07: dígito verificador horizontal
    );
    PRINT 'Tabla Cliente creada.';
END
ELSE
    PRINT 'Tabla Cliente ya existe — sin cambios.';
GO





-- BitacoraNegocio (eventos de negocio — refs Usuario, Pedido, Prenda, Cliente)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'BitacoraNegocio')
BEGIN
    CREATE TABLE BitacoraNegocio (
        IdEvento    INT           IDENTITY(1,1) PRIMARY KEY,
        Fecha       DATETIME      NOT NULL DEFAULT GETDATE(),
        Tipo        NVARCHAR(100) NOT NULL,
        IdUsuario   INT           NULL REFERENCES Usuario(IdUsuario),
        IdReserva     INT           NULL,
        IdExperiencia INT           NULL,
        IdCliente   INT           NULL REFERENCES Cliente(IdCliente),
        Descripcion NVARCHAR(500) NOT NULL
    );
    PRINT 'Tabla BitacoraNegocio creada.';
END
ELSE
    PRINT 'Tabla BitacoraNegocio ya existe — sin cambios.';
GO

-- RolPermiso (asignación PLANA rol→patente) — LEGACY / SOLO SEED-BOOTSTRAP.
-- Se usa únicamente para sembrar el árbol: desde estas asignaciones se generan los nodos-rol y
-- las aristas de [PermisoRelacion], que es la ÚNICA fuente de verdad de autorización en runtime.
-- El sistema NO escribe esta tabla en runtime y solo la lee en fallbacks para BDs sin migrar.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'RolPermiso')
BEGIN
    CREATE TABLE RolPermiso (
        Rol       NVARCHAR(100) NOT NULL,
        IdPermiso INT           NOT NULL REFERENCES Permiso(IdPermiso),
        CONSTRAINT PK_RolPermiso PRIMARY KEY (Rol, IdPermiso)
    );
    PRINT 'Tabla RolPermiso creada.';
END
ELSE
    PRINT 'Tabla RolPermiso ya existe — sin cambios.';
GO

-- PermisoRelacion (árbol Composite padre → hijo — T04)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'PermisoRelacion')
BEGIN
    CREATE TABLE PermisoRelacion (
        IdPadre INT NOT NULL REFERENCES Permiso(IdPermiso),
        IdHijo  INT NOT NULL REFERENCES Permiso(IdPermiso),
        CONSTRAINT PK_PermisoRelacion PRIMARY KEY (IdPadre, IdHijo)
    );
    PRINT 'Tabla PermisoRelacion creada.';
END
ELSE
    PRINT 'Tabla PermisoRelacion ya existe — sin cambios.';
GO

-- Traduccion (PK compuesta — T05)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Traduccion')
BEGIN
    CREATE TABLE Traduccion (
        IdControl INT            NOT NULL REFERENCES Control(IdControl),
        IdIdioma  INT            NOT NULL REFERENCES Idioma(IdIdioma),
        Texto     NVARCHAR(1000) NOT NULL DEFAULT '',
        CONSTRAINT PK_Traduccion PRIMARY KEY (IdControl, IdIdioma)
    );
    PRINT 'Tabla Traduccion creada.';
END
ELSE
    PRINT 'Tabla Traduccion ya existe — sin cambios.';
GO

-- HistorialUsuario (snapshots de cambios de usuarios — T06)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'HistorialUsuario')
BEGIN
    CREATE TABLE HistorialUsuario (
        IdVersion    INT           IDENTITY(1,1) PRIMARY KEY,
        IdUsuario    INT           NOT NULL REFERENCES Usuario(IdUsuario),
        Fecha        DATETIME      NOT NULL DEFAULT GETDATE(),
        Actor        NVARCHAR(100) NOT NULL,
        Detalle      NVARCHAR(500) NOT NULL,
        UsernameSnap NVARCHAR(100) NOT NULL,
        ClaveSnap    NVARCHAR(500) NOT NULL,
        EstadoSnap   BIT           NOT NULL,
        IntentosSnap INT           NOT NULL
    );
    PRINT 'Tabla HistorialUsuario creada.';
END
ELSE
    PRINT 'Tabla HistorialUsuario ya existe — sin cambios.';
GO

-- T06 (revisión) — Snapshots de datos administrativos NO sensibles en el Historial de Cambios.
-- El historial pasa a versionar nombre/apellido/fecha nac./email (además del username);
-- la clave queda solo como trazabilidad interna y NUNCA se muestra ni se restaura.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='HistorialUsuario' AND COLUMN_NAME='NombreSnap')
    ALTER TABLE HistorialUsuario ADD NombreSnap NVARCHAR(100) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='HistorialUsuario' AND COLUMN_NAME='ApellidoSnap')
    ALTER TABLE HistorialUsuario ADD ApellidoSnap NVARCHAR(100) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='HistorialUsuario' AND COLUMN_NAME='FechaNacSnap')
    ALTER TABLE HistorialUsuario ADD FechaNacSnap DATE NULL;
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='HistorialUsuario' AND COLUMN_NAME='EmailSnap')
    ALTER TABLE HistorialUsuario ADD EmailSnap NVARCHAR(200) NULL;
GO
PRINT 'HistorialUsuario: columnas de snapshot administrativo verificadas.';
GO

-- HistorialIntegridad (historial de verificaciones de integridad DV — T07)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'HistorialIntegridad')
BEGIN
    CREATE TABLE HistorialIntegridad (
        Id                INT          IDENTITY(1,1) PRIMARY KEY,
        NombreTabla       VARCHAR(100) NOT NULL,
        DVVAlmacenado     INT          NULL,
        DVVCalculado      INT          NOT NULL,
        Resultado         BIT          NOT NULL,
        FilasCorruptas    INT          NOT NULL DEFAULT 0,
        FechaVerificacion DATETIME     NOT NULL DEFAULT GETDATE(),
        DisparadoPor      VARCHAR(50)  NOT NULL
            CONSTRAINT CHK_HistInteg_Origen CHECK (DisparadoPor IN ('Arranque', 'Timer', 'Manual'))
    );
    PRINT 'Tabla HistorialIntegridad creada.';
END
ELSE
    PRINT 'Tabla HistorialIntegridad ya existe — sin cambios.';
GO

-- ============================================================
-- SEEDS INICIALES
-- ============================================================

-- Idiomas (ES, EN, RU)
INSERT INTO Idioma (Codigo, Nombre, Activo, EsDefault)
SELECT v.Codigo, v.Nombre, v.Activo, v.EsDefault
FROM (VALUES
    ('ES', N'Español', 1, 1),
    ('EN', N'English', 1, 0),
    ('PT', N'Português', 1, 0),
    ('RU', N'Русский', 1, 0)
) AS v(Codigo, Nombre, Activo, EsDefault)
WHERE NOT EXISTS (SELECT 1 FROM Idioma WHERE Codigo = v.Codigo);
PRINT 'Idiomas inicializados (ES, EN, RU).';
GO

-- DVV inicial para la tabla Usuario (en 0 — recalcular desde la app)
IF NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Usuario')
BEGIN
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo)
    VALUES ('Usuario', 0, GETDATE());
    PRINT 'DVV inicial insertado para tabla Usuario.';
END
GO

-- DVH = 0 para usuarios existentes sin DVH
UPDATE Usuario SET DVH = 0 WHERE DVH IS NULL;
GO

-- IdIdioma = ES para usuarios existentes sin preferencia
UPDATE Usuario SET IdIdioma = 'ES' WHERE IdIdioma IS NULL;
GO

-- RF-10 — Baja lógica de usuarios (archivado) + purga diferida.
-- Activo:    1=activo, 0=archivado (no puede loguear ni aparece en la lista).
-- FechaBaja: cuándo se archivó (la purga física solo aplica a archivados con >1 año).
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='Activo')
BEGIN
    ALTER TABLE Usuario ADD Activo BIT NOT NULL DEFAULT 1;
    PRINT 'Columna Activo agregada a Usuario (RF-10 baja lógica).';
END
ELSE
    PRINT 'Usuario.Activo ya existe — sin cambios.';
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='FechaBaja')
BEGIN
    ALTER TABLE Usuario ADD FechaBaja DATETIME NULL;
    PRINT 'Columna FechaBaja agregada a Usuario (RF-10 purga diferida).';
END
ELSE
    PRINT 'Usuario.FechaBaja ya existe — sin cambios.';
GO
-- Usuarios existentes quedan activos por defecto.
UPDATE Usuario SET Activo = 1 WHERE Activo IS NULL;
GO

-- Bloqueo de login PROGRESIVO (Etapa 3): escalado temporal de bloqueos por intentos fallidos.
-- CantidadBloqueos: cuántas veces se bloqueó la cuenta (define la duración: 1/5/15/60 min).
-- FechaBloqueo:     instante del último bloqueo (para calcular cuándo expira). NULL = no bloqueada
--                   por tiempo (o bloqueo manual del admin, que no auto-expira).
-- NO forman parte del DVH: son metadata operativa anti-fuerza-bruta, no identidad protegida.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='CantidadBloqueos')
BEGIN
    ALTER TABLE Usuario ADD CantidadBloqueos INT NOT NULL DEFAULT 0;
    PRINT 'Columna CantidadBloqueos agregada a Usuario (bloqueo progresivo).';
END
ELSE
    PRINT 'Usuario.CantidadBloqueos ya existe — sin cambios.';
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='FechaBloqueo')
BEGIN
    ALTER TABLE Usuario ADD FechaBloqueo DATETIME NULL;
    PRINT 'Columna FechaBloqueo agregada a Usuario (bloqueo progresivo).';
END
ELSE
    PRINT 'Usuario.FechaBloqueo ya existe — sin cambios.';
GO
-- Cambio de clave OBLIGATORIO en el primer login tras un alta o un reset de contraseña.
-- RequiereCambioClave = 1 mientras la cuenta tenga una clave temporal/generada que el usuario
-- todavía no reemplazó. NO forma parte del DVH (metadata operativa, no identidad protegida).
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='RequiereCambioClave')
BEGIN
    ALTER TABLE Usuario ADD RequiereCambioClave BIT NOT NULL DEFAULT 0;
    PRINT 'Columna RequiereCambioClave agregada a Usuario (cambio de clave obligatorio).';
END
ELSE
    PRINT 'Usuario.RequiereCambioClave ya existe — sin cambios.';
GO
UPDATE Usuario SET CantidadBloqueos = 0 WHERE CantidadBloqueos IS NULL;
GO

-- ABM (revisión) — Datos administrativos NO sensibles del usuario (nombre, apellido,
-- fecha de nacimiento, email). Editables desde Administración de Usuarios y versionados
-- por el Historial de Cambios. NO entran al DVH (metadata administrativa).
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='Nombre')
    ALTER TABLE Usuario ADD Nombre NVARCHAR(100) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='Apellido')
    ALTER TABLE Usuario ADD Apellido NVARCHAR(100) NULL;
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='FechaNacimiento')
    ALTER TABLE Usuario ADD FechaNacimiento DATE NULL;
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='Usuario' AND COLUMN_NAME='Email')
    ALTER TABLE Usuario ADD Email NVARCHAR(200) NULL;
GO
PRINT 'Usuario: columnas de datos administrativos (Nombre/Apellido/FechaNacimiento/Email) verificadas.';
GO

-- Completar datos administrativos de los usuarios semilla que estén vacíos (idempotente).
UPDATE u SET u.Nombre = v.Nombre, u.Apellido = v.Apellido, u.Email = v.Email, u.FechaNacimiento = v.FechaNac
FROM Usuario u
JOIN (VALUES
    ('admin',       N'Admin',     N'Sistema',  'admin@experiencehub.com',       '1985-01-15'),
    ('vendedor',    N'Valentina', N'Bolívar',  'vendedor@experiencehub.com',    '1995-06-20'),
    ('operador',    N'Oscar',     N'Pérez',    'operador@experiencehub.com',    '1990-03-10'),
    ('auditor',     N'Ana',       N'Díaz',     'auditor@experiencehub.com',     '1988-09-05'),
    ('gcomercial',  N'Gabriel',   N'Morán',    'gcomercial@experiencehub.com',  '1983-11-25'),
    ('ginventario', N'Gisela',    N'Ortiz',    'ginventario@experiencehub.com', '1986-07-30'),
    ('logistico',   N'Lucas',     N'Gómez',    'logistico@experiencehub.com',   '1992-02-18')
) AS v(Username, Nombre, Apellido, Email, FechaNac) ON u.Username = v.Username
WHERE u.Nombre IS NULL AND u.Apellido IS NULL;
GO

-- ============================================================
-- Etapa 4 — Permisos a nivel de CONTROL (mapeo patente ↔ control de un formulario)
-- ============================================================
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ControlMapeado')
BEGIN
    CREATE TABLE ControlMapeado (
        IdControlMapeado INT           IDENTITY(1,1) PRIMARY KEY,
        IdPermiso        INT           NOT NULL,
        Formulario       NVARCHAR(100) NOT NULL,
        NombreControl    NVARCHAR(100) NOT NULL,
        CONSTRAINT FK_ControlMapeado_Permiso FOREIGN KEY (IdPermiso) REFERENCES Permiso(IdPermiso),
        CONSTRAINT UQ_ControlMapeado UNIQUE (Formulario, NombreControl)
    );
    PRINT 'Tabla ControlMapeado creada (Etapa 4 - permisos por control).';
END
ELSE
    PRINT 'Tabla ControlMapeado ya existe — sin cambios.';
GO

-- Seed inicial: mapea cada patente con NombreMenu al item de menu correspondiente del Menu
-- principal, como punto de partida coherente con la visibilidad actual. Idempotente.
INSERT INTO ControlMapeado (IdPermiso, Formulario, NombreControl)
SELECT p.IdPermiso, v.Formulario, v.NombreControl
FROM (VALUES
    ('mnuPrendas',           'Menu', 'prendasToolStripMenuItem'),
    ('mnuClientes',          'Menu', 'clientesToolStripMenuItem'),
    ('mnuPlanSuscripciones', 'Menu', 'planesToolStripMenuItem'),
    ('mnuPedidosVenta',      'Menu', 'pedidosVentaToolStripMenuItem'),
    ('mnuPedidosRealizados', 'Menu', 'pedidosRealizadosToolStripMenuItem'),
    ('mnuUsuarios',          'Menu', 'usuariosToolStripMenuItem'),
    ('mnuAuditoria',         'Menu', 'bitacoraToolStripMenuItem')
) AS v(NombreMenu, Formulario, NombreControl)
INNER JOIN Permiso p ON p.NombreMenu = v.NombreMenu
                    AND ISNULL(p.EsFamilia,0) = 0 AND ISNULL(p.EsRol,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM ControlMapeado x
                  WHERE x.Formulario = v.Formulario AND x.NombreControl = v.NombreControl);
PRINT 'Seed de ControlMapeado (mapeos de menu) aplicado.';
GO

-- Claves de emergencia (1 solo uso) para autodesbloqueo de un Administrador.
-- Hasheadas (PBKDF2); el .txt con las claves en texto plano es la copia del admin.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'ClaveRecuperacion')
BEGIN
    CREATE TABLE ClaveRecuperacion (
        IdClave       INT           IDENTITY(1,1) PRIMARY KEY,
        ClaveHash     NVARCHAR(500) NOT NULL,
        Usada         BIT           NOT NULL DEFAULT 0,
        UsadaPor      NVARCHAR(100) NULL,
        FechaUso      DATETIME      NULL,
        FechaCreacion DATETIME      NOT NULL DEFAULT GETDATE()
    );
    PRINT 'Tabla ClaveRecuperacion creada (claves de emergencia).';
END
ELSE
    PRINT 'Tabla ClaveRecuperacion ya existe — sin cambios.';
GO

-- Preferencia (preferencias de UI por usuario: fuente, tamaño, tema, formato de fecha…).
-- ON DELETE CASCADE: al purgar físicamente un usuario, su fila de preferencias se borra sola.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = 'Preferencia')
BEGIN
    CREATE TABLE Preferencia (
        IdUsuario      INT          NOT NULL PRIMARY KEY,
        FuenteFamilia  NVARCHAR(50) NULL,
        FuenteTamano   VARCHAR(10)  NULL,
        Tema           VARCHAR(20)  NULL,
        FormatoFecha   VARCHAR(20)  NULL,
        Notificaciones BIT          NULL,
        CONSTRAINT FK_Preferencia_Usuario FOREIGN KEY (IdUsuario)
            REFERENCES Usuario(IdUsuario) ON DELETE CASCADE
    );
    PRINT 'Tabla Preferencia creada.';
END
ELSE
    PRINT 'Tabla Preferencia ya existe — sin cambios.';
GO

-- ============================================================
-- MIGRACIÓN COMPOSITE (T04)
-- Genera nodos Familia desde TipoComponente si no existen aún.
-- ============================================================

IF NOT EXISTS (SELECT 1 FROM Permiso WHERE EsFamilia = 1)
BEGIN
    DECLARE @mapa TABLE (Grupo NVARCHAR(100), IdFamilia INT);

    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia)
    OUTPUT INSERTED.Nombre, INSERTED.IdPermiso INTO @mapa (Grupo, IdFamilia)
    SELECT DISTINCT
        TipoComponente,
        TipoComponente,
        TipoComponente,
        1,
        1
    FROM Permiso
    WHERE TipoComponente IS NOT NULL
      AND LTRIM(RTRIM(TipoComponente)) <> ''
      AND EsFamilia = 0;

    INSERT INTO PermisoRelacion (IdPadre, IdHijo)
    SELECT m.IdFamilia, p.IdPermiso
    FROM   Permiso p
    INNER JOIN @mapa m ON p.TipoComponente = m.Grupo
    WHERE  p.EsFamilia = 0;

    PRINT 'Árbol Composite generado desde grupos TipoComponente.';
END
ELSE
    PRINT 'Árbol Composite ya inicializado — sin cambios.';
GO

-- ============================================================
-- MIGRACIÓN COMPOSITE (T04) — Roles como NODOS del árbol
-- A partir de v7.0 [PermisoRelacion] es la única fuente de verdad de la
-- composición. Se crea un nodo-rol por cada rol de [RolPermiso] y se migran
-- las asignaciones planas a aristas rol→permiso.
-- ============================================================

-- Crear nodo-rol faltante por cada rol existente en RolPermiso
INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
SELECT DISTINCT rp.Rol, rp.Rol, 'Rol', 1, 1, 1
FROM   RolPermiso rp
WHERE  NOT EXISTS (SELECT 1 FROM Permiso p WHERE p.Nombre = rp.Rol AND p.EsRol = 1);

-- Migrar asignaciones planas a aristas Composite (idempotente)
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT pr.IdPermiso, rp.IdPermiso
FROM   RolPermiso rp
INNER JOIN Permiso pr ON pr.Nombre = rp.Rol AND pr.EsRol = 1 AND pr.IdPermiso <> rp.IdPermiso
WHERE  NOT EXISTS (SELECT 1 FROM PermisoRelacion x
                   WHERE x.IdPadre = pr.IdPermiso AND x.IdHijo = rp.IdPermiso);
PRINT 'Nodos-rol y aristas rol→permiso migrados (T04 v7.0).';
GO

-- ============================================================
-- JERARQUÍA DE ROLES (T04) — roles nuevos con vistas + rol-dentro-de-rol
-- Idempotente. Crea los nodos-rol nuevos, les asigna sus patentes (vistas)
-- propias y arma las aristas rol→rol para que el padre HEREDE recursivamente
-- las vistas del hijo (demostración real del Composite con jerarquía de roles).
--
--   Auditor                                → Auditoría
--   GerenteComercial  ⊃ Vendedor           → (Vendedor) + Pedidos Realizados
--   EncargadoDeStock  ⊃ OperadorLogistico  → (despacho) + Prendas + Stock
--   GerenteInventario ⊃ EncargadoDeStock   → (lo anterior) + Categorías + Outfits
-- ============================================================

-- 1) Nodos-rol para los roles nuevos (si faltan).
INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
SELECT v.Rol, v.Rol, 'Rol', 1, 1, 1
FROM (VALUES
    ('Auditor'), ('GerenteComercial'), ('OperadorLogistico'),
    ('EncargadoDeStock'), ('GerenteInventario')
) AS v(Rol)
WHERE NOT EXISTS (SELECT 1 FROM Permiso p WHERE p.Nombre = v.Rol AND p.EsRol = 1);
GO

-- 2) Patentes PROPIAS (vistas directas) de cada rol nuevo (aristas rol→patente).
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT rol.IdPermiso, pat.IdPermiso
FROM (VALUES
    ('Auditor',           'mnuAuditoria'),
    ('GerenteComercial',  'mnuPedidosRealizados'),
    ('OperadorLogistico', 'mnuPedidosRealizados'),
    ('EncargadoDeStock',  'mnuPrendas'),
    ('EncargadoDeStock',  'mnuStock'),
    ('GerenteInventario', 'mnuCategorias'),
    ('GerenteInventario', 'mnuOutfits')
) AS v(Rol, NombreMenu)
INNER JOIN Permiso rol ON rol.Nombre = v.Rol AND rol.EsRol = 1
INNER JOIN Permiso pat ON pat.NombreMenu = v.NombreMenu
                       AND ISNULL(pat.EsFamilia,0) = 0 AND ISNULL(pat.EsRol,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x
                  WHERE x.IdPadre = rol.IdPermiso AND x.IdHijo = pat.IdPermiso);
GO

-- 3) Jerarquía rol→rol: el padre hereda recursivamente las vistas del hijo.
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT padre.IdPermiso, hijo.IdPermiso
FROM (VALUES
    ('GerenteComercial',  'Vendedor'),
    ('EncargadoDeStock',  'OperadorLogistico'),
    ('GerenteInventario', 'EncargadoDeStock')
) AS v(Padre, Hijo)
INNER JOIN Permiso padre ON padre.Nombre = v.Padre AND padre.EsRol = 1
INNER JOIN Permiso hijo  ON hijo.Nombre  = v.Hijo  AND hijo.EsRol  = 1
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x
                  WHERE x.IdPadre = padre.IdPermiso AND x.IdHijo = hijo.IdPermiso);
GO

-- ============================================================
-- USUARIOS DEMO DE LOS ROLES NUEVOS + SUPERVISOR COMPUESTO
-- Idempotente. Crea un usuario por rol nuevo (claves en Contraseñas.txt) y convierte a
-- Supervisor en rol COMPUESTO (Supervisor ⊃ Vendedor) conservando su Auditoría propia:
-- mismos permisos efectivos que antes, pero ahora obtenidos por HERENCIA (no copiados).
-- Las claves se guardan hasheadas (PBKDF2). Texto plano: usuario1! (ver Contraseñas.txt).
-- ============================================================

INSERT INTO Usuario (Username, Clave, Rol, Perfil, Estado, IntentosFallidos, DVH, IdIdioma, Activo)
SELECT v.Username, v.Clave, v.Rol, v.Perfil, 1, 0, 0, 'ES', 1
FROM (VALUES
  ('auditor',     'SmnGp5hqSC+FXdbLiccYieNpC6vEaWn6nVpgZFrlyyeOXqx8yTjJYOgaw+oXAP7B', 'Auditor',           'Auditor'),
  ('gcomercial',  '1KWgyl8MkMcuisigf4fRBDb2f803LIsA/hvfKpzfwcMbRboUiS5CwuvFQq64GJft', 'GerenteComercial',  'GerenteComercial'),
  ('ginventario', 'G89lxogCulMeAK+WA5rNHSyWpuz5QKF/DBH8PSfiPbUv5SBKStFVQYXylikq+OMw', 'GerenteInventario', 'GerenteInventario'),
  ('encargado',   'H9LyJ5OBv0m2atrETHrimO5mBcVpKLn46uy/hiTgw4130wCo2H7/sgqAoZ/zroA8', 'EncargadoDeStock',  'EncargadoDeStock'),
  ('logistico',   'U3g703lDqDJfLgaXpOaNiAQpDOaBSq1LUMzEu3X7x8hh6097jTcMUNAsPfl1SCVG', 'OperadorLogistico', 'OperadorLogistico')
) AS v(Username, Clave, Rol, Perfil)
WHERE NOT EXISTS (SELECT 1 FROM Usuario u WHERE u.Username = v.Username);
PRINT 'Usuarios demo de roles nuevos inicializados.';
GO

-- Supervisor → COMPUESTO: se quitan las patentes de Vendedor asignadas directo (quedan por
-- herencia) y se agrega la arista Supervisor → Vendedor; conserva su Auditoría propia.
DELETE r FROM PermisoRelacion r
JOIN Permiso sup ON sup.IdPermiso = r.IdPadre AND sup.Nombre = 'Supervisor' AND sup.EsRol = 1
JOIN Permiso pat ON pat.IdPermiso = r.IdHijo
                AND pat.NombreMenu IN ('mnuPrendas','mnuClientes','mnuPlanSuscripciones','mnuPedidosVenta');
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT sup.IdPermiso, ven.IdPermiso
FROM Permiso sup JOIN Permiso ven ON ven.Nombre = 'Vendedor' AND ven.EsRol = 1
WHERE sup.Nombre = 'Supervisor' AND sup.EsRol = 1
  AND NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = sup.IdPermiso AND x.IdHijo = ven.IdPermiso);
PRINT 'Supervisor convertido en rol compuesto (Supervisor → Vendedor).';
GO

-- Si se insertaron usuarios nuevos en una BD ya inicializada, resetear el DV para que la app
-- lo recalcule limpio en el próximo arranque (evita una falsa alarma de integridad por mezcla).
IF EXISTS (SELECT 1 FROM Usuario WHERE Username IN ('auditor','gcomercial','ginventario','encargado','logistico') AND DVH = 0)
   AND EXISTS (SELECT 1 FROM Usuario WHERE DVH <> 0)
BEGIN
    UPDATE Usuario SET DVH = 0;
    UPDATE DVVertical SET DVV = 0 WHERE NombreTabla = 'Usuario';
    PRINT 'DV de Usuario reseteado para recálculo en el próximo arranque.';
END
GO

-- ============================================================
-- Simplificación de Permisos — ELIMINAR FAMILIAS del árbol Composite (revisión)
-- Los permisos (patentes) son un catálogo fijo y las FAMILIAS se retiran de la experiencia.
-- (1) Se materializan las relaciones Rol→Patente alcanzables a través de familias (por si un
--     usuario había anidado familias dentro de roles), (2) se quitan las aristas que tocan
--     familias y (3) se desactivan los nodos Familia. El anidamiento Rol→Rol se preserva
--     (el patrón Composite sigue vigente). Idempotente.
-- ============================================================
IF EXISTS (SELECT 1 FROM Permiso WHERE ISNULL(EsFamilia,0)=1 AND ISNULL(EsRol,0)=0 AND Estado=1)
BEGIN
    ;WITH Arbol AS (
        SELECT r.IdPermiso AS IdRol, pr.IdHijo AS IdNodo
        FROM Permiso r
        JOIN PermisoRelacion pr ON pr.IdPadre = r.IdPermiso
        WHERE r.EsRol = 1
        UNION ALL
        SELECT a.IdRol, pr.IdHijo
        FROM Arbol a
        JOIN Permiso n ON n.IdPermiso = a.IdNodo AND ISNULL(n.EsFamilia,0)=1 AND ISNULL(n.EsRol,0)=0
        JOIN PermisoRelacion pr ON pr.IdPadre = a.IdNodo
    )
    INSERT INTO PermisoRelacion (IdPadre, IdHijo)
    SELECT DISTINCT a.IdRol, a.IdNodo
    FROM Arbol a
    JOIN Permiso p ON p.IdPermiso = a.IdNodo AND ISNULL(p.EsFamilia,0)=0 AND ISNULL(p.EsRol,0)=0
    WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre=a.IdRol AND x.IdHijo=a.IdNodo)
    OPTION (MAXRECURSION 50);

    DELETE r FROM PermisoRelacion r
    JOIN Permiso p ON (p.IdPermiso = r.IdPadre OR p.IdPermiso = r.IdHijo)
    WHERE ISNULL(p.EsFamilia,0)=1 AND ISNULL(p.EsRol,0)=0;

    UPDATE Permiso SET Estado = 0 WHERE ISNULL(EsFamilia,0)=1 AND ISNULL(EsRol,0)=0;

    PRINT 'Familias eliminadas del Composite: roles aplanados a Rol->Patente.';
END
ELSE
    PRINT 'No hay familias activas — árbol ya aplanado.';
GO

-- ============================================================
-- MIGRACIONES INCREMENTALES
-- ============================================================

-- T03 — Preparar DNI para almacenar el valor CIFRADO (AES Base64 ~44 chars).
-- 1) Quitar la constraint UNIQUE sobre DNI: el cifrado usa IV aleatorio (mismo DNI →
--    distinto texto), por lo que la unicidad a nivel BD ya no aplica. La unicidad se
--    valida en la capa de negocio (DAL.Cliente/Empleado.ExisteDNI, descifrando).
DECLARE @uqCli SYSNAME = (SELECT TOP 1 tc.CONSTRAINT_NAME
    FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
    JOIN INFORMATION_SCHEMA.CONSTRAINT_COLUMN_USAGE ccu ON tc.CONSTRAINT_NAME=ccu.CONSTRAINT_NAME
    WHERE tc.CONSTRAINT_TYPE='UNIQUE' AND tc.TABLE_NAME='Cliente' AND ccu.COLUMN_NAME='DNI');
IF @uqCli IS NOT NULL EXEC('ALTER TABLE Cliente DROP CONSTRAINT ' + @uqCli);

DECLARE @uqEmp SYSNAME = (SELECT TOP 1 tc.CONSTRAINT_NAME
    FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS tc
    JOIN INFORMATION_SCHEMA.CONSTRAINT_COLUMN_USAGE ccu ON tc.CONSTRAINT_NAME=ccu.CONSTRAINT_NAME
    WHERE tc.CONSTRAINT_TYPE='UNIQUE' AND tc.TABLE_NAME='Empleado' AND ccu.COLUMN_NAME='DNI');
IF @uqEmp IS NOT NULL EXEC('ALTER TABLE Empleado DROP CONSTRAINT ' + @uqEmp);
GO

-- 2) Ensanchar la columna para el texto cifrado.
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
           WHERE TABLE_NAME='Cliente' AND COLUMN_NAME='DNI' AND CHARACTER_MAXIMUM_LENGTH < 200)
BEGIN
    ALTER TABLE Cliente ALTER COLUMN DNI NVARCHAR(200) NOT NULL;
    PRINT 'Cliente.DNI ensanchado a NVARCHAR(200) (cifrado T03).';
END
GO
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
           WHERE TABLE_NAME='Empleado' AND COLUMN_NAME='DNI' AND CHARACTER_MAXIMUM_LENGTH < 200)
BEGIN
    ALTER TABLE Empleado ALTER COLUMN DNI NVARCHAR(200) NOT NULL;
    PRINT 'Empleado.DNI ensanchado a NVARCHAR(200) (cifrado T03).';
END
GO

-- T07 — Columna DVH (dígito verificador horizontal) en Cliente y Empleado.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='Cliente' AND COLUMN_NAME='DVH')
BEGIN
    ALTER TABLE Cliente ADD DVH INT NULL;
    PRINT 'Columna DVH agregada a Cliente (T07).';
END
GO
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME='Empleado' AND COLUMN_NAME='DVH')
BEGIN
    ALTER TABLE Empleado ADD DVH INT NULL;
    PRINT 'Columna DVH agregada a Empleado (T07).';
END
GO

-- FechaVencimiento en Cliente (suscripción con fecha de vencimiento)
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME = 'Cliente' AND COLUMN_NAME = 'FechaVencimiento')
BEGIN
    ALTER TABLE Cliente ADD FechaVencimiento DATE NULL;
    PRINT 'Columna FechaVencimiento agregada a Cliente.';
END
ELSE
    PRINT 'FechaVencimiento ya existe en Cliente — sin cambios.';
GO

-- FechaNacimiento en Cliente — OBLIGATORIA (NOT NULL) para validar mayoría de edad.
-- 1) Agregar la columna como NULL si todavía no existe.
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME = 'Cliente' AND COLUMN_NAME = 'FechaNacimiento')
BEGIN
    ALTER TABLE Cliente ADD FechaNacimiento DATE NULL;
    PRINT 'Columna FechaNacimiento agregada a Cliente.';
END
GO
-- 2) Backfill de filas legacy sin fecha (placeholder mayor de edad) para poder imponer NOT NULL.
--    Revisá estos clientes en la app y cargales su fecha real.
UPDATE Cliente SET FechaNacimiento = '1990-01-01' WHERE FechaNacimiento IS NULL;
GO
-- 3) Imponer NOT NULL si la columna todavía admite nulos.
IF EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
           WHERE TABLE_NAME='Cliente' AND COLUMN_NAME='FechaNacimiento' AND IS_NULLABLE='YES')
BEGIN
    ALTER TABLE Cliente ALTER COLUMN FechaNacimiento DATE NOT NULL;
    PRINT 'Cliente.FechaNacimiento ahora es NOT NULL (obligatoria).';
END
ELSE
    PRINT 'Cliente.FechaNacimiento ya es NOT NULL — sin cambios.';
GO

-- Permisos adicionales para Supervisor (mismo acceso que Vendedor + auditoría ya tenía)
INSERT INTO RolPermiso (Rol, IdPermiso)
SELECT r.Rol, p.IdPermiso
FROM (VALUES
    ('Supervisor','mnuPrendas'),
    ('Supervisor','mnuClientes'),
    ('Supervisor','mnuPlanSuscripciones'),
    ('Supervisor','mnuPedidosVenta')
) AS r(Rol, NombreMenu)
JOIN Permiso p ON p.NombreMenu = r.NombreMenu AND ISNULL(p.EsFamilia,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM RolPermiso x WHERE x.Rol = r.Rol AND x.IdPermiso = p.IdPermiso);

-- Regenerar aristas Composite para el nodo Supervisor
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT pr.IdPermiso, rp.IdPermiso
FROM   RolPermiso rp
INNER JOIN Permiso pr ON pr.Nombre = rp.Rol AND pr.EsRol = 1 AND pr.IdPermiso <> rp.IdPermiso
WHERE  NOT EXISTS (SELECT 1 FROM PermisoRelacion x
                   WHERE x.IdPadre = pr.IdPermiso AND x.IdHijo = rp.IdPermiso);
PRINT 'Permisos de Supervisor actualizados (mnuPrendas/mnuClientes/mnuPlanSuscripciones/mnuPedidosVenta).';
GO

-- ============================================================
-- CONSOLIDACIÓN DE ROLES (v8) — decisión de diseño 2da entrega
-- Va AL FINAL de todas las migraciones de roles (después de la última regeneración de
-- aristas desde RolPermiso) para que el estado objetivo no sea sobreescrito. Idempotente.
--   • Inventario — dos operadores con responsabilidades CLARAS, sin duplicados:
--       - OperadorLogistico    → pedidos / despacho       (Ver Pedidos Realizados)
--       - OperadorDeInventario → mantenimiento de prendas (Ver Prendas + Gestionar Stock)
--       - GerenteInventario ⊃ AMBOS                       (+ Categorías + Outfits)
--     Se RETIRAN EncargadoDeStock y ControladorDeStock (eran redundantes con lo anterior).
--   • Comercial — se RETIRA Supervisor; el jefe es GerenteComercial ⊃ Vendedor.
-- ============================================================

-- (a) Asegurar el nodo-rol OperadorDeInventario (por si la BD no lo tenía).
INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
SELECT 'OperadorDeInventario', 'OperadorDeInventario', 'Rol', 1, 1, 1
WHERE NOT EXISTS (SELECT 1 FROM Permiso WHERE Nombre = 'OperadorDeInventario' AND EsRol = 1);
GO

-- (b) OperadorDeInventario: sus patentes propias deben ser EXACTAMENTE Prendas + Stock.
--     Se quita cualquier patente vieja (p. ej. el legacy 'Ver Pedidos Realizados') y se agregan las nuevas.
DELETE r FROM PermisoRelacion r
JOIN Permiso rol ON rol.IdPermiso = r.IdPadre AND rol.Nombre = 'OperadorDeInventario' AND rol.EsRol = 1
JOIN Permiso pat ON pat.IdPermiso = r.IdHijo  AND ISNULL(pat.EsRol,0) = 0
WHERE pat.NombreMenu NOT IN ('mnuPrendas','mnuStock');
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT rol.IdPermiso, pat.IdPermiso
FROM (VALUES ('mnuPrendas'), ('mnuStock')) AS v(NombreMenu)
JOIN Permiso rol ON rol.Nombre = 'OperadorDeInventario' AND rol.EsRol = 1
JOIN Permiso pat ON pat.NombreMenu = v.NombreMenu AND ISNULL(pat.EsFamilia,0) = 0 AND ISNULL(pat.EsRol,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = rol.IdPermiso AND x.IdHijo = pat.IdPermiso);
GO

-- (c) GerenteInventario ⊃ OperadorLogistico + OperadorDeInventario (y se quita la arista vieja a EncargadoDeStock).
DELETE r FROM PermisoRelacion r
JOIN Permiso gi ON gi.IdPermiso = r.IdPadre AND gi.Nombre = 'GerenteInventario' AND gi.EsRol = 1
JOIN Permiso ed ON ed.IdPermiso = r.IdHijo  AND ed.Nombre = 'EncargadoDeStock'  AND ed.EsRol = 1;
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT gi.IdPermiso, h.IdPermiso
FROM (VALUES ('OperadorLogistico'), ('OperadorDeInventario')) AS v(Hijo)
JOIN Permiso gi ON gi.Nombre = 'GerenteInventario' AND gi.EsRol = 1
JOIN Permiso h  ON h.Nombre  = v.Hijo AND h.EsRol = 1
WHERE NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = gi.IdPermiso AND x.IdHijo = h.IdPermiso);
GO

-- (d) Migrar usuarios de los roles que se retiran + normalizar Perfil a código interno.
DECLARE @rolesCambiados INT = 0;
UPDATE Usuario SET Rol = 'OperadorDeInventario', Perfil = 'OperadorDeInventario'
WHERE Rol IN ('EncargadoDeStock','ControladorDeStock') OR Perfil IN ('EncargadoDeStock','ControladorDeStock','Controlador de Stock');
SET @rolesCambiados = @rolesCambiados + @@ROWCOUNT;
UPDATE Usuario SET Rol = 'GerenteComercial', Perfil = 'GerenteComercial'
WHERE Rol = 'Supervisor' OR Perfil = 'Supervisor';
SET @rolesCambiados = @rolesCambiados + @@ROWCOUNT;
-- Normalizar perfiles legacy guardados con el NOMBRE VISIBLE (con espacios) al código interno,
-- para que el switch de dashboard por Perfil y las comparaciones de rol funcionen igual que con los nuevos.
UPDATE Usuario SET Perfil = 'OperadorDeInventario' WHERE Perfil = 'Operador de Inventario';
SET @rolesCambiados = @rolesCambiados + @@ROWCOUNT;
UPDATE Usuario SET Perfil = 'OperadorLogistico' WHERE Perfil = 'Operador Logístico';
SET @rolesCambiados = @rolesCambiados + @@ROWCOUNT;

-- (e) Retirar los roles redundantes: quitar TODAS sus aristas (como padre o como hijo) y desactivar el nodo.
DELETE r FROM PermisoRelacion r
JOIN Permiso p ON (p.IdPermiso = r.IdPadre OR p.IdPermiso = r.IdHijo)
WHERE p.EsRol = 1 AND p.Nombre IN ('EncargadoDeStock','ControladorDeStock','Supervisor');
UPDATE Permiso SET Estado = 0 WHERE EsRol = 1 AND Nombre IN ('EncargadoDeStock','ControladorDeStock','Supervisor');

-- (f) Si cambió el Rol/Perfil de algún usuario, el DVH (que incluye el Rol) quedó desfasado:
--     resetear el DV de Usuario para que la app lo recalcule limpio en el próximo arranque.
IF @rolesCambiados > 0
BEGIN
    UPDATE Usuario SET DVH = 0;
    UPDATE DVVertical SET DVV = 0 WHERE NombreTabla = 'Usuario';
    PRINT 'Roles consolidados; DV de Usuario reseteado para recálculo en el próximo arranque.';
END
PRINT 'Consolidación de roles (v8) aplicada.';
GO


-- ============================================================
-- DATOS DEMO (presentación / pruebas)
-- ------------------------------------------------------------
-- Idempotente: cada bloque sólo inserta si el registro falta.
-- El DNI se guarda en TEXTO PLANO; la app lo tolera (TryDesencriptar
-- acepta registros legacy sin cifrar) y lo muestra tal cual.
-- DVH=0 → recalcular el DV desde la app (Usuarios → Recalcular DV)
-- antes del primer uso para que la verificación de integridad cierre.
-- ============================================================

-- Planes de suscripción
INSERT INTO PlanSuscripcion (Nombre, Precio, Estado)
SELECT v.Nombre, v.Precio, 1
FROM (VALUES
    (N'Básico',   5,  8000.00),
    (N'Estándar', 15, 15000.00),
    (N'Premium',  30, 25000.00)
) AS v(Nombre, Limite, Precio)
WHERE NOT EXISTS (SELECT 1 FROM PlanSuscripcion p WHERE p.Nombre = v.Nombre);
PRINT 'Demo: planes de suscripción.';
GO

-- Empleados (vinculados a los usuarios del sistema por Username)
INSERT INTO Empleado (Nombre, Apellido, DNI, Email, FechaIngreso, Puesto, Legajo, IdUsuario, DVH)
SELECT v.Nombre, v.Apellido, v.DNI, v.Email, GETDATE(), v.Puesto, v.Legajo,
       (SELECT TOP 1 IdUsuario FROM Usuario u WHERE u.Username = v.Username), 0
FROM (VALUES
    (N'Valentina', N'Morana', '33111000', 'vendedor@experiencehub.com', N'Vendedora',           'L-001', 'vendedor'),
    (N'Bruno',     N'Díaz',   '31222000', 'operador@experiencehub.com', N'Operador Inventario', 'L-002', 'operador'),
    (N'Carla',     N'Méndez', '32333000', 'stock@experiencehub.com',    N'Controlador Stock',   'L-003', 'stock')
) AS v(Nombre, Apellido, DNI, Email, Puesto, Legajo, Username)
WHERE NOT EXISTS (SELECT 1 FROM Empleado e WHERE e.Legajo = v.Legajo);
PRINT 'Demo: empleados.';
GO

-- Clientes (todos mayores de edad; FechaNacimiento obligatoria)
INSERT INTO Cliente (Nombre, Apellido, DNI, Email, IdPlan, FechaAlta, FechaNacimiento, Activo, DVH)
SELECT v.Nombre, v.Apellido, v.DNI, v.Email,
       (SELECT TOP 1 IdPlan FROM PlanSuscripcion p WHERE p.Nombre = v.PlanNom),
       GETDATE(), v.FechaNac, 1, 0
FROM (VALUES
    (N'Lucía',  N'Fernández', '30111222', 'lucia.fernandez@mail.com', 'Efectivo',      N'Premium',  CONVERT(date,'1990-03-15')),
    (N'Martín', N'Gómez',     '28999111', 'martin.gomez@mail.com',    'Crédito',       N'Estándar', CONVERT(date,'1985-07-22')),
    (N'Sofía',  N'Rossi',     '35444555', 'sofia.rossi@mail.com',     'Débito',        N'Básico',   CONVERT(date,'1998-11-02')),
    (N'Diego',  N'Paz',       '27333444', 'diego.paz@mail.com',       'Transferencia', N'Estándar', CONVERT(date,'1982-01-30')),
    (N'Camila', N'Torres',    '40222333', 'camila.torres@mail.com',   'Efectivo',      N'Premium',  CONVERT(date,'2001-06-10'))
) AS v(Nombre, Apellido, DNI, Email, MetodoPago, PlanNom, FechaNac)
WHERE NOT EXISTS (SELECT 1 FROM Cliente c WHERE c.Nombre = v.Nombre AND c.Apellido = v.Apellido);
PRINT 'Demo: clientes.';
GO



-- ============================================================
-- ÍNDICES NO-CLUSTERED Y RESTRICCIONES DE INTEGRIDAD
-- Idempotente: solo crea lo que falta. Mejoran los joins por FK y los filtros por fecha,
-- y el CHECK respalda en el motor la prohibición de auto-referencia del árbol Composite.
-- ============================================================

-- Índices sobre columnas FK que NO son la columna LÍDER de su PK (la PK ya indexa su primera
-- columna) y sobre columnas usadas para filtrar/ordenar (fechas).
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Bitacora_fecha' AND object_id = OBJECT_ID('Bitacora'))
    CREATE NONCLUSTERED INDEX IX_Bitacora_fecha ON Bitacora(fecha);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Bitacora_usuario' AND object_id = OBJECT_ID('Bitacora'))
    CREATE NONCLUSTERED INDEX IX_Bitacora_usuario ON Bitacora(usuario);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_BitacoraNegocio_Fecha' AND object_id = OBJECT_ID('BitacoraNegocio'))
    CREATE NONCLUSTERED INDEX IX_BitacoraNegocio_Fecha ON BitacoraNegocio(Fecha);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_PermisoRelacion_IdHijo' AND object_id = OBJECT_ID('PermisoRelacion'))
    CREATE NONCLUSTERED INDEX IX_PermisoRelacion_IdHijo ON PermisoRelacion(IdHijo);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_RolPermiso_IdPermiso' AND object_id = OBJECT_ID('RolPermiso'))
    CREATE NONCLUSTERED INDEX IX_RolPermiso_IdPermiso ON RolPermiso(IdPermiso);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Traduccion_IdIdioma' AND object_id = OBJECT_ID('Traduccion'))
    CREATE NONCLUSTERED INDEX IX_Traduccion_IdIdioma ON Traduccion(IdIdioma);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_HistorialUsuario_IdUsuario' AND object_id = OBJECT_ID('HistorialUsuario'))
    CREATE NONCLUSTERED INDEX IX_HistorialUsuario_IdUsuario ON HistorialUsuario(IdUsuario);
PRINT 'Índices no-clustered verificados/creados.';
GO

-- CHECK anti auto-referencia del árbol Composite: un permiso no puede ser su propio hijo.
-- (La validación de ciclos completa vive en BE.Familia; esto la respalda en el motor por si
-- alguien escribe por SQL directo.) Se limpian filas inválidas preexistentes para que no falle.
IF EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre = IdHijo)
BEGIN
    DELETE FROM PermisoRelacion WHERE IdPadre = IdHijo;
    PRINT 'PermisoRelacion: filas auto-referenciadas (IdPadre = IdHijo) eliminadas.';
END
IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_PermisoRelacion_NoAutoref')
BEGIN
    ALTER TABLE PermisoRelacion ADD CONSTRAINT CK_PermisoRelacion_NoAutoref CHECK (IdPadre <> IdHijo);
    PRINT 'CHECK CK_PermisoRelacion_NoAutoref agregado (IdPadre <> IdHijo).';
END
ELSE
    PRINT 'CHECK CK_PermisoRelacion_NoAutoref ya existe — sin cambios.';
GO

PRINT '';
PRINT '=== ExperienceHubDB deploy completo. ===';
PRINT 'IMPORTANTE: Ejecutar recálculo de DVH/DVV desde la aplicación';
PRINT '            antes del primer uso (Administrar → Usuarios → Recalcular DV).';
PRINT 'Las traducciones se seedean automáticamente en el primer uso de la app.';
GO

GO

-- ===================================================================
-- MODULO: 03_Permisos_Granulares.sql
-- ===================================================================
/* ============================================================================
   03_Permisos_Granulares.sql
   Tier 2 — Permisos de ACCIÓN granular: separar "Ver" de "Configurar".

   Crea una patente de EDICIÓN por cada módulo de negocio (alta/modificación/baja)
   y la propaga ("grandfather") a los roles que hoy pueden editar, de modo que el
   comportamiento NO cambie al aplicar el script. Luego, desde el Gestor de Perfiles,
   el Administrador puede QUITAR la patente de edición a los roles que deban quedar
   de solo-lectura (verán el módulo pero no podrán modificarlo).

   Resolución en runtime: BLL.PermisosAccion. Si estas patentes NO existen, la BLL
   cae al permiso de VER (retrocompatibilidad), así que aplicar el código sin correr
   este script tampoco rompe nada.

   IDEMPOTENTE: se puede ejecutar varias veces sin duplicar filas.
   Reiniciá la aplicación luego de correrlo (el catálogo de patentes se cachea al inicio).
   ============================================================================ */

SET NOCOUNT ON;

DECLARE @map TABLE (VerMenu NVARCHAR(100), EditarMenu NVARCHAR(100), EditarNombre NVARCHAR(200));
INSERT INTO @map (VerMenu, EditarMenu, EditarNombre) VALUES
 ('mnuStock',             'mnuStockEditar',             'Configurar Prendas / Stock'),
 ('mnuClientes',          'mnuClientesEditar',          'Configurar Clientes'),
 ('mnuPlanSuscripciones', 'mnuPlanSuscripcionesEditar', 'Configurar Planes de Suscripción'),
 ('mnuPedidosVenta',      'mnuPedidosVentaEditar',      'Configurar Pedidos de Venta'),
 ('mnuPedidosRealizados', 'mnuPedidosRealizadosEditar', 'Configurar Pedidos Realizados');

-- 1) Crear las patentes de EDICIÓN que falten (EsFamilia=0, EsRol=0 → hojas / patentes).
INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
SELECT m.EditarNombre, m.EditarMenu, 'Acción', 1, 0, 0
FROM   @map m
WHERE  EXISTS     (SELECT 1 FROM Permiso v WHERE v.NombreMenu = m.VerMenu)
  AND  NOT EXISTS (SELECT 1 FROM Permiso e WHERE e.NombreMenu = m.EditarMenu);

-- 2) "Grandfather": donde una patente de VER esté asignada DIRECTAMENTE a un rol/familia,
--    asignar también su patente de EDITAR (preserva el comportamiento actual).
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT r.IdPadre, e.IdPermiso
FROM   PermisoRelacion r
JOIN   Permiso v ON v.IdPermiso  = r.IdHijo
JOIN   @map    m ON m.VerMenu    = v.NombreMenu
JOIN   Permiso e ON e.NombreMenu = m.EditarMenu
WHERE  NOT EXISTS (SELECT 1 FROM PermisoRelacion r2
                   WHERE r2.IdPadre = r.IdPadre AND r2.IdHijo = e.IdPermiso);

PRINT 'OK: patentes de acción creadas y propagadas (idempotente).';

/* ----------------------------------------------------------------------------
   OPCIONAL — ocultar también los botones de edición en la GUI para los usuarios
   sin la patente de edición. ExperienceHub ya tiene el mecanismo data-driven
   (ControlMapeado + ManejadorSeguridad): basta mapear los botones Guardar/Eliminar
   de cada formulario a su patente "…Editar" desde la pantalla "Mapeo de Controles".
   La re-validación de backend (BLL.PermisosAccion) ya protege la operación aunque
   el botón no se oculte.
   ---------------------------------------------------------------------------- */

GO

-- ===================================================================
-- MODULO: 05_Dominio_ExperienceHub.sql
-- ===================================================================
/* ============================================================================
   ExperienceHub — Migración de DOMINIO sobre la base ExperienceHub.
   Ejecutar DESPUÉS de 01_Crear_BaseDeDatos.sql y 02_Actualizar_BaseDeDatos.sql.

   Conserva toda la infraestructura (Usuario, Permiso, PermisoRelacion, RolPermiso,
   ControlMapeado, Control, Traduccion, Idioma, Bitacora, HistorialUsuario,
   HistorialIntegridad, ClaveRecuperacion, Preferencia, DVVertical, Empleado).

   Reemplaza el dominio de negocio:
     - Elimina : Prenda, Pedido, PedidoPrenda, PedidoHistorial, MantenimientoPrenda
     - Crea    : Ciudad, Categoria, Organizador, Interes, ClienteInteres,
                 Experiencia, Suscripcion, Reserva, ReservaHistorial,
                 ListaEspera, Calificacion
     - Modifica: Cliente (ciudad en vez de método de pago/plan directo),
                 PlanSuscripcion (beneficios de experiencias),
                 BitacoraNegocio (IdReserva/IdExperiencia)
   Idempotente: puede re-ejecutarse.
   ============================================================================ */
SET NOCOUNT ON;
USE ExperienceHubDB;   -- (renombrar catálogo a ExperienceHubDB es opcional; ver README)
GO

/* ----------------------------------------------------------------------------
   1) ELIMINAR TABLAS DE NEGOCIO OBSOLETAS (respetando dependencias FK)
   ---------------------------------------------------------------------------- */
-- BitacoraNegocio tiene FKs a Pedido/Prenda (columnas IdPedido/IdPrenda). Se quitan esos
-- constraints antes de dropear las tablas; las columnas se renombran más abajo (sección 11).
IF OBJECT_ID('BitacoraNegocio','U') IS NOT NULL
BEGIN
    DECLARE @dropFk NVARCHAR(MAX) = N'';
    SELECT @dropFk = @dropFk + 'ALTER TABLE BitacoraNegocio DROP CONSTRAINT ' + QUOTENAME(fk.name) + ';'
    FROM sys.foreign_keys fk
    WHERE fk.parent_object_id = OBJECT_ID('BitacoraNegocio')
      AND OBJECT_NAME(fk.referenced_object_id) IN ('Pedido','Prenda');
    IF @dropFk <> N'' EXEC sp_executesql @dropFk;
END
GO

IF OBJECT_ID('PedidoPrenda','U')      IS NOT NULL DROP TABLE PedidoPrenda;
IF OBJECT_ID('PedidoHistorial','U')   IS NOT NULL DROP TABLE PedidoHistorial;
IF OBJECT_ID('MantenimientoPrenda','U') IS NOT NULL DROP TABLE MantenimientoPrenda;
IF OBJECT_ID('Pedido','U')            IS NOT NULL DROP TABLE Pedido;
IF OBJECT_ID('Prenda','U')            IS NOT NULL DROP TABLE Prenda;
GO

/* ----------------------------------------------------------------------------
   2) CATÁLOGOS NUEVOS
   ---------------------------------------------------------------------------- */
IF OBJECT_ID('Ciudad','U') IS NULL
BEGIN
    CREATE TABLE Ciudad (
        IdCiudad  INT IDENTITY(1,1) PRIMARY KEY,
        Nombre    NVARCHAR(100) NOT NULL,
        Provincia NVARCHAR(100) NULL,
        Estado    BIT NOT NULL DEFAULT 1
    );
END
GO

IF OBJECT_ID('Categoria','U') IS NULL
BEGIN
    CREATE TABLE Categoria (
        IdCategoria INT IDENTITY(1,1) PRIMARY KEY,
        Nombre      NVARCHAR(100) NOT NULL,
        Descripcion NVARCHAR(400) NULL,
        Estado      BIT NOT NULL DEFAULT 1
    );
END
GO

IF OBJECT_ID('Organizador','U') IS NULL
BEGIN
    CREATE TABLE Organizador (
        IdOrganizador INT IDENTITY(1,1) PRIMARY KEY,
        Nombre        NVARCHAR(150) NOT NULL,
        Contacto      NVARCHAR(150) NULL,
        Telefono      NVARCHAR(50)  NULL,
        Mail          NVARCHAR(150) NULL,
        Estado        BIT NOT NULL DEFAULT 1,
        DVH           INT NULL
    );
END
GO

IF OBJECT_ID('Interes','U') IS NULL
BEGIN
    CREATE TABLE Interes (
        IdInteres INT IDENTITY(1,1) PRIMARY KEY,
        Nombre    NVARCHAR(80) NOT NULL UNIQUE
    );
END
GO

/* ----------------------------------------------------------------------------
   3) MODIFICAR CLIENTE  (ciudad + intereses; se retira lógica de stock/plan directo)
   ---------------------------------------------------------------------------- */
IF COL_LENGTH('Cliente','IdCiudad') IS NULL
    ALTER TABLE Cliente ADD IdCiudad INT NULL;
GO
IF NOT EXISTS (SELECT 1 FROM sys.foreign_keys WHERE name = 'FK_Cliente_Ciudad')
    ALTER TABLE Cliente ADD CONSTRAINT FK_Cliente_Ciudad
        FOREIGN KEY (IdCiudad) REFERENCES Ciudad(IdCiudad);
GO
-- MetodoPago ya no aplica (el medio de pago vive en Contratacion): la columna la elimina el 32.

-- Relación N:M Cliente-Interes
IF OBJECT_ID('ClienteInteres','U') IS NULL
BEGIN
    CREATE TABLE ClienteInteres (
        IdCliente INT NOT NULL REFERENCES Cliente(IdCliente),
        IdInteres INT NOT NULL REFERENCES Interes(IdInteres),
        CONSTRAINT PK_ClienteInteres PRIMARY KEY (IdCliente, IdInteres)
    );
END
GO

/* ----------------------------------------------------------------------------
   4) MODIFICAR PLANSUSCRIPCION  (LimitePrendas → ReservasMensuales + beneficios)
   ---------------------------------------------------------------------------- */
IF COL_LENGTH('PlanSuscripcion','ReservasMensuales') IS NULL
    ALTER TABLE PlanSuscripcion ADD ReservasMensuales INT NOT NULL DEFAULT 4;
GO
IF COL_LENGTH('PlanSuscripcion','AnticipacionMaximaDias') IS NULL
    ALTER TABLE PlanSuscripcion ADD AnticipacionMaximaDias INT NOT NULL DEFAULT 30;
GO
IF COL_LENGTH('PlanSuscripcion','AccesoPremium') IS NULL
    ALTER TABLE PlanSuscripcion ADD AccesoPremium BIT NOT NULL DEFAULT 0;
GO
IF COL_LENGTH('PlanSuscripcion','PrioridadListaEspera') IS NULL
    ALTER TABLE PlanSuscripcion ADD PrioridadListaEspera BIT NOT NULL DEFAULT 0;
GO
IF COL_LENGTH('PlanSuscripcion','CantidadInvitados') IS NULL
    ALTER TABLE PlanSuscripcion ADD CantidadInvitados INT NOT NULL DEFAULT 0;
GO
-- Migrar el viejo LimitePrendas a ReservasMensuales si venía cargado y aún existe:
-- SQL dinámico: la columna puede no existir (la elimina el 32) y una referencia directa no compila.
IF COL_LENGTH('PlanSuscripcion','LimitePrendas') IS NOT NULL
    EXEC(N'UPDATE PlanSuscripcion SET ReservasMensuales = LimitePrendas WHERE ReservasMensuales = 4;');
GO

/* ----------------------------------------------------------------------------
   5) EXPERIENCIA  (reemplaza a Prenda)
   ---------------------------------------------------------------------------- */
IF OBJECT_ID('Experiencia','U') IS NULL
BEGIN
    CREATE TABLE Experiencia (
        IdExperiencia   INT IDENTITY(1,1) PRIMARY KEY,
        Nombre          NVARCHAR(150) NOT NULL,
        Descripcion     NVARCHAR(1000) NULL,
        IdCategoria     INT NOT NULL REFERENCES Categoria(IdCategoria),
        IdCiudad        INT NOT NULL REFERENCES Ciudad(IdCiudad),
        Ubicacion       NVARCHAR(250) NULL,
        Fecha           DATE NOT NULL,
        HoraInicio      TIME(0) NOT NULL,
        DuracionMinutos INT NOT NULL DEFAULT 60,
        IdOrganizador   INT NOT NULL REFERENCES Organizador(IdOrganizador),
        CupoMaximo      INT NOT NULL,
        CupoDisponible  INT NOT NULL,
        EdadMinima      INT NOT NULL DEFAULT 0,
        Premium         BIT NOT NULL DEFAULT 0,
        Estado          INT NOT NULL DEFAULT 0,   -- EstadoExperiencia
        DVH             INT NULL
    );
END
GO

/* ----------------------------------------------------------------------------
   6) SUSCRIPCION  (Cliente → Suscripción → Plan; renovar/suspender)
   ---------------------------------------------------------------------------- */
IF OBJECT_ID('Suscripcion','U') IS NULL
BEGIN
    CREATE TABLE Suscripcion (
        IdSuscripcion         INT IDENTITY(1,1) PRIMARY KEY,
        IdCliente             INT NOT NULL REFERENCES Cliente(IdCliente),
        IdPlan                INT NOT NULL REFERENCES PlanSuscripcion(IdPlan),
        FechaInicio           DATE NOT NULL,
        FechaVencimiento      DATE NULL,
        Estado                INT NOT NULL DEFAULT 0,   -- EstadoSuscripcion
        ReservasConsumidasMes INT NOT NULL DEFAULT 0,
        PeriodoConsumo        DATE NULL                 -- mes del consumo en curso (reinicio mensual del cupo)
    );
    CREATE INDEX IX_Suscripcion_Cliente ON Suscripcion(IdCliente);
END
GO

-- Ciclo de vida de la suscripcion: columna de periodo de consumo (idempotente).
IF COL_LENGTH('Suscripcion','PeriodoConsumo') IS NULL
    ALTER TABLE Suscripcion ADD PeriodoConsumo DATE NULL;
GO

/* ----------------------------------------------------------------------------
   7) RESERVA  (reemplaza a Pedido)
   ---------------------------------------------------------------------------- */
IF OBJECT_ID('Reserva','U') IS NULL
BEGIN
    CREATE TABLE Reserva (
        IdReserva         INT IDENTITY(1,1) PRIMARY KEY,
        IdCliente         INT NOT NULL REFERENCES Cliente(IdCliente),
        IdExperiencia     INT NOT NULL REFERENCES Experiencia(IdExperiencia),
        IdEmpleado        INT NULL REFERENCES Empleado(IdEmpleado),
        Estado            INT NOT NULL DEFAULT 0,   -- EstadoReserva
        FechaReserva      DATETIME NOT NULL DEFAULT GETDATE(),
        CantidadInvitados INT NOT NULL DEFAULT 0,
        FechaCancelacion  DATETIME NULL,
        MotivoCancelacion NVARCHAR(300) NULL,
        DVH               INT NULL
    );
    CREATE INDEX IX_Reserva_Cliente     ON Reserva(IdCliente);
    CREATE INDEX IX_Reserva_Experiencia ON Reserva(IdExperiencia);
END
GO

/* ----------------------------------------------------------------------------
   8) RESERVAHISTORIAL  (clon de PedidoHistorial)
   ---------------------------------------------------------------------------- */
IF OBJECT_ID('ReservaHistorial','U') IS NULL
BEGIN
    CREATE TABLE ReservaHistorial (
        IdHistorial   INT IDENTITY(1,1) PRIMARY KEY,
        IdReserva     INT NOT NULL REFERENCES Reserva(IdReserva),
        IdOperacion   INT NOT NULL,
        Fecha         DATETIME NOT NULL DEFAULT GETDATE(),
        IdUsuario     INT NULL,
        NombreUsuario NVARCHAR(100) NULL,
        Accion        NVARCHAR(30)  NOT NULL,
        Campo         NVARCHAR(50)  NOT NULL,
        ValorAnterior NVARCHAR(400) NULL,
        ValorNuevo    NVARCHAR(400) NULL
    );
    CREATE INDEX IX_ReservaHistorial_Reserva ON ReservaHistorial(IdReserva);
END
GO

/* ----------------------------------------------------------------------------
   9) LISTAESPERA  (FIFO por experiencia)
   ---------------------------------------------------------------------------- */
IF OBJECT_ID('ListaEspera','U') IS NULL
BEGIN
    CREATE TABLE ListaEspera (
        IdListaEspera INT IDENTITY(1,1) PRIMARY KEY,
        IdExperiencia INT NOT NULL REFERENCES Experiencia(IdExperiencia),
        IdCliente     INT NOT NULL REFERENCES Cliente(IdCliente),
        Posicion      INT NOT NULL,
        FechaIngreso  DATETIME NOT NULL DEFAULT GETDATE(),
        Estado        INT NOT NULL DEFAULT 0,   -- EstadoListaEspera
        FechaOferta   DATETIME NULL             -- instante en que se ofrecio el cupo (corre el plazo de vigencia)
    );
    CREATE INDEX IX_ListaEspera_Experiencia ON ListaEspera(IdExperiencia);
END
GO

-- Oferta de cupo con plazo (idempotente para bases ya instaladas sin la columna).
IF COL_LENGTH('ListaEspera','FechaOferta') IS NULL
    ALTER TABLE ListaEspera ADD FechaOferta DATETIME NULL;
GO

/* ----------------------------------------------------------------------------
   10) CALIFICACION  (post-asistencia)
   ---------------------------------------------------------------------------- */
IF OBJECT_ID('Calificacion','U') IS NULL
BEGIN
    CREATE TABLE Calificacion (
        IdCalificacion INT IDENTITY(1,1) PRIMARY KEY,
        IdReserva      INT NOT NULL REFERENCES Reserva(IdReserva),
        IdCliente      INT NOT NULL REFERENCES Cliente(IdCliente),
        IdExperiencia  INT NOT NULL REFERENCES Experiencia(IdExperiencia),
        Puntaje        INT NOT NULL CHECK (Puntaje BETWEEN 1 AND 5),
        Comentario     NVARCHAR(600) NULL,
        Fecha          DATETIME NOT NULL DEFAULT GETDATE()
    );
    CREATE INDEX IX_Calificacion_Experiencia ON Calificacion(IdExperiencia);
END
GO

/* ----------------------------------------------------------------------------
   11) BITACORANEGOCIO  (renombrar columnas IdPedido/IdPrenda → IdReserva/IdExperiencia)
   ---------------------------------------------------------------------------- */
IF COL_LENGTH('BitacoraNegocio','IdReserva') IS NULL AND COL_LENGTH('BitacoraNegocio','IdPedido') IS NOT NULL
    EXEC sp_rename 'BitacoraNegocio.IdPedido', 'IdReserva', 'COLUMN';
GO
IF COL_LENGTH('BitacoraNegocio','IdExperiencia') IS NULL AND COL_LENGTH('BitacoraNegocio','IdPrenda') IS NOT NULL
    EXEC sp_rename 'BitacoraNegocio.IdPrenda', 'IdExperiencia', 'COLUMN';
GO
-- Si la tabla se crea desde cero en otra instalación, ambas columnas nacen con el nombre nuevo.
IF COL_LENGTH('BitacoraNegocio','IdReserva')     IS NULL ALTER TABLE BitacoraNegocio ADD IdReserva INT NULL;
IF COL_LENGTH('BitacoraNegocio','IdExperiencia') IS NULL ALTER TABLE BitacoraNegocio ADD IdExperiencia INT NULL;
GO

/* ----------------------------------------------------------------------------
   12) DÍGITOS VERIFICADORES — registrar las tablas nuevas protegidas
   ---------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Experiencia')
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('Experiencia', 0, GETDATE());
IF NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Reserva')
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('Reserva', 0, GETDATE());
IF NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Organizador')
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('Organizador', 0, GETDATE());
GO
-- Quitar registros DV de tablas eliminadas
DELETE FROM DVVertical WHERE NombreTabla IN ('Prenda','Pedido');
GO

/* ----------------------------------------------------------------------------
   13) PERMISOS (PATENTES) — renombrar viejas + crear nuevas del dominio
        Permiso: EsFamilia=0, EsRol=0  →  patente (hoja del Composite)
   ---------------------------------------------------------------------------- */
-- Renombrar patentes de módulos que cambian de nombre pero conservan semántica de "ver/editar"
UPDATE Permiso SET NombreMenu='mnuExperiencias',       Nombre='Ver Experiencias'        WHERE NombreMenu='mnuPrendas';
UPDATE Permiso SET NombreMenu='mnuExperienciasEditar', Nombre='Gestionar Experiencias'  WHERE NombreMenu='mnuStockEditar';
UPDATE Permiso SET NombreMenu='mnuReservas',           Nombre='Ver Reservas'            WHERE NombreMenu='mnuPedidosVenta';
UPDATE Permiso SET NombreMenu='mnuReservasEditar',     Nombre='Gestionar Reservas'      WHERE NombreMenu='mnuPedidosVentaEditar';
UPDATE Permiso SET NombreMenu='mnuReservasRealizadas',       Nombre='Ver Reservas Realizadas'       WHERE NombreMenu='mnuPedidosRealizados';
UPDATE Permiso SET NombreMenu='mnuReservasRealizadasEditar', Nombre='Gestionar Reservas Realizadas' WHERE NombreMenu='mnuPedidosRealizadosEditar';
GO
-- Retirar la patente de "ver stock" que ya no aplica (queda cubierta por Experiencias).
-- Se limpian primero todas las referencias (PermisoRelacion + RolPermiso) para no violar FKs.
DECLARE @idStock INT = (SELECT IdPermiso FROM Permiso WHERE NombreMenu='mnuStock');
IF @idStock IS NOT NULL
BEGIN
    DELETE FROM PermisoRelacion WHERE IdPadre = @idStock OR IdHijo = @idStock;
    IF COL_LENGTH('RolPermiso','IdPermiso')    IS NOT NULL DELETE FROM RolPermiso    WHERE IdPermiso = @idStock;
    IF COL_LENGTH('ControlMapeado','IdPermiso') IS NOT NULL DELETE FROM ControlMapeado WHERE IdPermiso = @idStock;
    DELETE FROM Permiso WHERE IdPermiso = @idStock;
END
GO

-- Alta idempotente de patentes nuevas
DECLARE @nuevas TABLE (NombreMenu NVARCHAR(100), Nombre NVARCHAR(150));
-- Literales Unicode con prefijo N (evita el mojibake de acentos en columnas NVARCHAR).
INSERT INTO @nuevas VALUES
    (N'mnuOrganizadores',       N'Ver Organizadores'),
    (N'mnuOrganizadoresEditar', N'Gestionar Organizadores'),
    (N'mnuCategorias',          N'Ver Categorías'),
    (N'mnuCategoriasEditar',    N'Gestionar Categorías'),
    (N'mnuCiudades',            N'Ver Ciudades'),
    (N'mnuCiudadesEditar',      N'Gestionar Ciudades'),
    (N'mnuListaEspera',         N'Gestionar Lista de Espera');

INSERT INTO Permiso (Nombre, NombreMenu, EsFamilia, EsRol, Estado)
SELECT n.Nombre, n.NombreMenu, 0, 0, 1
FROM @nuevas n
WHERE NOT EXISTS (SELECT 1 FROM Permiso p WHERE p.NombreMenu = n.NombreMenu);
GO

-- Conceder todas las patentes nuevas al rol Administrador (que las tiene todas)
DECLARE @idAdmin INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE EsRol=1 AND Nombre LIKE '%Administrador%');
IF @idAdmin IS NOT NULL
    INSERT INTO PermisoRelacion (IdPadre, IdHijo)
    SELECT @idAdmin, p.IdPermiso
    FROM Permiso p
    WHERE p.NombreMenu IN ('mnuOrganizadores','mnuOrganizadoresEditar','mnuCategorias',
                           'mnuCategoriasEditar','mnuCiudades','mnuCiudadesEditar','mnuListaEspera')
      AND NOT EXISTS (SELECT 1 FROM PermisoRelacion r WHERE r.IdPadre=@idAdmin AND r.IdHijo=p.IdPermiso);
GO

/* ----------------------------------------------------------------------------
   14) DATOS SEMILLA MÍNIMOS del nuevo dominio (idempotentes)
   ---------------------------------------------------------------------------- */
IF NOT EXISTS (SELECT 1 FROM Ciudad)
    INSERT INTO Ciudad (Nombre, Provincia) VALUES
        ('CABA','Buenos Aires'), ('La Plata','Buenos Aires'),
        ('Córdoba','Córdoba'),   ('Rosario','Santa Fe'), ('Mendoza','Mendoza');

IF NOT EXISTS (SELECT 1 FROM Categoria)
    INSERT INTO Categoria (Nombre, Descripcion) VALUES
        ('Taller','Talleres y clases prácticas'),
        ('Cata','Degustaciones de vinos y bebidas'),
        ('Teatro','Obras y espectáculos en vivo'),
        ('Escape Room','Juegos de escape presenciales'),
        ('Gastronomía','Experiencias culinarias'),
        ('Pintura','Arte y pintura'),
        ('Cocina','Clases de cocina'),
        ('Fotografía','Salidas y talleres de foto'),
        ('Aire Libre','Actividades al aire libre'),
        ('Cultural','Eventos culturales');

IF NOT EXISTS (SELECT 1 FROM Interes)
    INSERT INTO Interes (Nombre) VALUES
        ('Arte'), ('Vinos'), ('Teatro'), ('Cocina'), ('Fotografía'),
        ('Naturaleza'), ('Música'), ('Historia'), ('Juegos'), ('Gastronomía');

IF NOT EXISTS (SELECT 1 FROM Organizador)
    INSERT INTO Organizador (Nombre, Contacto, Telefono, Mail) VALUES
        ('Bodega Los Andes','María Pérez','11-5555-1000','contacto@losandes.com'),
        ('Teatro Central','Juan Gómez','11-5555-2000','info@teatrocentral.com'),
        ('EscapeLab','Sofía Ruiz','11-5555-3000','hola@escapelab.com');
GO

PRINT 'ExperienceHub — dominio migrado correctamente.';
GO

GO

-- ===================================================================
-- MODULO: 06_Alinear_Roles_ExperienceHub.sql
-- ===================================================================
-- ============================================================================
-- 06_Alinear_Roles_ExperienceHub.sql
-- Alinea roles, usuarios y árbol de permisos al modelo de 4 ROLES de la consigna:
--     Administrador · Agente de Reservas · Coordinador de Experiencias · Auditor
--
-- Consolida los roles operativos heredados de WardrobeFlow:
--     Vendedor / GerenteComercial / Supervisor          → Agente de Reservas
--     GerenteInventario / OperadorDeInventario /
--     OperadorLogistico / (Controlador|Encargado)DeStock → Coordinador de Experiencias
--
-- Idempotente: se puede ejecutar varias veces sin duplicar ni romper nada.
-- ============================================================================
SET NOCOUNT ON;
GO

-- 1) Renombrar los dos roles que se conservan como base de los nuevos.
UPDATE Permiso SET Nombre = N'Agente de Reservas'
    WHERE Nombre = N'Vendedor'          AND EsRol = 1;
UPDATE Permiso SET Nombre = N'Coordinador de Experiencias'
    WHERE Nombre = N'GerenteInventario' AND EsRol = 1;
GO

-- 1b) IDEMPOTENCIA: si una corrida previa ya renombró el rol y el seed base volvió a crear
--     el rol origen (que el paso 1 vuelve a renombrar), quedan DOS filas con el mismo Nombre
--     y los DECLARE escalares fallan ("subquery returned more than 1 value"). Se eliminan las
--     COPIAS (toda fila-rol con otra del mismo Nombre de menor IdPermiso), conservando la
--     canónica. Como el paso 2 reconstruye las patentes de estos roles, no hace falta repuntar
--     relaciones: se borran primero las relaciones de las copias (FK) y luego las copias.
DELETE r FROM PermisoRelacion r
WHERE EXISTS (SELECT 1 FROM Permiso p WHERE p.IdPermiso IN (r.IdPadre, r.IdHijo) AND p.EsRol = 1
              AND EXISTS (SELECT 1 FROM Permiso o WHERE o.EsRol = 1 AND o.Nombre = p.Nombre AND o.IdPermiso < p.IdPermiso));
GO
DELETE p FROM Permiso p
WHERE p.EsRol = 1
  AND EXISTS (SELECT 1 FROM Permiso o WHERE o.EsRol = 1 AND o.Nombre = p.Nombre AND o.IdPermiso < p.IdPermiso);
GO

DECLARE @agente INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Agente de Reservas'          AND EsRol = 1 ORDER BY IdPermiso);
DECLARE @coord  INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Coordinador de Experiencias' AND EsRol = 1 ORDER BY IdPermiso);

-- 2) Limpiar TODAS las relaciones que involucren a los roles reconstruidos u obsoletos
--    (como padre o como hijo), para rearmarlas limpias.
DELETE r FROM PermisoRelacion r
JOIN Permiso p ON p.IdPermiso = r.IdPadre
WHERE p.Nombre IN (N'Agente de Reservas', N'Coordinador de Experiencias',
                   N'GerenteComercial', N'OperadorDeInventario', N'OperadorLogistico');

DELETE r FROM PermisoRelacion r
JOIN Permiso h ON h.IdPermiso = r.IdHijo
WHERE h.Nombre IN (N'GerenteComercial', N'OperadorDeInventario', N'OperadorLogistico',
                   N'Agente de Reservas', N'Coordinador de Experiencias');
GO

DECLARE @agente INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Agente de Reservas'          AND EsRol = 1 ORDER BY IdPermiso);
DECLARE @coord  INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Coordinador de Experiencias' AND EsRol = 1 ORDER BY IdPermiso);

-- 3) Patentes del Agente de Reservas (operación comercial + lectura del catálogo).
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT @agente, pat.IdPermiso
FROM Permiso pat
WHERE pat.EsRol = 0
  AND pat.NombreMenu IN ('mnuClientes','mnuReservas','mnuReservasRealizadas','mnuListaEspera','mnuExperiencias')
  AND NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = @agente AND x.IdHijo = pat.IdPermiso);

-- 4) Patentes del Coordinador de Experiencias (catálogo + referencias + planes).
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT @coord, pat.IdPermiso
FROM Permiso pat
WHERE pat.EsRol = 0
  AND pat.NombreMenu IN ('mnuExperiencias','mnuOrganizadores','mnuOrganizadoresEditar',
                         'mnuCategorias','mnuCategoriasEditar','mnuCiudades','mnuCiudadesEditar',
                         'mnuPlanSuscripciones')
  AND NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = @coord AND x.IdHijo = pat.IdPermiso);
GO

-- 5) Reasignar los usuarios semilla a los 4 roles.
UPDATE Usuario SET Rol = N'Agente de Reservas', Perfil = N'Agente de Reservas'
WHERE Rol    IN (N'Vendedor', N'GerenteComercial', N'Supervisor')
   OR Perfil IN (N'Vendedor', N'GerenteComercial', N'Supervisor');

UPDATE Usuario SET Rol = N'Coordinador de Experiencias', Perfil = N'Coordinador de Experiencias'
WHERE Rol    IN (N'GerenteInventario', N'OperadorDeInventario', N'OperadorLogistico', N'ControladorDeStock', N'EncargadoDeStock')
   OR Perfil IN (N'GerenteInventario', N'OperadorDeInventario', N'OperadorLogistico', N'ControladorDeStock', N'EncargadoDeStock');
GO

-- 6) Eliminar las filas de rol obsoletas (ya sin usuarios ni relaciones).
DELETE FROM Permiso WHERE EsRol = 1
  AND Nombre IN (N'GerenteComercial', N'OperadorDeInventario', N'OperadorLogistico');
GO

-- 7) Normalizar los emails de dominio (resabio de WardrobeFlow).
UPDATE Usuario SET Email = REPLACE(Email, '@wardrobeflow.com', '@experiencehub.com')
WHERE Email LIKE '%@wardrobeflow.com';
GO

-- 8) Forzar recálculo de integridad (DVH/DVV) en el próximo arranque, ya que
--    se modificaron filas de la tabla Usuario (protegida por dígitos verificadores).
UPDATE Usuario SET DVH = 0;
IF EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Usuario')
    UPDATE DVVertical SET DVV = 0 WHERE NombreTabla = 'Usuario';
GO

PRINT 'Roles alineados a ExperienceHub (Administrador, Agente de Reservas, Coordinador de Experiencias, Auditor).';
GO

GO

-- ===================================================================
-- MODULO: 07_Contratacion_PN01.sql
-- ===================================================================
/* ============================================================================
   07 - PN01 Comercializacion de la suscripcion : tabla Contratacion
   ----------------------------------------------------------------------------
   Registra la venta de una suscripcion en curso:
   Venta la crea PendienteDePago -> Caja la cobra (y emite comprobante) ->
   Venta la formaliza como Suscripcion vigente; o se Cancela al agotar intentos.
   Ejecutar DESPUES de 05_Dominio_ExperienceHub.sql (requiere Cliente,
   PlanSuscripcion y Suscripcion).
   ============================================================================ */
IF OBJECT_ID('Contratacion','U') IS NULL
BEGIN
    CREATE TABLE Contratacion (
        IdContratacion    INT            IDENTITY(1,1) PRIMARY KEY,
        IdCliente         INT            NOT NULL REFERENCES Cliente(IdCliente),
        IdPlan            INT            NOT NULL REFERENCES PlanSuscripcion(IdPlan),
        Importe           DECIMAL(10, 2) NOT NULL DEFAULT 0,
        Estado            INT            NOT NULL DEFAULT 0,  -- 0 Pendiente, 1 Pagada, 2 Cancelada, 3 Formalizada
        IntentosPago      INT            NOT NULL DEFAULT 0,
        MedioPago         INT            NULL,                -- 0 Efectivo, 1 Tarjeta, 2 Transferencia
        FechaPago         DATETIME       NULL,
        NumeroComprobante NVARCHAR(40)   NULL,
        FechaComprobante  DATETIME       NULL,
        Cuotas            INT            NULL,                -- cuotas elegidas al cobrar (solo Tarjeta financia; 1 = pago unico)
        RecargoPorcentaje DECIMAL(5, 2)  NULL,                -- recargo por financiacion sellado al cobrar (ej. 20.00 = 20%)
        ImporteTotal      DECIMAL(10, 2) NULL,                -- total financiado cobrado (Importe + recargo)
        IdSuscripcion     INT            NULL REFERENCES Suscripcion(IdSuscripcion),
        FechaAlta         DATETIME       NOT NULL DEFAULT GETDATE()
    );
    CREATE INDEX IX_Contratacion_Cliente ON Contratacion(IdCliente);
    CREATE INDEX IX_Contratacion_Estado  ON Contratacion(Estado);
    PRINT 'Tabla Contratacion creada.';
END
ELSE
    PRINT 'Tabla Contratacion ya existe.';
GO

-- Cuotas en tarjeta (idempotente para bases ya instaladas sin estas columnas).
IF COL_LENGTH('Contratacion','Cuotas') IS NULL
    ALTER TABLE Contratacion ADD Cuotas INT NULL;
GO
IF COL_LENGTH('Contratacion','RecargoPorcentaje') IS NULL
    ALTER TABLE Contratacion ADD RecargoPorcentaje DECIMAL(5, 2) NULL;
GO
IF COL_LENGTH('Contratacion','ImporteTotal') IS NULL
    ALTER TABLE Contratacion ADD ImporteTotal DECIMAL(10, 2) NULL;
GO

GO

-- ===================================================================
-- MODULO: 08_Patentes_Venta_Caja.sql
-- ===================================================================
/* ============================================================================
   08 - PN01: separación de funciones Venta / Caja (T04 Composite)
   ----------------------------------------------------------------------------
   Crea dos patentes distintas para que el backend distinga:
     • mnuContratacionVenta → crear y formalizar la contratación (Venta)
     • mnuContratacionCaja  → cobrar y cancelar por intentos (Caja)
   Asigna Venta al rol "Agente de Reservas" y crea un rol "Caja" con la patente
   de cobro. El Administrador conserva acceso total por bypass de perfil.
   Ejecutar DESPUÉS de 06_Alinear_Roles_ExperienceHub.sql.
   ============================================================================ */

-- Patentes (hojas del Composite: EsFamilia=0, EsRol=0)
IF NOT EXISTS (SELECT 1 FROM Permiso WHERE NombreMenu = 'mnuContratacionVenta')
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Comercialización - Venta (contratación)', 'mnuContratacionVenta', NULL, 1, 0, 0);

IF NOT EXISTS (SELECT 1 FROM Permiso WHERE NombreMenu = 'mnuContratacionCaja')
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Comercialización - Caja (cobro)', 'mnuContratacionCaja', NULL, 1, 0, 0);

-- Rol "Caja" (nodo-rol del Composite: EsFamilia=1, EsRol=1)
IF NOT EXISTS (SELECT 1 FROM Permiso WHERE Nombre = N'Caja' AND EsRol = 1)
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Caja', NULL, N'Rol', 1, 1, 1);
GO

DECLARE @venta     INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE NombreMenu = 'mnuContratacionVenta' ORDER BY IdPermiso);
DECLARE @caja      INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE NombreMenu = 'mnuContratacionCaja'  ORDER BY IdPermiso);
DECLARE @rolAgente INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Agente de Reservas' AND EsRol = 1 ORDER BY IdPermiso);
DECLARE @rolCaja   INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Caja' AND EsRol = 1 ORDER BY IdPermiso);

-- Venta → Agente de Reservas (quien atiende y formaliza)
IF @rolAgente IS NOT NULL AND @venta IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre = @rolAgente AND IdHijo = @venta)
    INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@rolAgente, @venta);

-- Caja → rol Caja (quien cobra). Un Administrador puede asignar este rol a un usuario.
IF @rolCaja IS NOT NULL AND @caja IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre = @rolCaja AND IdHijo = @caja)
    INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@rolCaja, @caja);

PRINT 'Patentes Venta/Caja y rol Caja configurados.';
GO

GO

-- ===================================================================
-- MODULO: 09_Ajustes_Entrega.sql
-- ===================================================================
/* ============================================================================
   09 - Ajustes de entrega (higiene de roles / datos iniciales)
   ----------------------------------------------------------------------------
   Idempotente y resuelto POR NOMBRE (no por IdPermiso: los Id cambian en una
   instalacion limpia). Ejecutar DESPUES de 06/07/08.

   (a) Crea un usuario 'caja' con el rol Caja, para poder demostrar la
       separacion Venta/Caja del PN01 sin tener que crearlo a mano.
   (b) Elimina roles/familias residuales del proyecto base (WardrobeFlow) que
       ningun usuario vigente usa (Supervisor, ControladorDeStock, etc.).
   (c) Mueve la patente "Planes de Suscripcion" (producto comercial del PN01)
       del Coordinador de Experiencias al Agente de Reservas (quien vende).
   ============================================================================ */
USE ExperienceHubDB;
GO

-- (a) Usuario 'caja' (rol Caja). Clave: usuario1! (mismo hash PBKDF2 que los otros
--     usuarios de ejemplo). DVH=0 -> se recalcula en el arranque (ver bloque final).
IF NOT EXISTS (SELECT 1 FROM Usuario WHERE Username = 'caja')
    INSERT INTO Usuario (Username, Clave, Rol, Perfil, Estado, IntentosFallidos, DVH, IdIdioma)
    VALUES ('caja', 'SmnGp5hqSC+FXdbLiccYieNpC6vEaWn6nVpgZFrlyyeOXqx8yTjJYOgaw+oXAP7B',
            N'Caja', N'Caja', 1, 0, 0, 'ES');
GO

-- (c) "Planes de Suscripcion" es el producto comercial del PN01: lo ve quien vende
--     (Agente de Reservas), no el curador de catalogo (Coordinador de Experiencias).
--     El Administrador lo sigue viendo por bypass de perfil.
DECLARE @plan   INT = (SELECT IdPermiso FROM Permiso WHERE NombreMenu = 'mnuPlanSuscripciones');
DECLARE @agente INT = (SELECT IdPermiso FROM Permiso WHERE Nombre = N'Agente de Reservas' AND EsRol = 1);
DECLARE @coord  INT = (SELECT IdPermiso FROM Permiso WHERE Nombre = N'Coordinador de Experiencias' AND EsRol = 1);

IF @plan IS NOT NULL AND @agente IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre = @agente AND IdHijo = @plan)
    INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@agente, @plan);

IF @plan IS NOT NULL AND @coord IS NOT NULL
    DELETE FROM PermisoRelacion WHERE IdPadre = @coord AND IdHijo = @plan;
GO

-- (b) Roles/familias residuales del proyecto base que NINGUN usuario vigente usa.
--     Se resuelven por nombre y se borran en cascada (relaciones + asignaciones + nodo).
DECLARE @ghost TABLE (IdPermiso INT);
INSERT INTO @ghost (IdPermiso)
SELECT p.IdPermiso FROM Permiso p
WHERE p.Nombre IN (N'ControladorDeStock', N'Supervisor', N'EncargadoDeStock',
                   N'Vendedor', N'OperadorDeInventario',
                   N'Inventario', N'Sistema', N'Ventas')
  AND NOT EXISTS (SELECT 1 FROM Usuario u WHERE u.Rol = p.Nombre);

DELETE FROM PermisoRelacion
 WHERE IdPadre IN (SELECT IdPermiso FROM @ghost)
    OR IdHijo  IN (SELECT IdPermiso FROM @ghost);

DELETE FROM RolPermiso
 WHERE IdPermiso IN (SELECT IdPermiso FROM @ghost)
    OR Rol IN (N'ControladorDeStock', N'Supervisor', N'EncargadoDeStock',
               N'Vendedor', N'OperadorDeInventario', N'Inventario', N'Sistema', N'Ventas');

DELETE FROM Permiso WHERE IdPermiso IN (SELECT IdPermiso FROM @ghost);
GO

-- Forzar un recalculo UNICO del DV de la tabla Usuario en el proximo arranque, para
-- que el usuario 'caja' recien insertado (DVH=0) no dispare el bloqueo de integridad
-- en una base YA inicializada. Se hace bajando el marcador de formato por debajo del
-- actual: BLL.Configuracion lo detecta y recalcula una sola vez sin bloquear. En una
-- instalacion limpia es redundante (todos los DVH arrancan en 0 y ya se recalculan).
IF EXISTS (SELECT 1 FROM Usuario WHERE DVH = 0 OR DVH IS NULL)
BEGIN
    IF EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = '__FormatoDVUsuario__')
        UPDATE DVVertical SET DVV = 1, FechaCalculo = GETDATE() WHERE NombreTabla = '__FormatoDVUsuario__';
    ELSE
        INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('__FormatoDVUsuario__', 1, GETDATE());
END
GO

GO

-- ===================================================================
-- MODULO: 12_Datos_Demo_ExperienceHub.sql
-- ===================================================================
/* ============================================================================
   12 - DATOS DEMO ExperienceHub (experiencias, suscripciones y reservas)
   ----------------------------------------------------------------------------
   Puebla la base con datos ficticios para DEMO/presentacion:
     • Beneficios de los planes (AccesoPremium / invitados / anticipacion).
     • Ciudad de los clientes + una suscripcion ACTIVA y vigente para cada uno.
     • ~18 experiencias repartidas desde hoy hasta ENERO (pasadas finalizadas,
       futuras programadas, una COMPLETA para lista de espera).
     • Reservas en varios estados (Asistio historico, Confirmada, Cancelada)
       vinculando clientes con experiencias de su ciudad.
     • Una lista de espera FIFO sobre la experiencia completa.

   IDEMPOTENTE: los bloques estan guardados con IF NOT EXISTS, se puede correr
   varias veces sin duplicar. Las fechas son RELATIVAS a GETDATE() (hoy), asi la
   demo siempre tiene experiencias futuras "hasta enero".

   Las tablas de negocio (Cliente/Experiencia/Reserva) se auto-reparan el DVH/DVV
   en el arranque (BLL.Configuracion.VerificarUnaTabla), por eso se insertan con
   DVH=0 y se resetea el DVV: el proximo login recalcula y re-sella sin bloquear.
   Ejecutar DESPUES de 00/05/07 (requiere el dominio completo + clientes semilla).
   ============================================================================ */
USE ExperienceHubDB;
GO
SET NOCOUNT ON;
GO

DECLARE @hoy date = CAST(GETDATE() AS date);

/* ----------------------------------------------------------------------------
   1) Beneficios de los planes (para que las experiencias premium e invitados
      sean reservables). Idempotente: fija los valores de cada plan conocido.
   ---------------------------------------------------------------------------- */
UPDATE PlanSuscripcion SET ReservasMensuales=5,  AccesoPremium=0, CantidadInvitados=0, AnticipacionMaximaDias=30, PrioridadListaEspera=0 WHERE Nombre=N'Básico';
UPDATE PlanSuscripcion SET ReservasMensuales=15, AccesoPremium=0, CantidadInvitados=1, AnticipacionMaximaDias=45, PrioridadListaEspera=0 WHERE Nombre=N'Estándar';
UPDATE PlanSuscripcion SET ReservasMensuales=30, AccesoPremium=1, CantidadInvitados=3, AnticipacionMaximaDias=60, PrioridadListaEspera=1 WHERE Nombre=N'Premium';
GO

/* ----------------------------------------------------------------------------
   2) Organizadores adicionales (idempotente) para experiencias mas variadas.
   ---------------------------------------------------------------------------- */
INSERT INTO Organizador (Nombre, Contacto, Telefono, Mail)
SELECT v.Nombre, v.Contacto, v.Telefono, v.Mail
FROM (VALUES
    (N'Sabores Urbanos', N'Paula Giménez', '11-5555-4000', 'reservas@saboresurbanos.com'),
    (N'Club de Arte',    N'Tomás Vega',    '11-5555-5000', 'info@clubdearte.com'),
    (N'Aventura Outdoor',N'Lucas Ríos',    '11-5555-6000', 'hola@aventuraoutdoor.com')
) AS v(Nombre, Contacto, Telefono, Mail)
WHERE NOT EXISTS (SELECT 1 FROM Organizador o WHERE o.Nombre = v.Nombre);
GO

/* ----------------------------------------------------------------------------
   3) Clientes nuevos para la demo (Nicolás y Valeria — para la lista de espera).
      Los 5 clientes semilla (Lucía, Martín, Sofía, Diego, Camila) ya existen.
   ---------------------------------------------------------------------------- */
INSERT INTO Cliente (Nombre, Apellido, DNI, Email, IdPlan, FechaAlta, FechaNacimiento, Activo, DVH)
SELECT v.Nombre, v.Apellido, v.DNI, v.Email,
       (SELECT TOP 1 IdPlan FROM PlanSuscripcion p WHERE p.Nombre = v.PlanNom),
       GETDATE(), v.FechaNac, 1, 0
FROM (VALUES
    (N'Nicolás', N'Herrera', '34555666', 'nicolas.herrera@mail.com', 'Tarjeta',  N'Estándar', CONVERT(date,'1993-05-20')),
    (N'Valeria', N'Soto',    '36777888', 'valeria.soto@mail.com',    'Efectivo', N'Básico',   CONVERT(date,'1996-09-12'))
) AS v(Nombre, Apellido, DNI, Email, MetodoPago, PlanNom, FechaNac)
WHERE NOT EXISTS (SELECT 1 FROM Cliente c WHERE c.Nombre = v.Nombre AND c.Apellido = v.Apellido);
GO

/* ----------------------------------------------------------------------------
   4) Ciudad de cada cliente (para respetar la regla de ciudad al reservar).
   ---------------------------------------------------------------------------- */
UPDATE c SET c.IdCiudad = ci.IdCiudad
FROM Cliente c
JOIN (VALUES
    (N'Lucía',   N'Fernández', N'CABA'),
    (N'Camila',  N'Torres',    N'CABA'),
    (N'Martín',  N'Gómez',     N'CABA'),
    (N'Nicolás', N'Herrera',   N'CABA'),
    (N'Valeria', N'Soto',      N'CABA'),
    (N'Sofía',   N'Rossi',     N'Córdoba'),
    (N'Diego',   N'Paz',       N'Rosario')
) AS v(Nombre, Apellido, Ciudad) ON v.Nombre = c.Nombre AND v.Apellido = c.Apellido
JOIN Ciudad ci ON ci.Nombre = v.Ciudad;
GO

/* ----------------------------------------------------------------------------
   5) Suscripcion ACTIVA y vigente para cada cliente (si no tiene ninguna).
      Inicio: 1ro del mes actual. Vencimiento: fin del mes +2 (futuro).
   ---------------------------------------------------------------------------- */
DECLARE @hoy2 date = CAST(GETDATE() AS date);
-- Inicio: 1ro del mes, DOS meses atras (cubre las reservas demo, que van hasta -25 dias respecto de
-- hoy); asi el backfill de IdSuscripcion (PN03) las asocia a esta suscripcion y no quedan en NULL.
-- Vencimiento: fin del mes +2 (futuro) → la suscripcion sigue Activa y vigente.
DECLARE @ini2 date = DATEFROMPARTS(YEAR(DATEADD(month, -2, @hoy2)), MONTH(DATEADD(month, -2, @hoy2)), 1);
INSERT INTO Suscripcion (IdCliente, IdPlan, FechaInicio, FechaVencimiento, Estado, ReservasConsumidasMes)
SELECT c.IdCliente, c.IdPlan,
       @ini2,
       EOMONTH(@hoy2, 2),
       0 /*Activa*/, 0
FROM Cliente c
WHERE c.IdPlan IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM Suscripcion s WHERE s.IdCliente = c.IdCliente);
GO

-- 5b) Normalizar: a lo sumo UNA suscripcion ACTIVA por cliente (la mas reciente). Si por
--     cargas previas hay varias activas, las demas pasan a Vencida (no se borran, por la FK
--     que Contratacion puede tener a IdSuscripcion). Deja coherente lo que toma la app
--     (ObtenerVigentePorCliente = la mas reciente por FechaInicio).
;WITH activas AS (
    SELECT IdSuscripcion,
           ROW_NUMBER() OVER (PARTITION BY IdCliente ORDER BY FechaInicio DESC, IdSuscripcion DESC) AS rn
    FROM Suscripcion WHERE Estado = 0 /*Activa*/
)
UPDATE s SET Estado = 2 /*Vencida*/
FROM Suscripcion s
JOIN activas a ON a.IdSuscripcion = s.IdSuscripcion
WHERE a.rn > 1;
GO

/* ----------------------------------------------------------------------------
   6) EXPERIENCIAS (aditivo e idempotente por nombre: agrega las que falten sin
      tocar las que ya existan). Fechas relativas a hoy:
      offset negativo = pasada (Finalizada=3); positivo = futura (Programada=0).
   ---------------------------------------------------------------------------- */
DECLARE @h date = CAST(GETDATE() AS date);
;WITH nuevas AS (
    SELECT * FROM (VALUES
        -- Pasadas (Finalizadas = 3) -> historial de asistencia
        (N'Noche de Teatro: Clásicos', N'Selección de escenas clásicas en vivo.',      N'Teatro',      N'CABA',    N'Av. Corrientes 1234', -20, '20:30', 120, N'Teatro Central',    40, 0, 0, 3),
        (N'Escape Room: El Faro',      N'Resolvé los enigmas del viejo faro.',         N'Escape Room', N'CABA',    N'Palermo',             -16, '17:00',  60, N'EscapeLab',          6,12, 0, 3),
        (N'Cata de Vinos de Autor',    N'Degustación guiada de vinos de autor.',       N'Cata',        N'CABA',    N'Recoleta',            -12, '19:00',  90, N'Bodega Los Andes',  12,18, 0, 3),
        -- Futuras (Programadas = 0)
        (N'Taller de Pintura al Óleo', N'Iniciación a la pintura al óleo.',            N'Pintura',     N'CABA',    N'Villa Crespo',          4, '16:00', 120, N'Club de Arte',      15, 0, 0, 0),
        (N'Clase de Cocina Italiana',  N'Pastas frescas paso a paso.',                 N'Cocina',      N'CABA',    N'Caballito',             7, '18:30', 150, N'Sabores Urbanos',   12, 0, 0, 0),
        (N'Cata de Vinos Premium',     N'Etiquetas premium con sommelier.',            N'Cata',        N'CABA',    N'Puerto Madero',        12, '19:30', 120, N'Bodega Los Andes',  10,18, 1, 0),
        (N'Escape Room: La Bóveda',    N'Robá el botín antes de que suene la alarma.', N'Escape Room', N'CABA',    N'Belgrano',             15, '17:00',  60, N'EscapeLab',          6,12, 0, 0),
        (N'Trekking Cerro Mirador',    N'Caminata guiada con vistas panorámicas.',     N'Aire Libre',  N'Córdoba', N'Sierras Chicas',       18, '08:00', 300, N'Aventura Outdoor',  20,14, 0, 0),
        (N'Salida de Fotografía Urbana',N'Recorrido fotográfico por el centro.',       N'Fotografía',  N'Rosario', N'Centro',               20, '10:00', 180, N'Club de Arte',      12, 0, 0, 0),
        (N'Obra: Tango y Luna',        N'Espectáculo de tango con orquesta en vivo.',  N'Teatro',      N'CABA',    N'San Telmo',            25, '21:00', 110, N'Teatro Central',    50, 0, 0, 0),
        (N'Degustación Gastronómica',  N'Menú de pasos con maridaje.',                 N'Gastronomía', N'Mendoza', N'Chacras de Coria',     30, '20:00', 120, N'Sabores Urbanos',   16,18, 1, 0),
        (N'Taller de Cerámica',        N'Modelado y esmaltado de piezas.',             N'Taller',      N'CABA',    N'Chacarita',            40, '15:00', 120, N'Club de Arte',      10, 0, 0, 0),
        (N'Ruta del Vino Premium',     N'Visita a bodegas con cata exclusiva.',        N'Cata',        N'Mendoza', N'Luján de Cuyo',        55, '11:00', 240, N'Bodega Los Andes',  14,18, 1, 0),
        (N'Escape Room Navideño',      N'Edición especial de fin de año.',             N'Escape Room', N'CABA',    N'Núñez',                72, '18:00',  60, N'EscapeLab',          6,10, 0, 0),
        (N'Concierto de Fin de Año',   N'Gran concierto para despedir el año.',        N'Cultural',    N'CABA',    N'Teatro Colón',         86, '21:30', 150, N'Teatro Central',    80, 0, 0, 0),
        (N'Clase de Cocina de Verano', N'Platos frescos y livianos para el verano.',   N'Cocina',      N'Rosario', N'Pichincha',           100, '19:00', 150, N'Sabores Urbanos',   12, 0, 0, 0),
        (N'Taller de Acuarela de Verano',N'Técnicas de acuarela al aire libre.',       N'Pintura',     N'CABA',    N'Parque Centenario',   110, '16:00', 120, N'Club de Arte',      15, 0, 0, 0),
        -- Experiencia COMPLETA (cupo chico) -> para demostrar la lista de espera
        (N'Masterclass de Alta Cocina',N'Clase magistral con chef invitado (cupo limitado).', N'Cocina', N'CABA', N'Palermo Hollywood',    22, '20:00', 180, N'Sabores Urbanos',    3, 0, 0, 0)
    ) AS v(Nombre, Descripcion, Cat, Ciu, Ubic, OffDias, Hora, Dur, Org, Cupo, Edad, Prem, Estado)
)
INSERT INTO Experiencia
    (Nombre, Descripcion, IdCategoria, IdCiudad, Ubicacion, Fecha, HoraInicio,
     DuracionMinutos, IdOrganizador, CupoMaximo, CupoDisponible, EdadMinima, Premium, Estado, DVH)
SELECT v.Nombre, v.Descripcion,
       (SELECT IdCategoria   FROM Categoria    WHERE Nombre = v.Cat),
       (SELECT IdCiudad      FROM Ciudad       WHERE Nombre = v.Ciu),
       v.Ubic, DATEADD(day, v.OffDias, @h), CONVERT(time(0), v.Hora),
       v.Dur,
       (SELECT IdOrganizador FROM Organizador  WHERE Nombre = v.Org),
       v.Cupo, v.Cupo, v.Edad, v.Prem, v.Estado, 0
FROM nuevas v
WHERE NOT EXISTS (SELECT 1 FROM Experiencia e WHERE e.Nombre = v.Nombre);
PRINT 'Demo: experiencias verificadas.';
GO

/* ----------------------------------------------------------------------------
   7) RESERVAS (aditivo e idempotente por cliente+experiencia). Vinculan
      cliente<->experiencia. Estado: 0 Pendiente, 1 Confirmada, 2 Cancelada, 3 Asistio.
      El empleado (vendedor) se toma del semilla L-001 si existe.
   ---------------------------------------------------------------------------- */
DECLARE @emp INT = (SELECT TOP 1 IdEmpleado FROM Empleado WHERE Legajo = 'L-001');
;WITH reservas AS (
    SELECT * FROM (VALUES
        -- Historial (Asistio = 3) sobre experiencias pasadas
        (N'Lucía',  N'Fernández', N'Noche de Teatro: Clásicos', 3, 1, -25, NULL),
        (N'Martín', N'Gómez',     N'Noche de Teatro: Clásicos', 3, 0, -25, NULL),
        (N'Camila', N'Torres',    N'Escape Room: El Faro',      3, 0, -18, NULL),
        (N'Lucía',  N'Fernández', N'Cata de Vinos de Autor',    3, 0, -14, NULL),
        (N'Camila', N'Torres',    N'Cata de Vinos de Autor',    3, 1, -14, NULL),
        -- Futuras confirmadas (1)
        (N'Lucía',  N'Fernández', N'Cata de Vinos Premium',     1, 1,  -3, NULL),
        (N'Camila', N'Torres',    N'Cata de Vinos Premium',     1, 2,  -3, NULL),
        (N'Lucía',  N'Fernández', N'Taller de Pintura al Óleo', 1, 0,  -4, NULL),
        (N'Martín', N'Gómez',     N'Taller de Pintura al Óleo', 1, 1,  -4, NULL),
        (N'Camila', N'Torres',    N'Clase de Cocina Italiana',  1, 0,  -5, NULL),
        (N'Martín', N'Gómez',     N'Escape Room: La Bóveda',    1, 0,  -6, NULL),
        (N'Sofía',  N'Rossi',     N'Trekking Cerro Mirador',    1, 0,  -2, NULL),
        (N'Diego',  N'Paz',       N'Salida de Fotografía Urbana',1,1,  -2, NULL),
        (N'Diego',  N'Paz',       N'Clase de Cocina de Verano', 1, 0,  -1, NULL),
        -- Confirmada (1) — antes Pendiente; crear+confirmar es atómico, ya no se siembran Pendientes.
        (N'Nicolás',N'Herrera',   N'Obra: Tango y Luna',        1, 0,  -1, NULL),
        -- Cancelada (2) con motivo
        (N'Valeria',N'Soto',      N'Taller de Cerámica',        2, 0,  -6, N'El cliente no puede asistir por viaje.'),
        -- Experiencia COMPLETA: 3 reservas llenan el cupo (CupoMaximo = 3)
        (N'Lucía',  N'Fernández', N'Masterclass de Alta Cocina',1, 0,  -5, NULL),
        (N'Camila', N'Torres',    N'Masterclass de Alta Cocina',1, 0,  -5, NULL),
        (N'Martín', N'Gómez',     N'Masterclass de Alta Cocina',1, 0,  -5, NULL)
    ) AS v(Nombre, Apellido, ExpNombre, Estado, Inv, ROff, Motivo)
)
INSERT INTO Reserva
    (IdCliente, IdExperiencia, IdEmpleado, Estado, FechaReserva, CantidadInvitados, FechaCancelacion, MotivoCancelacion, DVH)
SELECT cl.IdCliente, ex.IdExperiencia, @emp, v.Estado,
       DATEADD(day, v.ROff, GETDATE()), v.Inv,
       CASE WHEN v.Estado = 2 THEN DATEADD(day, v.ROff + 1, GETDATE()) END,
       CASE WHEN v.Estado = 2 THEN v.Motivo END,
       0
FROM reservas v
JOIN Cliente     cl ON cl.Nombre = v.Nombre AND cl.Apellido = v.Apellido
JOIN Experiencia ex ON ex.Nombre = v.ExpNombre
-- Anticipación máxima del plan del cliente (el de su suscripción más reciente o, si no tiene,
-- el plan del cliente): NO se genera una reserva hecha más días antes de los que permite el plan
-- (misma regla que BLL.Reserva / BE.CompatibilidadReserva).
OUTER APPLY (SELECT TOP 1 p.AnticipacionMaximaDias AS Antic FROM Suscripcion s
             JOIN PlanSuscripcion p ON p.IdPlan = s.IdPlan
             WHERE s.IdCliente = cl.IdCliente ORDER BY s.FechaInicio DESC) sp
OUTER APPLY (SELECT p.AnticipacionMaximaDias AS Antic FROM PlanSuscripcion p WHERE p.IdPlan = cl.IdPlan) cp
WHERE NOT EXISTS (SELECT 1 FROM Reserva r WHERE r.IdCliente = cl.IdCliente AND r.IdExperiencia = ex.IdExperiencia)
  AND DATEDIFF(DAY, DATEADD(day, v.ROff, GETDATE()), ex.Fecha) <= ISNULL(sp.Antic, ISNULL(cp.Antic, 30));
PRINT 'Demo: reservas verificadas.';
GO

/* ----------------------------------------------------------------------------
   8) Recalcular el cupo disponible de cada experiencia segun sus reservas NO
      canceladas (1 lugar + invitados por reserva), y marcar Completa las que
      quedaron sin cupo (futuras). Mantiene coherente lo que ve la UI.
   ---------------------------------------------------------------------------- */
UPDATE e SET CupoDisponible =
    CASE WHEN e.CupoMaximo - ISNULL(r.Usados, 0) < 0 THEN 0
         ELSE e.CupoMaximo - ISNULL(r.Usados, 0) END
FROM Experiencia e
LEFT JOIN (
    SELECT IdExperiencia, SUM(1 + CantidadInvitados) AS Usados
    FROM Reserva WHERE Estado IN (0,1,3,4)   -- no cuentan las canceladas (2)
    GROUP BY IdExperiencia
) r ON r.IdExperiencia = e.IdExperiencia;
GO

-- Futuras sin cupo -> Completa (candidatas a lista de espera).
UPDATE Experiencia SET Estado = 1 /*Completa*/
WHERE Estado = 0 /*Programada*/ AND CupoDisponible <= 0
  AND (CAST(Fecha AS datetime) + CAST(HoraInicio AS datetime)) > GETDATE();
GO

/* ----------------------------------------------------------------------------
   9) LISTA DE ESPERA sobre la experiencia completa (FIFO). Solo si no hay cola.
   ---------------------------------------------------------------------------- */
IF EXISTS (SELECT 1 FROM Experiencia WHERE Nombre = N'Masterclass de Alta Cocina' AND CupoDisponible <= 0)
   AND NOT EXISTS (SELECT 1 FROM ListaEspera le
                   JOIN Experiencia e ON e.IdExperiencia = le.IdExperiencia
                   WHERE e.Nombre = N'Masterclass de Alta Cocina')
BEGIN
    DECLARE @idExpLE INT = (SELECT IdExperiencia FROM Experiencia WHERE Nombre = N'Masterclass de Alta Cocina');
    INSERT INTO ListaEspera (IdExperiencia, IdCliente, Posicion, FechaIngreso, Estado, FechaOferta)
    SELECT @idExpLE, cl.IdCliente, v.Pos, DATEADD(day, v.OffDias, GETDATE()), 0 /*Esperando*/, NULL
    FROM (VALUES
        (N'Nicolás', N'Herrera', 1, -4),
        (N'Valeria', N'Soto',    2, -3)
    ) AS v(Nombre, Apellido, Pos, OffDias)
    JOIN Cliente cl ON cl.Nombre = v.Nombre AND cl.Apellido = v.Apellido;
    PRINT 'Demo: lista de espera cargada.';
END
GO

/* ----------------------------------------------------------------------------
   10) ReservasConsumidasMes por suscripcion = reservas NO canceladas del cliente
       cuya experiencia cae en el mes actual (para que "X de N este mes" sea real).
   ---------------------------------------------------------------------------- */
UPDATE s SET ReservasConsumidasMes = ISNULL(x.Consumidas, 0)
FROM Suscripcion s
LEFT JOIN (
    SELECT r.IdCliente, COUNT(*) AS Consumidas
    FROM Reserva r
    JOIN Experiencia e ON e.IdExperiencia = r.IdExperiencia
    WHERE r.Estado IN (0,1,3,4)
      AND YEAR(e.Fecha) = YEAR(GETDATE()) AND MONTH(e.Fecha) = MONTH(GETDATE())
    GROUP BY r.IdCliente
) x ON x.IdCliente = s.IdCliente;
GO

-- 10b) Sellar el PeriodoConsumo al mes actual en las suscripciones que no lo tengan, para que la
--      tarea de arranque (ciclo de vida) NO reinicie el consumo recien calculado.
UPDATE Suscripcion SET PeriodoConsumo = DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1)
WHERE PeriodoConsumo IS NULL;
GO

/* ----------------------------------------------------------------------------
   11) Forzar el recalculo de integridad (DVH/DVV) en el proximo arranque para
       las tablas de negocio tocadas (se auto-reparan sin bloquear el login).
   ---------------------------------------------------------------------------- */
UPDATE Experiencia SET DVH = 0;
UPDATE Reserva     SET DVH = 0;
UPDATE Cliente     SET DVH = 0;
IF EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Experiencia') UPDATE DVVertical SET DVV = 0 WHERE NombreTabla = 'Experiencia';
IF EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Reserva')     UPDATE DVVertical SET DVV = 0 WHERE NombreTabla = 'Reserva';
IF EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = 'Cliente')     UPDATE DVVertical SET DVV = 0 WHERE NombreTabla = 'Cliente';
GO

PRINT 'ExperienceHub — datos demo cargados (experiencias, suscripciones, reservas, lista de espera).';
GO

-- ===================================================================
-- MODULO: 13_Usuarios_Canonicos.sql
-- ===================================================================
/* ============================================================================
   13 - USUARIOS CANONICOS ExperienceHub (un usuario por rol)
   ----------------------------------------------------------------------------
   Normaliza la tabla Usuario al set definitivo del sistema, dejando EXACTAMENTE
   6 usuarios canonicos (uno por rol) con clave = usuario + "1!":

     admin / admin1!             -> Administrador
     agente / agente1!           -> Agente de Reservas
     coordinador / coordinador1! -> Coordinador de Experiencias
     caja / caja1!               -> Caja
     auditor / auditor1!         -> Auditor
     gerente / gerente1!         -> Gerente de Operaciones (PN03 - Planificacion)

   Reemplaza los usuarios heredados (vendedor/gcomercial/ginventario/operador/
   stock/logistico/encargado/supervisor) del andamiaje WardrobeFlow. admin2 y los
   usuarios creados desde la aplicación (activos o archivados) NO se tocan.

   Las claves son hashes PBKDF2-SHA256 generados con Seguridad.Encriptador.Hash
   (salt+hash Base64); fueron verificados con VerificarContrasena.

   Idempotente y determinista: se puede correr varias veces y siempre converge a
   los 6 usuarios. Ejecutar AL FINAL (despues de 06/08 y del seed base).
   ============================================================================ */
SET NOCOUNT ON;
GO

/* 1) Renombrar los equivalentes heredados (preserva Id, vinculos de Empleado y
      Bitacora). Solo si el nombre canonico no existe todavia. */
IF EXISTS (SELECT 1 FROM Usuario WHERE Username='gcomercial') AND NOT EXISTS (SELECT 1 FROM Usuario WHERE Username='agente')
    UPDATE Usuario SET Username='agente' WHERE Username='gcomercial';
IF EXISTS (SELECT 1 FROM Usuario WHERE Username='encargado') AND NOT EXISTS (SELECT 1 FROM Usuario WHERE Username='coordinador')
    UPDATE Usuario SET Username='coordinador' WHERE Username='encargado';
GO

/* 2) Asegurar que existan los 6 canonicos (insertar los que falten). La clave real
      se fija en el paso 3; aca va un placeholder. */
INSERT INTO Usuario (Username, Clave, Rol, Perfil, Estado, IntentosFallidos, DVH, IdIdioma, Activo)
SELECT v.U, '-', v.R, v.R, 1, 0, 0, 'ES', 1
FROM (VALUES ('admin','Administrador'), ('agente','Agente de Reservas'),
             ('coordinador','Coordinador de Experiencias'), ('caja','Caja'), ('auditor','Auditor'),
             ('gerente','Gerente de Operaciones')) AS v(U, R)
WHERE NOT EXISTS (SELECT 1 FROM Usuario u WHERE u.Username = v.U);
GO

/* 3) Fijar Rol/Perfil + clave (hash real) + estado limpio (activo, sin bloqueos,
      sin cambio forzado) en los 6 canonicos. */
UPDATE Usuario SET Rol='Administrador', Perfil='Administrador',
    Clave='/uRWTqyZXDCEcN9brt2JJpHzr4YVzlW6nLZ58fvxdvV21ax6sCilXwplAscXjrTK',
    Activo=1, IntentosFallidos=0, CantidadBloqueos=0, FechaBloqueo=NULL, RequiereCambioClave=0 WHERE Username='admin';
UPDATE Usuario SET Rol='Agente de Reservas', Perfil='Agente de Reservas',
    Clave='sS99ahwf6AeZYIo/lTNYRRWxo0ksv525P1BDlUkqvkfwQy67yczO26L6MIemcJSK',
    Activo=1, IntentosFallidos=0, CantidadBloqueos=0, FechaBloqueo=NULL, RequiereCambioClave=0 WHERE Username='agente';
UPDATE Usuario SET Rol='Coordinador de Experiencias', Perfil='Coordinador de Experiencias',
    Clave='0ruDnB0C/uyzwFbrZeF2unKtiBN7k0OZS+6jZR0ydvcHkY8fHtE0EmJhCLc//1Fm',
    Activo=1, IntentosFallidos=0, CantidadBloqueos=0, FechaBloqueo=NULL, RequiereCambioClave=0 WHERE Username='coordinador';
UPDATE Usuario SET Rol='Caja', Perfil='Caja',
    Clave='kIoCLIxyY+2/wuvPpTyrPB7F5ajwV4oieXky1GZ+bDdPa2c9WjK0egU9BdITegrG',
    Activo=1, IntentosFallidos=0, CantidadBloqueos=0, FechaBloqueo=NULL, RequiereCambioClave=0 WHERE Username='caja';
UPDATE Usuario SET Rol='Auditor', Perfil='Auditor',
    Clave='nK1gJIHA4+8FJqwcISUgD1wHPKl9e+hlwGVO7c+L0EGR64gP5QPix+L1WBlId1+r',
    Activo=1, IntentosFallidos=0, CantidadBloqueos=0, FechaBloqueo=NULL, RequiereCambioClave=0 WHERE Username='auditor';
-- PN03: el Gerente de Operaciones (rol creado en el 22) planifica la oferta: tablero, planes de
-- acción, aprobación y cierre. Mismo mecanismo que el resto de los canónicos.
UPDATE Usuario SET Rol='Gerente de Operaciones', Perfil='Gerente de Operaciones',
    Clave='NV2Vk0UD5Aobi0p/e0azbq1PsePQqUIFrdzBoFHjjtPnJEVMwb4I3l9/pL7rqSHq',
    Activo=1, IntentosFallidos=0, CantidadBloqueos=0, FechaBloqueo=NULL, RequiereCambioClave=0 WHERE Username='gerente';
GO

/* 4) Vincular Empleados a los operativos (el Agente necesita Empleado para reservar). */
IF OBJECT_ID('Empleado','U') IS NOT NULL
BEGIN
    UPDATE Empleado SET IdUsuario = (SELECT IdUsuario FROM Usuario WHERE Username='agente')       WHERE Legajo='L-001';
    UPDATE Empleado SET IdUsuario = (SELECT IdUsuario FROM Usuario WHERE Username='coordinador')  WHERE Legajo='L-002';
    UPDATE Empleado SET IdUsuario = (SELECT IdUsuario FROM Usuario WHERE Username='caja')          WHERE Legajo='L-003';
END
GO

/* 5) Limpiar referencias FK de los usuarios NO canonicos y borrarlos. */
DECLARE @nocanon TABLE (Id INT);
-- Solo los usuarios HEREDADOS del andamiaje WardrobeFlow (lista cerrada). No se tocan admin2 (lo
-- crea/gestiona la app al arrancar) ni los usuarios creados desde la aplicación, activos o archivados:
-- reinstalar sobre una base en uso no debe borrar usuarios ni desvincular su bitácora.
INSERT INTO @nocanon SELECT IdUsuario FROM Usuario
WHERE Username IN ('vendedor','gcomercial','ginventario','operador','stock','logistico','encargado','supervisor');

-- Unicas FKs reales hacia Usuario: HistorialUsuario, Preferencia, Bitacora,
-- BitacoraNegocio, Empleado. Se limpian/null-ean antes de borrar los usuarios.
DELETE FROM HistorialUsuario WHERE IdUsuario IN (SELECT Id FROM @nocanon);
DELETE FROM Preferencia      WHERE IdUsuario IN (SELECT Id FROM @nocanon);
UPDATE Bitacora        SET usuario   = NULL WHERE usuario   IN (SELECT Id FROM @nocanon);
UPDATE BitacoraNegocio SET IdUsuario = NULL WHERE IdUsuario IN (SELECT Id FROM @nocanon);
UPDATE Empleado        SET IdUsuario = NULL WHERE IdUsuario IN (SELECT Id FROM @nocanon);

DELETE FROM Usuario WHERE IdUsuario IN (SELECT Id FROM @nocanon);
GO

/* 6) Recalculo UNICO del DV de Usuario en el proximo arranque (Username/Clave estan
      en el DVH). No bloquea el login: mismo mecanismo que el resto del instalador. */
UPDATE Usuario SET DVH = 0;
GO
IF EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla='Usuario')
    UPDATE DVVertical SET DVV=0 WHERE NombreTabla='Usuario';
ELSE
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('Usuario', 0, GETDATE());
GO
IF EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla='__FormatoDVUsuario__')
    UPDATE DVVertical SET DVV=1, FechaCalculo=GETDATE() WHERE NombreTabla='__FormatoDVUsuario__';
ELSE
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('__FormatoDVUsuario__', 1, GETDATE());
GO

PRINT 'Usuarios canonicos: admin, agente, coordinador, caja, auditor, gerente (clave = usuario + 1!).';
GO

/* ============================================================================
   15 — (RETIRADO) MembresiaForm fue eliminado: la comercializacion se opera por
   NuevaContratacionForm / CobrosPendientesForm / FormalizacionForm, cada una gateada
   por su patente (mnuContratacionVenta / mnuContratacionCaja). Ya no se mapean
   controles de MembresiaForm. Se limpia cualquier mapeo residual (idempotente).
   ============================================================================ */
DELETE FROM ControlMapeado WHERE Formulario = 'MembresiaForm';
GO

-- ===================================================================
-- MODULO: 16_PN03_Cancelacion.sql
-- ===================================================================
/* ============================================================================
   16 - PN03 : Cancelacion de reserva y reasignacion de cupo por lista de espera
   ----------------------------------------------------------------------------
   Agrega lo que PN03 necesita en BD, todo idempotente:

   1) Tabla [Parametro] (clave/valor) con los parametros de negocio configurables
      de la oferta de cupo (regla 5), leidos por BLL.Configuracion:
        - OfertaVencimientoHoras = 24  -> plazo de respuesta de una oferta.
        - OfertaMargenInicioHoras = 24 -> margen minimo antes del inicio: pasado
          ese punto la oferta vence y el cupo queda libre para reserva directa.

   2) Patentes de accion separadas (regla 9), ADITIVAS (no se quita ninguna
      patente existente, nadie pierde acceso):
        - mnuReservasCancelar     -> Cancelar Reservas      (Agente de Reservas + Admin)
        - mnuExperienciasCancelar -> Cancelar Experiencias  (Coordinador + Admin)
      ("Gestionar Lista de Espera" ya existe como mnuListaEspera).

   No se agregan columnas a tablas con DVH, por lo que no hace falta recalcular
   DVH/DVV en este script. Pensado para ejecutarse sobre bases ya instaladas; en
   instalaciones limpias el mismo contenido va al final de 00_Instalacion_Completa.sql.
   ============================================================================ */

-- 1) Parametros de negocio -------------------------------------------------
IF OBJECT_ID('Parametro','U') IS NULL
BEGIN
    CREATE TABLE Parametro (
        Clave       NVARCHAR(100) NOT NULL PRIMARY KEY,
        Valor       NVARCHAR(400) NOT NULL,
        Descripcion NVARCHAR(400) NULL
    );
    PRINT 'Tabla Parametro creada.';
END
GO
IF NOT EXISTS (SELECT 1 FROM Parametro WHERE Clave = 'OfertaVencimientoHoras')
    INSERT INTO Parametro (Clave, Valor, Descripcion) VALUES
        ('OfertaVencimientoHoras', '24',
         N'PN03 (regla 5) - Horas de vigencia de una oferta de cupo de lista de espera antes de vencer y pasar al siguiente.');
IF NOT EXISTS (SELECT 1 FROM Parametro WHERE Clave = 'OfertaMargenInicioHoras')
    INSERT INTO Parametro (Clave, Valor, Descripcion) VALUES
        ('OfertaMargenInicioHoras', '24',
         N'PN03 (regla 5) - Margen minimo antes del inicio: si falta menos, la oferta vence y el cupo queda libre para reserva directa.');
GO
PRINT 'PN03: parametros de la oferta de cupo verificados.';
GO

-- 2) Patentes de accion separadas (regla 9) --------------------------------
DECLARE @nuevasPat TABLE (NombreMenu NVARCHAR(100), Nombre NVARCHAR(150));
INSERT INTO @nuevasPat VALUES
    (N'mnuReservasCancelar',     N'Cancelar Reservas'),
    (N'mnuExperienciasCancelar', N'Cancelar Experiencias');

INSERT INTO Permiso (Nombre, NombreMenu, EsFamilia, EsRol, Estado)
SELECT n.Nombre, n.NombreMenu, 0, 0, 1
FROM @nuevasPat n
WHERE NOT EXISTS (SELECT 1 FROM Permiso p WHERE p.NombreMenu = n.NombreMenu);
GO

-- 3) Conceder las patentes a los roles correctos (ADITIVO) -----------------
DECLARE @admin  INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE EsRol=1 AND Nombre LIKE '%Administrador%' ORDER BY IdPermiso);
DECLARE @agente INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE EsRol=1 AND Nombre = N'Agente de Reservas'          ORDER BY IdPermiso);
DECLARE @coord  INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE EsRol=1 AND Nombre = N'Coordinador de Experiencias' ORDER BY IdPermiso);

-- Cancelar Reservas -> Agente de Reservas + Administrador
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT r.IdRol, p.IdPermiso
FROM (SELECT @agente AS IdRol UNION ALL SELECT @admin) r
JOIN Permiso p ON p.NombreMenu = 'mnuReservasCancelar' AND p.EsRol = 0
WHERE r.IdRol IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = r.IdRol AND x.IdHijo = p.IdPermiso);

-- Cancelar Experiencias -> Coordinador de Experiencias + Administrador
INSERT INTO PermisoRelacion (IdPadre, IdHijo)
SELECT r.IdRol, p.IdPermiso
FROM (SELECT @coord AS IdRol UNION ALL SELECT @admin) r
JOIN Permiso p ON p.NombreMenu = 'mnuExperienciasCancelar' AND p.EsRol = 0
WHERE r.IdRol IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM PermisoRelacion x WHERE x.IdPadre = r.IdRol AND x.IdHijo = p.IdPermiso);
GO
PRINT 'PN03: patentes de cancelacion (Reservas/Experiencias) creadas y asignadas a los roles.';
GO

-- 4) Reserva.IdSuscripcion: con que suscripcion se hizo la reserva -----------
-- Necesario para devolver el beneficio del plan a la suscripcion CORRECTA (regla 2):
-- la que consumio la reserva, y solo si sigue vigente. NO entra al DVH de Reserva
-- (DV_Columnas no cambia), por lo que no hace falta recalcular DVH/DVV por esta columna.
IF COL_LENGTH('Reserva','IdSuscripcion') IS NULL
    ALTER TABLE Reserva ADD IdSuscripcion INT NULL REFERENCES Suscripcion(IdSuscripcion);
GO
-- Backfill para filas previas a PN03 (solo las que no tienen suscripcion asignada): la suscripcion
-- del cliente cuyo PERIODO [FechaInicio <= FechaReserva < FechaVencimiento] contiene la fecha de la
-- reserva. Si hay 0 o mas de 1 coincidencia, queda NULL (ambiguo / indeterminable). Idempotente:
-- nunca pisa un valor ya asignado por la app.
UPDATE r
SET r.IdSuscripcion = x.IdSub
FROM Reserva r
CROSS APPLY (
    SELECT CASE WHEN COUNT(*) = 1 THEN MIN(s.IdSuscripcion) ELSE NULL END AS IdSub
    FROM Suscripcion s
    WHERE s.IdCliente   = r.IdCliente
      AND s.FechaInicio <= r.FechaReserva
      AND (s.FechaVencimiento IS NULL OR r.FechaReserva < s.FechaVencimiento)
) x
WHERE r.IdSuscripcion IS NULL;
GO
PRINT 'PN03: columna Reserva.IdSuscripcion verificada y backfilleada.';
GO
-- IdSuscripcion ahora entra al DVH de Reserva (DAL.Reserva.DV_Columnas). El DVH/DVV lo calcula
-- el algoritmo de la app (C#), NO se puede recalcular en T-SQL. Para re-sellar con el formato nuevo
-- SIN que la verificacion lo trate como corrupcion, se resetea el DVH de Reserva, se borra su DVV y
-- se deja un MARCADOR de re-sellado (__Reseal:Reserva): en el primer arranque la verificacion ve el
-- marcador, re-sella el DVH/DVV (ahora con IdSuscripcion) y consume el marcador (queda ÍNTEGRO).
-- Sin ese marcador, un DVH en NULL se trataria como manipulacion. Idempotente.
UPDATE Reserva SET DVH = NULL WHERE DVH IS NOT NULL;
GO
DELETE FROM DVVertical WHERE NombreTabla = 'Reserva';
GO
IF NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = '__Reseal:Reserva')
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('__Reseal:Reserva', 1, GETDATE());
GO
PRINT 'PN03: DVH/DVV de Reserva reseteado + marcador de re-sellado (IdSuscripcion en el DVH).';
GO

-- Instalacion limpia: las tablas de negocio protegidas nacen con DVH sin calcular (el algoritmo es
-- de la app). Se deja un marcador de re-sellado por tabla AUN NO SELLADA (sin fila DVV propia) para
-- que el primer arranque las selle de forma AUTORIZADA. En bases ya selladas no se toca nada (el
-- criterio de integridad trata un DVH en NULL sin marcador como corrupcion). Idempotente.
DECLARE @prot TABLE (T NVARCHAR(100));
INSERT INTO @prot VALUES (N'Cliente'), (N'Empleado'), (N'Experiencia'), (N'Organizador');
INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo)
SELECT N'__Reseal:' + p.T, 1, GETDATE()
FROM @prot p
-- "aun no sellada" = sin fila DVV propia O con DVV = 0 (placeholder sin sellar). Un DVV<>0 significa
-- que la app ya sello la tabla: en ese caso NO se pone marcador (un DVH en NULL sin marcador = corrupcion).
WHERE NOT EXISTS (SELECT 1 FROM DVVertical d WHERE d.NombreTabla = p.T AND d.DVV <> 0)
  AND NOT EXISTS (SELECT 1 FROM DVVertical d WHERE d.NombreTabla = N'__Reseal:' + p.T);
GO
PRINT 'PN03: marcadores de re-sellado de tablas de negocio verificados (instalacion limpia).';
GO

-- 5) Mapeo de los botones de cancelacion a su patente (regla 9) --------------
-- FormBase aplica ManejadorSeguridad por form.Name + NombreControl: cada boton de cancelar
-- queda visible solo para los roles con la patente correspondiente (el Admin ve todo por bypass).
INSERT INTO ControlMapeado (IdPermiso, Formulario, NombreControl)
SELECT p.IdPermiso, v.Formulario, v.NombreControl
FROM (VALUES
    ('mnuReservasCancelar',     'Reservas',     'btnCancelarReserva'),
    ('mnuExperienciasCancelar', 'Experiencias', 'btnCancelarExperiencia')
) AS v(NombreMenu, Formulario, NombreControl)
INNER JOIN Permiso p ON p.NombreMenu = v.NombreMenu
                    AND ISNULL(p.EsFamilia,0) = 0 AND ISNULL(p.EsRol,0) = 0
WHERE NOT EXISTS (SELECT 1 FROM ControlMapeado x
                  WHERE x.Formulario = v.Formulario AND x.NombreControl = v.NombreControl);
GO
PRINT 'PN03: mapeo de botones Cancelar (Reservas/Experiencias) aplicado.';
GO

-- ===================================================================
-- MODULO: 17_Limpieza_Legacy.sql
-- ===================================================================
/* ============================================================================
   17 - Limpieza de objetos LEGACY (WardrobeFlow) que ExperienceHub no usa
   ----------------------------------------------------------------------------
   Idempotente (IF EXISTS / COL_LENGTH). Elimina las tablas, patentes y marcas de
   dígito verificador heredadas del base WardrobeFlow y que el runtime de
   ExperienceHub no referencia (usa Reserva/ReservaHistorial/Experiencia/ListaEspera).

   Se aplica tanto en instalaciones nuevas (al final de 00_Instalacion_Completa.sql)
   como en la migración post-restore (DAL.Migracion), para que un backup viejo quede
   limpio al restaurarlo. Con el criterio de integridad nuevo, dejar una tabla
   "registrada" (en DVVertical) que no existe NO debe ocurrir: por eso también se
   quitan sus filas/marcadores de DVVertical.
   ============================================================================ */

-- 1) Desarmar FKs de BitacoraNegocio -> Pedido/Prenda si un backup viejo las trajo.
IF OBJECT_ID('BitacoraNegocio','U') IS NOT NULL
BEGIN
    DECLARE @dropFk NVARCHAR(MAX) = N'';
    SELECT @dropFk = @dropFk + 'ALTER TABLE BitacoraNegocio DROP CONSTRAINT ' + QUOTENAME(fk.name) + ';'
    FROM sys.foreign_keys fk
    WHERE fk.parent_object_id = OBJECT_ID('BitacoraNegocio')
      AND OBJECT_NAME(fk.referenced_object_id) IN ('Pedido','Prenda');
    IF @dropFk <> N'' EXEC sp_executesql @dropFk;
END
GO
-- 1b) Si el backup viejo trae las columnas con el nombre legacy, renombrarlas a las vivas.
IF COL_LENGTH('BitacoraNegocio','IdReserva') IS NULL AND COL_LENGTH('BitacoraNegocio','IdPedido') IS NOT NULL
    EXEC sp_rename 'BitacoraNegocio.IdPedido', 'IdReserva', 'COLUMN';
GO
IF COL_LENGTH('BitacoraNegocio','IdExperiencia') IS NULL AND COL_LENGTH('BitacoraNegocio','IdPrenda') IS NOT NULL
    EXEC sp_rename 'BitacoraNegocio.IdPrenda', 'IdExperiencia', 'COLUMN';
GO

-- 2) Tablas legacy (hijas primero por las FKs).
IF OBJECT_ID('PedidoPrenda','U')        IS NOT NULL DROP TABLE PedidoPrenda;
IF OBJECT_ID('PedidoHistorial','U')     IS NOT NULL DROP TABLE PedidoHistorial;
IF OBJECT_ID('MantenimientoPrenda','U') IS NOT NULL DROP TABLE MantenimientoPrenda;
IF OBJECT_ID('Pedido','U')              IS NOT NULL DROP TABLE Pedido;
IF OBJECT_ID('Prenda','U')              IS NOT NULL DROP TABLE Prenda;
GO

-- 3) Filas de DVVertical de tablas legacy + sus marcadores de re-sellado.
IF OBJECT_ID('DVVertical','U') IS NOT NULL
    DELETE FROM DVVertical WHERE NombreTabla IN
        ('Pedido','Prenda','PedidoPrenda','PedidoHistorial','MantenimientoPrenda',
         '__Reseal:Pedido','__Reseal:Prenda','__Reseal:PedidoPrenda','__Reseal:PedidoHistorial','__Reseal:MantenimientoPrenda');
GO

-- 4) Patentes muertas que el módulo 05 NO renombra a dominio: mnuOutfits (y mnuStock,
--    que 05 ya elimina; acá de forma defensiva). NO se tocan mnuPrendas/mnuStockEditar/
--    mnuPedidos*, que 05 RENOMBRA a las patentes vivas (mnuExperiencias*/mnuReservas*).
--    Se limpian primero las referencias (PermisoRelacion / RolPermiso / ControlMapeado)
--    para no violar FKs, y recién después la fila de Permiso. Patrón idéntico al del 05.
DECLARE @muerta NVARCHAR(100);
DECLARE curMuertas CURSOR LOCAL FAST_FORWARD FOR
    SELECT NombreMenu FROM (VALUES (N'mnuOutfits'), (N'mnuStock')) AS v(NombreMenu);
OPEN curMuertas;
FETCH NEXT FROM curMuertas INTO @muerta;
WHILE @@FETCH_STATUS = 0
BEGIN
    DECLARE @idPat INT = (SELECT IdPermiso FROM Permiso WHERE NombreMenu = @muerta);
    IF @idPat IS NOT NULL
    BEGIN
        DELETE FROM PermisoRelacion WHERE IdPadre = @idPat OR IdHijo = @idPat;
        IF COL_LENGTH('RolPermiso','IdPermiso')     IS NOT NULL DELETE FROM RolPermiso     WHERE IdPermiso = @idPat;
        IF COL_LENGTH('ControlMapeado','IdPermiso') IS NOT NULL DELETE FROM ControlMapeado WHERE IdPermiso = @idPat;
        DELETE FROM Permiso WHERE IdPermiso = @idPat;
    END
    FETCH NEXT FROM curMuertas INTO @muerta;
END
CLOSE curMuertas;
DEALLOCATE curMuertas;
GO
PRINT 'Limpieza legacy (tablas/patentes/DV de WardrobeFlow) aplicada.';
GO

-- ===================================================================
-- MODULO: 19_Datos_Demo_Situaciones.sql
-- ===================================================================
/* ============================================================================
   19 - DATOS DEMO : clientes en DISTINTAS SITUACIONES de PN01/PN02
   ----------------------------------------------------------------------------
   Suma clientes de demostración que cubren cada estado del proceso, para poder
   recorrer las pantallas sin cargar datos a mano:
     • Suscripción: Activa con cupo / Activa sin cupo / Por vencer / Vencida /
       Suspendida / Premium.
     • Sin suscripción (para contratar).
     • Contratación Pendiente de pago (0, 1 y 2 intentos fallidos) → Caja.
     • Contratación Pagada sin formalizar (pago único y en cuotas) → Para formalizar.
     • Clientes extra (volumen / lista de espera).

   Idempotente: cada cliente se inserta por DNI con WHERE NOT EXISTS; las
   suscripciones/contrataciones solo se crean si el cliente aún no las tiene.
   El DNI va en texto plano (la app lo tolera: TryDesencriptar acepta legacy).
   Cliente es tabla protegida con DV → al final se deja el marcador de re-sellado
   para que el próximo arranque recalcule DVH/DVV y la integridad quede ÍNTEGRO.

   Enums:  Suscripcion 0=Activa 1=Suspendida 2=Vencida
           Contratacion 0=Pendiente 1=Pagada 2=Cancelada 3=Formalizada
           MedioPago    0=Efectivo 1=Tarjeta 2=Transferencia
   ============================================================================ */

-- 0) Arreglo de dato roto: nombre con mojibake por encoding ('NicolÃ¡s' → 'Nicolás').
UPDATE Cliente SET Nombre = N'Nicolás'
WHERE Apellido = N'Herrera' AND Nombre LIKE N'Nicol%s' AND Nombre <> N'Nicolás';
GO

-- 1) Alta de clientes demo (por DNI, idempotente) -------------------------------
DECLARE @nuevos TABLE (DNI VARCHAR(20), Nombre NVARCHAR(100), Apellido NVARCHAR(100), IdCiudad INT, FechaNac DATE);
INSERT INTO @nuevos VALUES
 ('40100001', N'Juliana',   N'Ríos',      1, '1992-04-12'),
 ('40100002', N'Tomás',     N'Vega',      1, '1988-09-03'),
 ('40100003', N'Carla',     N'Núñez',     2, '1995-01-25'),
 ('40100004', N'Marcos',    N'Benítez',   3, '1983-11-17'),
 ('40100005', N'Paula',     N'Sosa',      4, '1990-06-30'),
 ('40100006', N'Iván',      N'Córdoba',   1, '1986-02-08'),
 ('40100011', N'Florencia', N'Díaz',      2, '1999-07-19'),
 ('40100012', N'Ramiro',    N'Acosta',    1, '1991-03-05'),
 ('40100013', N'Lucas',     N'Medina',    5, '1987-12-22'),
 ('40100014', N'Agustina',  N'Ferreyra',  3, '1996-08-14'),
 ('40100015', N'Bruno',     N'Castro',    1, '1984-05-11'),
 ('40100016', N'Daniela',   N'Ponce',     4, '1993-10-02'),
 ('40100021', N'Hernán',    N'Rivas',     2, '1989-01-09'),
 ('40100022', N'Micaela',   N'Luna',      1, '1997-04-27'),
 ('40100023', N'Gonzalo',   N'Ibarra',    5, '1985-07-07'),
 ('40100024', N'Rocío',     N'Herrera',   3, '1994-09-16'),
 ('40100025', N'Emiliano',  N'Paz',       1, '1990-12-01');

INSERT INTO Cliente (Nombre, Apellido, DNI, Email, IdCiudad, FechaAlta, FechaNacimiento, Activo, DVH)
SELECT n.Nombre, n.Apellido, n.DNI,
       LOWER(n.Nombre) + '.' + LOWER(n.Apellido) + '@mail.com', n.IdCiudad, GETDATE(), n.FechaNac, 1, 0
FROM @nuevos n
WHERE NOT EXISTS (SELECT 1 FROM Cliente c WHERE c.DNI = n.DNI);
GO
PRINT 'Demo situaciones: clientes verificados.';
GO

-- 2) Suscripciones según situación (solo si el cliente aún no tiene ninguna) -----
-- Los IdPlan se resuelven por NOMBRE (no hardcodeados): el catálogo de planes puede
-- cambiar de un ambiente a otro (altas/bajas de planes), y un IdPlan fijo rompe la
-- carga con un error de FK si ya no corresponde a ese plan. Si algún plan nombrado
-- no existe en este ambiente, cae a "Básico" (siempre presente) para no romper el seed.
DECLARE @idBasico INT, @idEstandar INT, @idPremium INT;
SELECT @idBasico   = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Básico'   AND Estado = 1;
SELECT @idEstandar = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Estándar' AND Estado = 1;
SELECT @idPremium  = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Premium'  AND Estado = 1;
SET @idBasico   = ISNULL(@idBasico, (SELECT MIN(IdPlan) FROM PlanSuscripcion WHERE Estado = 1));
SET @idEstandar = ISNULL(@idEstandar, @idBasico);
SET @idPremium  = ISNULL(@idPremium, @idBasico);

DECLARE @hoy DATE = CAST(GETDATE() AS DATE);
DECLARE @perMes DATE = DATEFROMPARTS(YEAR(@hoy), MONTH(@hoy), 1);
-- (DNI, IdPlan, Estado, OffsetVencDias, ConsumoMes)
DECLARE @subs TABLE (DNI VARCHAR(20), IdPlan INT, Estado INT, OffVenc INT, Consumo INT);
INSERT INTO @subs VALUES
 ('40100001', @idEstandar, 0,  60,  0),   -- Activa con cupo (Estándar, 15/mes)
 ('40100002', @idEstandar, 0,  60, 15),   -- Activa SIN cupo (consumió las 15)
 ('40100003', @idEstandar, 0,   5,  2),   -- Por vencer (5 días)
 ('40100004', @idEstandar, 2, -10,  3),   -- Vencida
 ('40100005', @idEstandar, 1,  60,  1),   -- Suspendida
 ('40100006', @idPremium,  0,  90,  4),   -- Premium activa
 ('40100021', @idBasico,   0,  45,  1),   -- Básico activa
 ('40100022', @idBasico,   0,  45,  0),   -- Básico activa
 ('40100023', @idEstandar, 0,  45,  5);   -- Estándar activa

INSERT INTO Suscripcion (IdCliente, IdPlan, FechaInicio, FechaVencimiento, Estado, ReservasConsumidasMes, PeriodoConsumo)
SELECT c.IdCliente, s.IdPlan, DATEADD(day, -15, @hoy), DATEADD(day, s.OffVenc, @hoy), s.Estado, s.Consumo, @perMes
FROM @subs s
JOIN Cliente c ON c.DNI = s.DNI
WHERE NOT EXISTS (SELECT 1 FROM Suscripcion x WHERE x.IdCliente = c.IdCliente);
GO
PRINT 'Demo situaciones: suscripciones verificadas.';
GO

-- 3) Contrataciones Pendientes de pago (cola de Caja) ----------------------------
-- Mismo criterio que el bloque 2: IdPlan por NOMBRE, no hardcodeado (ver comentario ahí).
DECLARE @idBasico INT, @idEstandar INT, @idPremium INT;
SELECT @idBasico   = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Básico'   AND Estado = 1;
SELECT @idEstandar = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Estándar' AND Estado = 1;
SELECT @idPremium  = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Premium'  AND Estado = 1;
SET @idBasico   = ISNULL(@idBasico, (SELECT MIN(IdPlan) FROM PlanSuscripcion WHERE Estado = 1));
SET @idEstandar = ISNULL(@idEstandar, @idBasico);
SET @idPremium  = ISNULL(@idPremium, @idBasico);

DECLARE @pend TABLE (DNI VARCHAR(20), IdPlan INT, Intentos INT, OffAltaDias INT);
INSERT INTO @pend VALUES
 ('40100012', @idEstandar, 0,  0),   -- recién creada
 ('40100013', @idEstandar, 1, -1),   -- 1 intento fallido
 ('40100014', @idPremium,  2, -4);   -- 2 intentos (al 3º se cancela)

INSERT INTO Contratacion (IdCliente, IdPlan, Importe, Estado, IntentosPago, FechaAlta)
SELECT c.IdCliente, p.IdPlan, p.Precio, 0 /*Pendiente*/, q.Intentos, DATEADD(day, q.OffAltaDias, GETDATE())
FROM @pend q
JOIN Cliente c ON c.DNI = q.DNI
JOIN PlanSuscripcion p ON p.IdPlan = q.IdPlan
-- Si el cliente ya tuvo CUALQUIER contratación (p. ej. la pendiente terminó Cancelada al 3er intento o ya se
-- formalizó), no se siembra otra: así reinstalar sobre una base con uso no duplica la demo.
WHERE NOT EXISTS (SELECT 1 FROM Contratacion x WHERE x.IdCliente = c.IdCliente);
GO

-- 4) Contrataciones PAGADAS sin formalizar (cola "Para formalizar") --------------
--    Bruno Castro: pago único (Efectivo). Daniela Ponce: 3 cuotas con Tarjeta (+10%).
-- Mismo criterio que el bloque 2: IdPlan por NOMBRE, no hardcodeado (ver comentario ahí).
DECLARE @idBasico INT, @idEstandar INT, @idPremium INT;
SELECT @idBasico   = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Básico'   AND Estado = 1;
SELECT @idEstandar = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Estándar' AND Estado = 1;
SELECT @idPremium  = IdPlan FROM PlanSuscripcion WHERE Nombre = N'Premium'  AND Estado = 1;
SET @idBasico   = ISNULL(@idBasico, (SELECT MIN(IdPlan) FROM PlanSuscripcion WHERE Estado = 1));
SET @idEstandar = ISNULL(@idEstandar, @idBasico);
SET @idPremium  = ISNULL(@idPremium, @idBasico);

DECLARE @pag TABLE (DNI VARCHAR(20), IdPlan INT, Medio INT, Cuotas INT, Recargo DECIMAL(9,2), OffPagoDias INT);
INSERT INTO @pag VALUES
 ('40100015', @idEstandar, 0, 1,  0, -2),    -- Efectivo, pago único
 ('40100016', @idPremium,  1, 3, 10, -1);    -- Tarjeta, 3 cuotas, +10%

INSERT INTO Contratacion (IdCliente, IdPlan, Importe, Estado, IntentosPago, FechaAlta,
                          MedioPago, FechaPago, Cuotas, RecargoPorcentaje, ImporteTotal)
SELECT c.IdCliente, p.IdPlan, p.Precio, 1 /*Pagada*/, 0, DATEADD(day, g.OffPagoDias - 1, GETDATE()),
       g.Medio, DATEADD(day, g.OffPagoDias, GETDATE()), g.Cuotas, g.Recargo,
       ROUND(p.Precio * (1 + g.Recargo/100.0), 2)
FROM @pag g
JOIN Cliente c ON c.DNI = g.DNI
JOIN PlanSuscripcion p ON p.IdPlan = g.IdPlan
-- Si el cliente ya tuvo CUALQUIER contratación (p. ej. la pendiente terminó Cancelada al 3er intento o ya se
-- formalizó), no se siembra otra: así reinstalar sobre una base con uso no duplica la demo.
WHERE NOT EXISTS (SELECT 1 FROM Contratacion x WHERE x.IdCliente = c.IdCliente);
GO

-- Número de comprobante para las Pagadas demo que aún no lo tengan (formato de la app).
UPDATE Contratacion
SET NumeroComprobante = 'CMP-' + RIGHT('000000' + CAST(IdContratacion AS VARCHAR(10)), 6) + '-'
                        + FORMAT(ISNULL(FechaPago, GETDATE()), 'yyyyMMddHHmmss'),
    FechaComprobante  = ISNULL(FechaPago, GETDATE())
WHERE Estado = 1 AND NumeroComprobante IS NULL;
GO
PRINT 'Demo situaciones: contrataciones (pendientes y pagadas) verificadas.';
GO

-- 5) Re-sellado de DV de Cliente (se agregaron filas → DVV quedó desactualizado) --
IF NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = '__Reseal:Cliente')
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('__Reseal:Cliente', 1, GETDATE());
GO
PRINT 'Demo situaciones: OK (marcador de re-sellado de Cliente dejado para el arranque).';
GO

-- ===================================================================
-- MODULO: 20_Contratacion_Renovacion.sql
-- ===================================================================
/* ============================================================================
   20 - PN01 : Renovación cobrada (Contratacion.Tipo + IdSuscripcionRenovada)
   ----------------------------------------------------------------------------
   Agrega a [Contratacion] la distinción Alta / Renovación:
     • Tipo                  0 = Alta (default; deja intactas las contrataciones previas),
                             1 = Renovación.
     • IdSuscripcionRenovada FK a Suscripcion: qué suscripción extiende la renovación
                             (NULL en las altas).
   La renovación reutiliza TODO el flujo de PN01 (misma bandeja de Cobros, mismas reglas
   de 3 intentos → Cancelada). Al formalizarla NO se crea una suscripción nueva: se
   extiende la existente un mes (lo resuelve la BLL/DAL).

   Contratacion NO es tabla protegida por dígito verificador, así que agregar columnas
   no requiere recalcular DVH/DVV. Idempotente (COL_LENGTH). En instalación limpia la
   tabla ya nace con estas columnas (07/00); acá el ALTER queda como no-op.
   ============================================================================ */
IF COL_LENGTH('Contratacion','Tipo') IS NULL
    ALTER TABLE Contratacion ADD Tipo INT NOT NULL DEFAULT 0;   -- 0 Alta, 1 Renovacion
GO
IF COL_LENGTH('Contratacion','IdSuscripcionRenovada') IS NULL
    ALTER TABLE Contratacion ADD IdSuscripcionRenovada INT NULL
        REFERENCES Suscripcion(IdSuscripcion);
GO
PRINT 'PN01: Contratacion.Tipo / IdSuscripcionRenovada verificadas (renovación cobrada).';
GO

-- ============================================================================
-- 21 — PN03: Planificacion de la oferta (anexado al instalador consolidado)
-- ============================================================================
/* ==========================================================================
   21 — PN03 : Planificacion de la oferta de experiencias (reporteria + analitica)
   ----------------------------------------------------------------------------
   Todo idempotente. Agrega:
     1) Columnas para cerrar huecos de KPI:
        - Reserva.CancelacionATiempo (BIT NULL) -> entra al DVH (manipularla = corrupcion).
          Backfill de cancelaciones existentes: a tiempo si (inicio - cancelacion) >= 48 h.
          Reseal del DVH/DVV de Reserva con marcador de migracion (lo consume el arranque).
        - ListaEspera.MotivoRetiro (NVARCHAR(20) NULL): Vencida / Rechazada / NoRevalido /
          CierreExperiencia. Existentes quedan NULL; BLL.ListaEspera lo completa en cada retiro.
        - Organizador.Estado (BIT NOT NULL DEFAULT 1): habilita suspender un organizador.
     2) Tablas del plan de accion: PlanAccion, RecomendacionPlan, KpiSnapshot.
     3) Umbrales configurables del motor de recomendaciones en [Parametro].
   NOTA: el rol Gerente de Operaciones y sus patentes se agregan en el paso de GUI/permisos.
   ============================================================================ */

-- 1) Reserva.CancelacionATiempo -------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME='Reserva' AND COLUMN_NAME='CancelacionATiempo')
BEGIN
    ALTER TABLE Reserva ADD CancelacionATiempo BIT NULL;
    PRINT 'PN03: Reserva.CancelacionATiempo agregada.';
END
GO
-- Backfill: cancelada (Estado=2) con fechas conocidas -> a tiempo si faltaban >= 48 h al inicio.
UPDATE r SET CancelacionATiempo =
    CASE WHEN DATEDIFF(HOUR, r.FechaCancelacion,
                       (CAST(e.Fecha AS DATETIME) + CAST(e.HoraInicio AS DATETIME))) >= 48
         THEN 1 ELSE 0 END
FROM Reserva r
JOIN Experiencia e ON e.IdExperiencia = r.IdExperiencia
WHERE r.Estado = 2 AND r.FechaCancelacion IS NOT NULL AND r.CancelacionATiempo IS NULL;
GO
-- CancelacionATiempo entra al DVH de Reserva: resetear DVH/DVV y dejar marcador de re-sellado
-- (el arranque lo consume recalculando una sola vez; sin pasos manuales).
UPDATE Reserva SET DVH = NULL;
DELETE FROM DVVertical WHERE NombreTabla = 'Reserva';
IF NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = '__Reseal:Reserva')
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo) VALUES ('__Reseal:Reserva', 1, GETDATE());
PRINT 'PN03: DVH/DVV de Reserva reseteado + marcador de re-sellado (CancelacionATiempo en el DVH).';
GO

-- 2) ListaEspera.MotivoRetiro ---------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME='ListaEspera' AND COLUMN_NAME='MotivoRetiro')
BEGIN
    ALTER TABLE ListaEspera ADD MotivoRetiro NVARCHAR(20) NULL;  -- Vencida/Rechazada/NoRevalido/CierreExperiencia
    PRINT 'PN03: ListaEspera.MotivoRetiro agregada.';
END
GO

-- 3) Organizador.Estado (baja logica / suspension) ------------------------------
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.COLUMNS
               WHERE TABLE_NAME='Organizador' AND COLUMN_NAME='Estado')
BEGIN
    ALTER TABLE Organizador ADD Estado BIT NOT NULL DEFAULT 1;
    PRINT 'PN03: Organizador.Estado agregada.';
END
GO

-- 4) PlanAccion -----------------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME='PlanAccion')
BEGIN
    CREATE TABLE PlanAccion (
        IdPlanAccion   INT           IDENTITY(1,1) PRIMARY KEY,
        Titulo         NVARCHAR(200) NOT NULL,
        PeriodoDesde   DATE          NOT NULL,
        PeriodoHasta   DATE          NOT NULL,
        FiltroCiudad       INT       NULL,
        FiltroCategoria    INT       NULL,
        FiltroOrganizador  INT       NULL,
        Estado         INT           NOT NULL DEFAULT 0,   -- 0 Borrador, 1 Aprobado, 2 EnEjecucion, 3 Cerrado
        IdGerente      INT           NULL REFERENCES Usuario(IdUsuario),
        FechaCreacion  DATETIME      NOT NULL DEFAULT GETDATE(),
        FechaCierre    DATETIME      NULL
    );
    PRINT 'PN03: tabla PlanAccion creada.';
END
GO

-- 5) RecomendacionPlan ----------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME='RecomendacionPlan')
BEGIN
    CREATE TABLE RecomendacionPlan (
        IdRecomendacion INT           IDENTITY(1,1) PRIMARY KEY,
        IdPlanAccion    INT           NOT NULL REFERENCES PlanAccion(IdPlanAccion),
        Tipo            INT           NOT NULL,   -- 0 ListaEsperaAlta,1 OcupacionBaja,2 OrganizadorRevisar,3 PlanSubutilizado
        IdEntidad       INT           NULL,       -- id de experiencia/organizador/plan segun Tipo
        NombreEntidad   NVARCHAR(200) NULL,
        Evidencia       NVARCHAR(1000) NOT NULL,  -- datos que justifican la recomendacion (texto legible)
        AccionSugerida  INT           NOT NULL,   -- 0 ProgramarEdicion,1 AmpliarCupo,2 CancelarExperiencia,3 NoReprogramar,4 SuspenderOrganizador,5 RevisarPlan
        Decision        INT           NOT NULL DEFAULT 0,  -- 0 Pendiente, 1 Aprobada, 2 Descartada
        MotivoDecision  NVARCHAR(400) NULL,
        Ejecutada       BIT           NOT NULL DEFAULT 0,
        FechaEjecucion  DATETIME      NULL
    );
    PRINT 'PN03: tabla RecomendacionPlan creada.';
END
GO

-- 6) KpiSnapshot (comparativo antes/despues al cerrar el plan) -------------------
IF NOT EXISTS (SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME='KpiSnapshot')
BEGIN
    CREATE TABLE KpiSnapshot (
        IdSnapshot    INT           IDENTITY(1,1) PRIMARY KEY,
        IdPlanAccion  INT           NOT NULL REFERENCES PlanAccion(IdPlanAccion),
        Momento       INT           NOT NULL,   -- 0 Antes, 1 Despues
        Clave         NVARCHAR(100) NOT NULL,
        Valor         DECIMAL(18,4) NOT NULL,
        Fecha         DATETIME      NOT NULL DEFAULT GETDATE()
    );
    PRINT 'PN03: tabla KpiSnapshot creada.';
END
GO

-- 7) Umbrales configurables del motor de recomendaciones ------------------------
IF OBJECT_ID('Parametro','U') IS NOT NULL
BEGIN
    MERGE Parametro AS t
    USING (VALUES
        ('PN03.UmbralListaEsperaAlta', '5',   'Inscripciones en espera a partir de las cuales se recomienda abrir edicion/ampliar cupo.'),
        ('PN03.UmbralOcupacionBaja',   '40',  'Ocupacion (%) por debajo de la cual se recomienda revisar/cancelar la experiencia.'),
        ('PN03.UmbralCalifBaja',       '3.0', 'Calificacion promedio por debajo de la cual se recomienda revisar al organizador.'),
        ('PN03.UmbralInasistencia',    '30',  'Inasistencia (%) por encima de la cual se recomienda revisar al organizador.'),
        ('PN03.UmbralPlanSubutil',     '25',  'Uso del plan (%) por debajo del cual se recomienda revisar beneficios.')
    ) AS s(Clave, Valor, Descripcion)
    ON t.Clave = s.Clave
    WHEN NOT MATCHED THEN
        INSERT (Clave, Valor, Descripcion) VALUES (s.Clave, s.Valor, s.Descripcion);
    PRINT 'PN03: umbrales del motor de recomendaciones verificados en Parametro.';
END
GO


-- ===================================================================
-- MODULO: 22_Rol_Gerente_Planificacion.sql (anexado al instalador consolidado)
-- ===================================================================
/* ============================================================================
   22 - PN03: rol Gerente de Operaciones + patentes de Planificacion (T04 Composite)
   ----------------------------------------------------------------------------
   El paso 21 (21_PN03_Planificacion.sql) dejo el esquema y los datos del plan de
   accion, pero anoto: "el rol Gerente de Operaciones y sus patentes se agregan en
   el paso de GUI/permisos". Este script cierra ese hueco:

     1) Crea las 4 patentes hoja de PN03 (EsFamilia=0, EsRol=0):
          mnuPlanificacion       -> ver tablero + generar recomendaciones
          mnuPlanAccion          -> ver / crear plan de accion
          mnuPlanAccionAprobar   -> aprobar / descartar recomendaciones y cerrar plan
          mnuPlanAccionEjecutar  -> ejecutar las tareas aprobadas del plan
     2) Crea el rol "Gerente de Operaciones" (EsFamilia=1, EsRol=1) y le asigna
        Planificacion + PlanAccion + PlanAccionAprobar (analiza y decide).
     3) Asigna PlanAccionEjecutar + PlanAccion al "Coordinador de Experiencias"
        (ejecuta las tareas y ve el plan).
     El Administrador conserva acceso total por bypass de perfil (no necesita asignacion).

   Para demostrar el circuito con un login propio de Gerente: desde Administrar ->
   Cuentas de Usuario crear un usuario y, en Perfiles y Permisos, asignarle el rol
   "Gerente de Operaciones" (la clave se hashea desde la app; por eso no se siembra
   aqui por SQL, que no puede generar el PBKDF2).

   IDEMPOTENTE: se puede correr varias veces sin duplicar filas. Reiniciar la app
   despues (el catalogo de patentes se cachea al inicio - BLL.PermisosAccion).
   Ejecutar DESPUES de 06_Alinear_Roles_ExperienceHub.sql y 21_PN03_Planificacion.sql.
   ============================================================================ */
SET NOCOUNT ON;
GO

-- 1) Patentes hoja de PN03 ------------------------------------------------------
IF NOT EXISTS (SELECT 1 FROM Permiso WHERE NombreMenu = 'mnuPlanificacion')
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Planificación - Tablero y recomendaciones', 'mnuPlanificacion', NULL, 1, 0, 0);

IF NOT EXISTS (SELECT 1 FROM Permiso WHERE NombreMenu = 'mnuPlanAccion')
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Planificación - Plan de acción (ver/crear)', 'mnuPlanAccion', NULL, 1, 0, 0);

IF NOT EXISTS (SELECT 1 FROM Permiso WHERE NombreMenu = 'mnuPlanAccionAprobar')
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Planificación - Aprobar / cerrar plan', 'mnuPlanAccionAprobar', NULL, 1, 0, 0);

IF NOT EXISTS (SELECT 1 FROM Permiso WHERE NombreMenu = 'mnuPlanAccionEjecutar')
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Planificación - Ejecutar tareas del plan', 'mnuPlanAccionEjecutar', NULL, 1, 0, 0);

-- 2) Rol "Gerente de Operaciones" (nodo-rol del Composite) ----------------------
IF NOT EXISTS (SELECT 1 FROM Permiso WHERE Nombre = N'Gerente de Operaciones' AND EsRol = 1)
    INSERT INTO Permiso (Nombre, NombreMenu, TipoComponente, Estado, EsFamilia, EsRol)
    VALUES (N'Gerente de Operaciones', NULL, N'Rol', 1, 1, 1);
GO

DECLARE @planif    INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE NombreMenu = 'mnuPlanificacion'      ORDER BY IdPermiso);
DECLARE @plan      INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE NombreMenu = 'mnuPlanAccion'         ORDER BY IdPermiso);
DECLARE @aprobar   INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE NombreMenu = 'mnuPlanAccionAprobar'  ORDER BY IdPermiso);
DECLARE @ejecutar  INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE NombreMenu = 'mnuPlanAccionEjecutar' ORDER BY IdPermiso);
DECLARE @rolGer    INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Gerente de Operaciones'      AND EsRol = 1 ORDER BY IdPermiso);
DECLARE @rolCoord  INT = (SELECT TOP 1 IdPermiso FROM Permiso WHERE Nombre = N'Coordinador de Experiencias' AND EsRol = 1 ORDER BY IdPermiso);

-- Helper inline: asignar hijo a padre si no existe aun.
-- Gerente de Operaciones -> ver tablero + plan + aprobar/cerrar.
IF @rolGer IS NOT NULL
BEGIN
    IF @planif  IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre=@rolGer AND IdHijo=@planif)
        INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@rolGer, @planif);
    IF @plan    IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre=@rolGer AND IdHijo=@plan)
        INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@rolGer, @plan);
    IF @aprobar IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre=@rolGer AND IdHijo=@aprobar)
        INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@rolGer, @aprobar);
END

-- Coordinador de Experiencias -> ver plan + ejecutar las tareas aprobadas.
IF @rolCoord IS NOT NULL
BEGIN
    IF @plan     IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre=@rolCoord AND IdHijo=@plan)
        INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@rolCoord, @plan);
    IF @ejecutar IS NOT NULL AND NOT EXISTS (SELECT 1 FROM PermisoRelacion WHERE IdPadre=@rolCoord AND IdHijo=@ejecutar)
        INSERT INTO PermisoRelacion (IdPadre, IdHijo) VALUES (@rolCoord, @ejecutar);
END

PRINT 'PN03: patentes de planificacion + rol Gerente de Operaciones configurados.';
GO


-- ===================================================================
-- MODULO: 23_Datos_Historia_PN03.sql (anexado al instalador consolidado)
-- ===================================================================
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

-- ============================================================================
-- MODULO: 26_Mas_Planes_Demo_PN03.sql (anexado al instalador consolidado)
-- ============================================================================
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

-- ============================================================================
-- MODULO: 27_Rediseno_Textos_y_Traducciones.sql (variante instalador: sin tablas de usuarios + re-sellado) (anexado al instalador consolidado)
-- ============================================================================
/* =====================================================================================
   27_Rediseno_Textos_y_Traducciones.sql  —  ExperienceHub (rediseño 12/2026)

   Hace tres cosas, dentro de una transacción:

   1) Carga las traducciones (ES / EN / PT / RU) de los textos nuevos del rediseño:
      menú lateral, Inicio, barra superior y algunas pantallas. Solo AGREGA lo que falta:
      si una clave ya tiene texto en un idioma, no lo pisa.

   (1b) Completa textos de varias líneas que la base tenía cortados en la primera línea.

   2) Arregla los textos con caracteres rotos ("RÃ­os", "PlanificaciÃ³n", "Â¿", "â€”"…).
      Pasan cuando un script con tildes se ejecuta leyendo el archivo con la codificación
      equivocada. Recorre TODAS las columnas de texto de las tablas y reemplaza solo esas
      secuencias rotas por la letra correcta. Las comparaciones son binarias, así que no
      toca palabras bien escritas (por ejemplo "não" en portugués).

   Cómo usarlo:
     - Abrilo en SSMS conectado a ExperienceHubDB y ejecutalo (F5).
     - IMPORTANTE: corregir textos cambia los dígitos verificadores. Al terminar, entrá a
       Administración > Diagnóstico de Integridad y tocá «Recalcular todo».
     - Reiniciá la aplicación para que cargue las traducciones nuevas.
   ===================================================================================== */

USE ExperienceHubDB;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    /* ---------------------------------------------------------------------------------
       1) TRADUCCIONES DE LOS TEXTOS NUEVOS
       --------------------------------------------------------------------------------- */
    DECLARE @t TABLE (Clave VARCHAR(100), Formulario VARCHAR(50), Codigo VARCHAR(5), Texto NVARCHAR(1000));

    INSERT INTO @t (Clave, Formulario, Codigo, Texto) VALUES
    -- Menú lateral / barra superior
    ('mnu.inicio',          'Menu',   'ES', N'Inicio'),
    ('mnu.inicio',          'Menu',   'EN', N'Home'),
    ('mnu.inicio',          'Menu',   'PT', N'Início'),
    ('mnu.inicio',          'Menu',   'RU', N'Главная'),
    ('lat.miperfil',        'Menu',   'ES', N'Mi perfil'),
    ('lat.miperfil',        'Menu',   'EN', N'My profile'),
    ('lat.miperfil',        'Menu',   'PT', N'Meu perfil'),
    ('lat.miperfil',        'Menu',   'RU', N'Мой профиль'),
    ('lat.cerrarsesion',    'Menu',   'ES', N'Cerrar sesión'),
    ('lat.cerrarsesion',    'Menu',   'EN', N'Sign out'),
    ('lat.cerrarsesion',    'Menu',   'PT', N'Sair'),
    ('lat.cerrarsesion',    'Menu',   'RU', N'Выйти'),
    ('lat.cerrarpantalla',  'Menu',   'ES', N'Cerrar pantalla'),
    ('lat.cerrarpantalla',  'Menu',   'EN', N'Close screen'),
    ('lat.cerrarpantalla',  'Menu',   'PT', N'Fechar tela'),
    ('lat.cerrarpantalla',  'Menu',   'RU', N'Закрыть экран'),
    -- Inicio
    ('inicio.titulo',       'Inicio', 'ES', N'Inicio'),
    ('inicio.titulo',       'Inicio', 'EN', N'Home'),
    ('inicio.titulo',       'Inicio', 'PT', N'Início'),
    ('inicio.titulo',       'Inicio', 'RU', N'Главная'),
    ('inicio.hola',         'Inicio', 'ES', N'¡Hola, {0}!'),
    ('inicio.hola',         'Inicio', 'EN', N'Hi, {0}!'),
    ('inicio.hola',         'Inicio', 'PT', N'Olá, {0}!'),
    ('inicio.hola',         'Inicio', 'RU', N'Здравствуйте, {0}!'),
    ('inicio.sub',          'Inicio', 'ES', N'¿Por dónde empezamos? Ves solo las pantallas que tu rol tiene habilitadas.'),
    ('inicio.sub',          'Inicio', 'EN', N'Where do we start? You only see the screens your role allows.'),
    ('inicio.sub',          'Inicio', 'PT', N'Por onde começamos? Você só vê as telas liberadas para o seu perfil.'),
    ('inicio.sub',          'Inicio', 'RU', N'С чего начнём? Вы видите только экраны, доступные вашей роли.'),
    ('inicio.otros',        'Inicio', 'ES', N'Más'),
    ('inicio.otros',        'Inicio', 'EN', N'More'),
    ('inicio.otros',        'Inicio', 'PT', N'Mais'),
    ('inicio.otros',        'Inicio', 'RU', N'Ещё'),
    ('inicio.sinaccesos',   'Inicio', 'ES', N'No tenés pantallas habilitadas. Consultá con un Administrador.'),
    ('inicio.sinaccesos',   'Inicio', 'EN', N'You don''t have any screens enabled. Please contact an Administrator.'),
    ('inicio.sinaccesos',   'Inicio', 'PT', N'Você não tem telas liberadas. Fale com um Administrador.'),
    ('inicio.sinaccesos',   'Inicio', 'RU', N'У вас нет доступных экранов. Обратитесь к администратору.'),
    -- Estados en grillas
    ('eh.estado.activo',    'General', 'ES', N'Activo'),
    ('eh.estado.activo',    'General', 'EN', N'Active'),
    ('eh.estado.activo',    'General', 'PT', N'Ativo'),
    ('eh.estado.activo',    'General', 'RU', N'Активен'),
    ('eh.estado.inactivo',  'General', 'ES', N'Inactivo'),
    ('eh.estado.inactivo',  'General', 'EN', N'Inactive'),
    ('eh.estado.inactivo',  'General', 'PT', N'Inativo'),
    ('eh.estado.inactivo',  'General', 'RU', N'Неактивен'),
    -- Pantallas rediseñadas
    ('eh.adminusr.desc',    'AdministracionUsuarios', 'ES', N'Datos personales y rol de cada usuario. La contraseña nunca se edita desde acá.'),
    ('eh.adminusr.desc',    'AdministracionUsuarios', 'EN', N'Personal data and role of each user. Passwords are never edited here.'),
    ('eh.adminusr.desc',    'AdministracionUsuarios', 'PT', N'Dados pessoais e perfil de cada usuário. A senha nunca é editada aqui.'),
    ('eh.adminusr.desc',    'AdministracionUsuarios', 'RU', N'Личные данные и роль каждого пользователя. Пароль здесь не редактируется.'),
    ('eh.ver.desc',         'VersionHistorial', 'ES', N'Qué cambió en cada usuario, quién lo cambió y cuándo. Podés restaurar una versión anterior.'),
    ('eh.ver.desc',         'VersionHistorial', 'EN', N'What changed for each user, who changed it and when. You can restore a previous version.'),
    ('eh.ver.desc',         'VersionHistorial', 'PT', N'O que mudou em cada usuário, quem mudou e quando. Você pode restaurar uma versão anterior.'),
    ('eh.ver.desc',         'VersionHistorial', 'RU', N'Что изменилось у каждого пользователя, кто и когда это изменил. Можно восстановить предыдущую версию.'),
    ('eh.bak.acciones',     'Backup', 'ES', N'Acciones'),
    ('eh.bak.acciones',     'Backup', 'EN', N'Actions'),
    ('eh.bak.acciones',     'Backup', 'PT', N'Ações'),
    ('eh.bak.acciones',     'Backup', 'RU', N'Действия'),
    ('eh.idi.tab.idiomas',  'Idiomas', 'ES', N'Idiomas del sistema'),
    ('eh.idi.tab.idiomas',  'Idiomas', 'EN', N'System languages'),
    ('eh.idi.tab.idiomas',  'Idiomas', 'PT', N'Idiomas do sistema'),
    ('eh.idi.tab.idiomas',  'Idiomas', 'RU', N'Языки системы'),
    ('eh.idi.tab.trad',     'Idiomas', 'ES', N'Traducciones'),
    ('eh.idi.tab.trad',     'Idiomas', 'EN', N'Translations'),
    ('eh.idi.tab.trad',     'Idiomas', 'PT', N'Traduções'),
    ('eh.idi.tab.trad',     'Idiomas', 'RU', N'Переводы'),
    -- Resumen ejecutivo: estados de reserva que no tenían texto
    ('eh.pln.estado.0',     'Planificacion', 'ES', N'Pendiente'),
    ('eh.pln.estado.0',     'Planificacion', 'EN', N'Pending'),
    ('eh.pln.estado.0',     'Planificacion', 'PT', N'Pendente'),
    ('eh.pln.estado.0',     'Planificacion', 'RU', N'В ожидании'),
    ('eh.pln.estado.otro',  'Planificacion', 'ES', N'Otro'),
    ('eh.pln.estado.otro',  'Planificacion', 'EN', N'Other'),
    ('eh.pln.estado.otro',  'Planificacion', 'PT', N'Outro'),
    ('eh.pln.estado.otro',  'Planificacion', 'RU', N'Другое');

    -- Claves nuevas en Control
    INSERT INTO Control (Clave, Formulario)
    SELECT DISTINCT t.Clave, t.Formulario
    FROM @t t
    WHERE NOT EXISTS (SELECT 1 FROM Control c WHERE c.Clave = t.Clave);
    PRINT CONCAT('Claves nuevas: ', @@ROWCOUNT);

    -- Traducciones que faltan (solo para idiomas que existen en la tabla Idioma)
    INSERT INTO Traduccion (IdControl, IdIdioma, Texto)
    SELECT c.IdControl, i.IdIdioma, t.Texto
    FROM @t t
    JOIN Control c ON c.Clave = t.Clave
    JOIN Idioma  i ON i.Codigo = t.Codigo
    WHERE NOT EXISTS (SELECT 1 FROM Traduccion x WHERE x.IdControl = c.IdControl AND x.IdIdioma = i.IdIdioma);
    PRINT CONCAT('Traducciones agregadas: ', @@ROWCOUNT);

    -- Traducciones existentes pero vacías: se completan
    UPDATE x SET x.Texto = t.Texto
    FROM Traduccion x
    JOIN Control c ON c.IdControl = x.IdControl
    JOIN Idioma  i ON i.IdIdioma  = x.IdIdioma
    JOIN @t t      ON t.Clave = c.Clave AND t.Codigo = i.Codigo
    WHERE LTRIM(RTRIM(x.Texto)) = N'';
    PRINT CONCAT('Traducciones vacías completadas: ', @@ROWCOUNT);

    /* ---------------------------------------------------------------------------------
       1b) TEXTOS DE VARIAS LÍNEAS QUE QUEDARON CORTADOS
           El archivo de traducciones tenía estos textos partidos en varias líneas y la base se
           cargó solo con la primera. Se completan únicamente si siguen con el texto cortado
           (si alguien los editó a mano desde Gestión de Idiomas, no se tocan).
       --------------------------------------------------------------------------------- */
    DECLARE @cortados TABLE (Clave VARCHAR(100), Codigo VARCHAR(5), Cortado NVARCHAR(1000), Completo NVARCHAR(1000));
    INSERT INTO @cortados (Clave, Codigo, Cortado, Completo) VALUES
    ('eh.res.reservar.cuerpo', 'ES', N'Cliente: {0}', N'Cliente: {0}' + NCHAR(10) + N'Experiencia: {1}' + NCHAR(10) + N'Fecha y horario: {2}' + NCHAR(10) + N'Lugares: {3}' + NCHAR(10) + N'' + NCHAR(10) + N'Se creará y confirmará la reserva.' + NCHAR(10) + N'' + NCHAR(10) + N'¿Confirmás la operación?'),
    ('eh.res.reservar.cuerpo', 'EN', N'Customer: {0}', N'Customer: {0}' + NCHAR(10) + N'Experience: {1}' + NCHAR(10) + N'Date and time: {2}' + NCHAR(10) + N'Spots: {3}' + NCHAR(10) + N'' + NCHAR(10) + N'The reservation will be created and confirmed.' + NCHAR(10) + N'' + NCHAR(10) + N'Confirm the operation?'),
    ('eh.res.reservar.cuerpo', 'RU', N'Клиент: {0}', N'Клиент: {0}' + NCHAR(10) + N'Впечатление: {1}' + NCHAR(10) + N'Дата и время: {2}' + NCHAR(10) + N'Места: {3}' + NCHAR(10) + N'' + NCHAR(10) + N'Бронь будет создана и подтверждена.' + NCHAR(10) + N'' + NCHAR(10) + N'Подтвердить операцию?'),
    ('eh.res.reservar.cuerpo', 'PT', N'Cliente: {0}', N'Cliente: {0}' + NCHAR(10) + N'Experiência: {1}' + NCHAR(10) + N'Data e horário: {2}' + NCHAR(10) + N'Lugares: {3}' + NCHAR(10) + N'' + NCHAR(10) + N'A reserva será criada e confirmada.' + NCHAR(10) + N'' + NCHAR(10) + N'Confirma a operação?'),
    ('eh.le.empty.sincola', 'ES', N'No hay nadie en lista de espera para esta experiencia.', N'No hay nadie en lista de espera para esta experiencia.' + NCHAR(10) + N'La fila se forma cuando la experiencia está completa.'),
    ('eh.le.empty.sincola', 'EN', N'No one is on the waiting list for this experience.', N'No one is on the waiting list for this experience.' + NCHAR(10) + N'The queue forms when the experience is full.'),
    ('eh.le.empty.sincola', 'RU', N'Для этого впечатления нет никого в листе ожидания.', N'Для этого впечатления нет никого в листе ожидания.' + NCHAR(10) + N'Очередь образуется, когда впечатление заполнено.'),
    ('eh.le.empty.sincola', 'PT', N'Não há ninguém na lista de espera desta experiência.', N'Não há ninguém na lista de espera desta experiência.' + NCHAR(10) + N'A fila se forma quando a experiência está lotada.'),
    ('eh.le.confirmar.cuerpo', 'ES', N'¿Confirmar la oferta de «{0}» para {1}?', N'¿Confirmar la oferta de «{0}» para {1}?' + NCHAR(10) + N'' + NCHAR(10) + N'Se creará la reserva (quedará Pendiente de confirmación).'),
    ('eh.le.confirmar.cuerpo', 'EN', N'Confirm the offer of «{0}» for {1}?', N'Confirm the offer of «{0}» for {1}?' + NCHAR(10) + N'' + NCHAR(10) + N'The reservation will be created (it will remain Pending confirmation).'),
    ('eh.le.confirmar.cuerpo', 'RU', N'Подтвердить предложение «{0}» для {1}?', N'Подтвердить предложение «{0}» для {1}?' + NCHAR(10) + N'' + NCHAR(10) + N'Будет создана бронь (останется ожидающей подтверждения).'),
    ('eh.le.confirmar.cuerpo', 'PT', N'Confirmar a oferta de «{0}» para {1}?', N'Confirmar a oferta de «{0}» para {1}?' + NCHAR(10) + N'' + NCHAR(10) + N'A reserva será criada (ficará Pendente de confirmação).'),
    ('eh.le.rechazar.cuerpo', 'ES', N'¿Rechazar la oferta de {0}?', N'¿Rechazar la oferta de {0}?' + NCHAR(10) + N'' + NCHAR(10) + N'El cupo se ofrecerá al siguiente de la fila (si hay).'),
    ('eh.le.rechazar.cuerpo', 'EN', N'Reject the offer for {0}?', N'Reject the offer for {0}?' + NCHAR(10) + N'' + NCHAR(10) + N'The spot will be offered to the next in line (if any).'),
    ('eh.le.rechazar.cuerpo', 'RU', N'Отклонить предложение для {0}?', N'Отклонить предложение для {0}?' + NCHAR(10) + N'' + NCHAR(10) + N'Место будет предложено следующему в очереди (если есть).'),
    ('eh.le.rechazar.cuerpo', 'PT', N'Recusar a oferta de {0}?', N'Recusar a oferta de {0}?' + NCHAR(10) + N'' + NCHAR(10) + N'A vaga será oferecida ao próximo da fila (se houver).'),
    ('eh.le.empty.sinactividad', 'ES', N'No hay actividad en lista de espera.', N'No hay actividad en lista de espera.' + NCHAR(10) + N'Elegí una experiencia para consultarla.'),
    ('eh.le.empty.sinactividad', 'EN', N'No waiting-list activity.', N'No waiting-list activity.' + NCHAR(10) + N'Choose an experience to review it.'),
    ('eh.le.empty.sinactividad', 'RU', N'Нет активности в листе ожидания.', N'Нет активности в листе ожидания.' + NCHAR(10) + N'Выберите впечатление для просмотра.'),
    ('eh.le.empty.sinactividad', 'PT', N'Não há atividade na lista de espera.', N'Não há atividade na lista de espera.' + NCHAR(10) + N'Escolha uma experiência para consultá-la.'),
    ('eh.pdf.abrir', 'ES', N'PDF generado en:', N'PDF generado en:' + NCHAR(10) + N'{0}' + NCHAR(10) + N'' + NCHAR(10) + N'¿Abrirlo ahora?'),
    ('eh.pdf.abrir', 'EN', N'PDF generated at:', N'PDF generated at:' + NCHAR(10) + N'{0}' + NCHAR(10) + N'' + NCHAR(10) + N'Open it now?'),
    ('eh.pdf.abrir', 'PT', N'PDF gerado em:', N'PDF gerado em:' + NCHAR(10) + N'{0}' + NCHAR(10) + N'' + NCHAR(10) + N'Abrir agora?'),
    ('eh.pdf.abrir', 'RU', N'PDF создан:', N'PDF создан:' + NCHAR(10) + N'{0}' + NCHAR(10) + N'' + NCHAR(10) + N'Открыть сейчас?'),
    ('eh.pdf.err.escritura', 'ES', N'No se pudo escribir el PDF (¿está abierto en otro programa o sin permisos?).', N'No se pudo escribir el PDF (¿está abierto en otro programa o sin permisos?).' + NCHAR(10) + N'{0}'),
    ('eh.pdf.err.escritura', 'EN', N'Could not write the PDF (is it open elsewhere or lacking permissions?).', N'Could not write the PDF (is it open elsewhere or lacking permissions?).' + NCHAR(10) + N'{0}'),
    ('eh.pdf.err.escritura', 'PT', N'Não foi possível gravar o PDF (está aberto em outro programa ou sem permissões?).', N'Não foi possível gravar o PDF (está aberto em outro programa ou sem permissões?).' + NCHAR(10) + N'{0}'),
    ('eh.pdf.err.escritura', 'RU', N'Не удалось записать PDF (открыт в другой программе или нет прав?).', N'Не удалось записать PDF (открыт в другой программе или нет прав?).' + NCHAR(10) + N'{0}'),
    ('eh.pdf.err.permiso', 'ES', N'Sin permisos para escribir en esa ubicación.', N'Sin permisos para escribir en esa ubicación.' + NCHAR(10) + N'{0}'),
    ('eh.pdf.err.permiso', 'EN', N'No permission to write in that location.', N'No permission to write in that location.' + NCHAR(10) + N'{0}'),
    ('eh.pdf.err.permiso', 'PT', N'Sem permissão para gravar nesse local.', N'Sem permissão para gravar nesse local.' + NCHAR(10) + N'{0}'),
    ('eh.pdf.err.permiso', 'RU', N'Нет прав на запись в это расположение.', N'Нет прав на запись в это расположение.' + NCHAR(10) + N'{0}');

    UPDATE x SET x.Texto = k.Completo
    FROM Traduccion x
    JOIN Control c ON c.IdControl = x.IdControl
    JOIN Idioma  i ON i.IdIdioma  = x.IdIdioma
    JOIN @cortados k ON k.Clave = c.Clave AND k.Codigo = i.Codigo
    WHERE x.Texto = k.Cortado;
    PRINT CONCAT('Textos de varias líneas completados: ', @@ROWCOUNT);

    /* ---------------------------------------------------------------------------------
       2) TEXTOS CON CARACTERES ROTOS
          Cada fila: secuencia rota → carácter correcto, escritas con NCHAR(código) para
          que el script no dependa de la codificación con la que se abra este archivo.
          Primero las secuencias de 3 caracteres (â€…) y después las de 2 (Ã…, Â…).
       --------------------------------------------------------------------------------- */
    DECLARE @map TABLE (Orden INT IDENTITY(1,1), Malo NVARCHAR(200), Bueno NVARCHAR(50));
    INSERT INTO @map (Malo, Bueno) VALUES
    ('NCHAR(226)+NCHAR(8364)+NCHAR(8221)', 'NCHAR(8212)'),   -- —  (raya)
    ('NCHAR(226)+NCHAR(8364)+NCHAR(8220)', 'NCHAR(8211)'),   -- –  (guion medio)
    ('NCHAR(226)+NCHAR(8364)+NCHAR(8482)', 'NCHAR(8217)'),   -- ’
    ('NCHAR(226)+NCHAR(8364)+NCHAR(339)',  'NCHAR(8220)'),   -- “
    ('NCHAR(226)+NCHAR(8364)+NCHAR(157)',  'NCHAR(8221)'),   -- ”
    ('NCHAR(226)+NCHAR(8364)+NCHAR(166)',  'NCHAR(8230)'),   -- …
    ('NCHAR(226)+NCHAR(8364)+NCHAR(162)',  'NCHAR(8226)'),   -- •
    ('NCHAR(195)+NCHAR(161)',  'NCHAR(225)'),   -- á
    ('NCHAR(195)+NCHAR(169)',  'NCHAR(233)'),   -- é
    ('NCHAR(195)+NCHAR(173)',  'NCHAR(237)'),   -- í
    ('NCHAR(195)+NCHAR(179)',  'NCHAR(243)'),   -- ó
    ('NCHAR(195)+NCHAR(186)',  'NCHAR(250)'),   -- ú
    ('NCHAR(195)+NCHAR(177)',  'NCHAR(241)'),   -- ñ
    ('NCHAR(195)+NCHAR(188)',  'NCHAR(252)'),   -- ü
    ('NCHAR(195)+NCHAR(167)',  'NCHAR(231)'),   -- ç
    ('NCHAR(195)+NCHAR(163)',  'NCHAR(227)'),   -- ã
    ('NCHAR(195)+NCHAR(181)',  'NCHAR(245)'),   -- õ
    ('NCHAR(195)+NCHAR(162)',  'NCHAR(226)'),   -- â
    ('NCHAR(195)+NCHAR(170)',  'NCHAR(234)'),   -- ê
    ('NCHAR(195)+NCHAR(180)',  'NCHAR(244)'),   -- ô
    ('NCHAR(195)+NCHAR(160)',  'NCHAR(224)'),   -- à
    ('NCHAR(195)+NCHAR(129)',  'NCHAR(193)'),   -- Á
    ('NCHAR(195)+NCHAR(8240)', 'NCHAR(201)'),   -- É
    ('NCHAR(195)+NCHAR(141)',  'NCHAR(205)'),   -- Í
    ('NCHAR(195)+NCHAR(8220)', 'NCHAR(211)'),   -- Ó
    ('NCHAR(195)+NCHAR(353)',  'NCHAR(218)'),   -- Ú
    ('NCHAR(195)+NCHAR(8216)', 'NCHAR(209)'),   -- Ñ
    ('NCHAR(195)+NCHAR(339)',  'NCHAR(220)'),   -- Ü
    ('NCHAR(195)+NCHAR(8225)', 'NCHAR(199)'),   -- Ç
    ('NCHAR(194)+NCHAR(191)',  'NCHAR(191)'),   -- ¿
    ('NCHAR(194)+NCHAR(161)',  'NCHAR(161)'),   -- ¡
    ('NCHAR(194)+NCHAR(186)',  'NCHAR(186)'),   -- º
    ('NCHAR(194)+NCHAR(170)',  'NCHAR(170)'),   -- ª
    ('NCHAR(194)+NCHAR(176)',  'NCHAR(176)'),   -- °
    ('NCHAR(194)+NCHAR(183)',  'NCHAR(183)'),   -- ·
    ('NCHAR(194)+NCHAR(160)',  'NCHAR(160)');   -- espacio duro

    -- Expresión REPLACE anidada (comparación binaria: no confunde "ã" con "Ã").
    DECLARE @expr NVARCHAR(MAX) = N'CAST({col} AS NVARCHAR(MAX)) COLLATE Latin1_General_BIN2';
    DECLARE @i INT = 1, @max INT = (SELECT MAX(Orden) FROM @map), @malo NVARCHAR(200), @bueno NVARCHAR(50);
    WHILE @i <= @max
    BEGIN
        SELECT @malo = Malo, @bueno = Bueno FROM @map WHERE Orden = @i;
        SET @expr = N'REPLACE(' + @expr + N', ' + @malo + N', ' + @bueno + N')';
        SET @i += 1;
    END

    DECLARE @filtro NVARCHAR(MAX) =
        N'(CAST({col} AS NVARCHAR(MAX)) COLLATE Latin1_General_BIN2 LIKE N''%'' + NCHAR(195) + N''%'''
      + N' OR CAST({col} AS NVARCHAR(MAX)) COLLATE Latin1_General_BIN2 LIKE N''%'' + NCHAR(194) + N''%'''
      + N' OR CAST({col} AS NVARCHAR(MAX)) COLLATE Latin1_General_BIN2 LIKE N''%'' + NCHAR(226) + NCHAR(8364) + N''%'')';

    DECLARE @esq SYSNAME, @tab SYSNAME, @col SYSNAME, @sql NVARCHAR(MAX), @n INT, @total INT = 0;
    DECLARE cols CURSOR LOCAL FAST_FORWARD FOR
        SELECT c.TABLE_SCHEMA, c.TABLE_NAME, c.COLUMN_NAME
        FROM INFORMATION_SCHEMA.COLUMNS c
        JOIN INFORMATION_SCHEMA.TABLES  t ON t.TABLE_SCHEMA = c.TABLE_SCHEMA AND t.TABLE_NAME = c.TABLE_NAME
        WHERE t.TABLE_TYPE = 'BASE TABLE'
          AND c.DATA_TYPE IN ('nvarchar', 'varchar', 'nchar', 'char')
          AND COLUMNPROPERTY(OBJECT_ID(QUOTENAME(c.TABLE_SCHEMA) + '.' + QUOTENAME(c.TABLE_NAME)), c.COLUMN_NAME, 'IsComputed') = 0
          -- [instalador] Las tablas de usuarios no se tocan: su DVH no usa marcador de re-sellado y un
          -- cambio de texto ahi bloquearia el login. (DVVertical/Bitacora tampoco: no son texto de negocio.)
          AND c.TABLE_NAME NOT IN ('Usuario', 'Usuario_Seguridad', 'HistorialUsuario', 'DVVertical', 'Bitacora', 'HistorialIntegridad');

    OPEN cols;
    FETCH NEXT FROM cols INTO @esq, @tab, @col;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @sql = N'UPDATE ' + QUOTENAME(@esq) + N'.' + QUOTENAME(@tab)
                 + N' SET ' + QUOTENAME(@col) + N' = ' + REPLACE(@expr, N'{col}', QUOTENAME(@col))
                 + N' WHERE ' + REPLACE(@filtro, N'{col}', QUOTENAME(@col)) + N'; SET @n = @@ROWCOUNT;';
        EXEC sp_executesql @sql, N'@n INT OUTPUT', @n = @n OUTPUT;
        IF @n > 0
        BEGIN
            PRINT CONCAT('  ', @tab, '.', @col, ': ', @n, ' fila(s) corregida(s)');
            SET @total += @n;
        END
        FETCH NEXT FROM cols INTO @esq, @tab, @col;
    END
    CLOSE cols;
    DEALLOCATE cols;

    PRINT CONCAT('Textos corregidos en total: ', @total);
    -- [instalador] Si se corrigieron textos, se autoriza el re-sellado de las tablas con DV (lo hace la app al arrancar).
    IF @total > 0
        INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo)
        SELECT v.T, 1, GETDATE() FROM (VALUES ('__Reseal:Cliente'),('__Reseal:Empleado'),('__Reseal:Reserva'),('__Reseal:Experiencia'),('__Reseal:Organizador')) v(T)
        WHERE NOT EXISTS (SELECT 1 FROM DVVertical d WHERE d.NombreTabla = v.T);

    COMMIT TRANSACTION;
    PRINT '';
    PRINT 'Listo. Ahora: Administración > Diagnóstico de Integridad > «Recalcular todo», y reiniciá la aplicación.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT 'No se aplicó ningún cambio. Error:';
    PRINT ERROR_MESSAGE();
END CATCH;
GO

-- ============================================================================
-- MODULO: 28_Fix_Cancelacion_En_Cascada.sql (Scripts/) (anexado al instalador consolidado)
-- ============================================================================
/* ============================================================================
   28 - PN02/PN03 : Correccion de reservas canceladas EN CASCADA
   ----------------------------------------------------------------------------
   Bug: al cancelar una experiencia completa (CU01-COO, DAL.Experiencia.CancelarEnCascada)
   las reservas quedaban con CancelacionATiempo = NULL y la analitica las contaba como
   cancelaciones TARDIAS, aunque las cancela la empresa y se devuelve el beneficio del plan.

   Desde esta version la cascada graba:
     - CancelacionATiempo = 1
     - MotivoCancelacion  = N'Cancelación de la experiencia: ' + <motivo del Coordinador>
       (BE.Reserva.PrefijoMotivoCancelacionExperiencia; AnaliticaDAL lo usa para contarlas aparte).

   Este script corrige los datos YA existentes. Es IDEMPOTENTE: se puede correr N veces.

   Como se identifican las reservas canceladas en cascada (Estado=2, de una experiencia en
   Estado=4 Cancelada), por su MotivoCancelacion:
     a) ya traen el prefijo nuevo, o
     b) su motivo coincide con el que se registro al cancelar la experiencia
        (BitacoraNegocio Tipo='CancelacionExperiencia', "... — Motivo: <motivo>"), o
     c) tienen el evento por reserva de la cascada en BitacoraNegocio
        ("Reserva #N cancelada por cancelación de la experiencia ...") — cubre motivos largos
        que quedaron truncados en la descripcion de la bitacora.
   Una reserva que el CLIENTE cancelo antes (con otro motivo) no se toca.

   DVH/DVV: CancelacionATiempo y el DVH se calculan en C# (Seguridad.CalculadorDV), no en SQL.
   Se usa el MISMO mecanismo que la migracion 21: marcador de re-sellado '__Reseal:Reserva'
   en DVVertical. El proximo arranque de la app (BLL.Configuracion, verificacion de integridad)
   recalcula DVH/DVV de Reserva UNA vez, consume el marcador y deja constancia en la bitacora
   ("Re-sellado de DV por migración"). El marcador solo se deja si el script cambio filas.

   IMPORTANTE: correr el diagnostico de integridad ANTES de este script. El re-sellado autorizado
   sella la tabla completa: si Reserva ya estaba comprometida, eso se perderia.
   ============================================================================ */

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Prefijo     NVARCHAR(100) = N'Cancelación de la experiencia: ';
DECLARE @SepMotivo   NVARCHAR(20)  = N'— Motivo: ';
DECLARE @LargoSep    INT           = DATALENGTH(@SepMotivo) / 2;   -- LEN() ignora el espacio final
DECLARE @ResCancel   INT           = 2;   -- BE.EstadoReserva.Cancelada
DECLARE @ExpCancel   INT           = 4;   -- BE.EstadoExperiencia.Cancelada
DECLARE @Filas       INT           = 0;

BEGIN TRANSACTION;

    -- Motivo con el que se cancelo cada experiencia, tomado de la bitacora de negocio.
    ;WITH MotivoExp AS (
        SELECT bn.IdExperiencia,
               LTRIM(RTRIM(SUBSTRING(bn.Descripcion,
                     CHARINDEX(@SepMotivo, bn.Descripcion) + @LargoSep, 500))) AS Motivo
        FROM BitacoraNegocio bn
        WHERE bn.Tipo = N'CancelacionExperiencia'
          AND bn.IdExperiencia IS NOT NULL
          AND CHARINDEX(@SepMotivo, bn.Descripcion) > 0
    ),
    Cascada AS (
        SELECT r.IdReserva
        FROM Reserva r
        JOIN Experiencia e ON e.IdExperiencia = r.IdExperiencia
        WHERE r.Estado = @ResCancel
          AND e.Estado = @ExpCancel
          AND (
                ISNULL(r.MotivoCancelacion, N'') LIKE @Prefijo + N'%'                       -- (a)
             OR EXISTS (SELECT 1 FROM MotivoExp m                                           -- (b)
                        WHERE m.IdExperiencia = r.IdExperiencia
                          AND m.Motivo = LTRIM(RTRIM(ISNULL(r.MotivoCancelacion, N''))))
             OR EXISTS (SELECT 1 FROM BitacoraNegocio bn                                    -- (c)
                        WHERE bn.Tipo = N'Cancelacion'
                          AND bn.IdReserva = r.IdReserva
                          AND bn.Descripcion LIKE N'%cancelada por cancelación de la experiencia%')
              )
    )
    UPDATE r
       SET CancelacionATiempo = 1,
           MotivoCancelacion  = CASE
                                  WHEN ISNULL(r.MotivoCancelacion, N'') LIKE @Prefijo + N'%'
                                       THEN r.MotivoCancelacion
                                  ELSE LEFT(@Prefijo + LTRIM(RTRIM(ISNULL(r.MotivoCancelacion, N''))), 300)
                                END
    FROM Reserva r
    JOIN Cascada c ON c.IdReserva = r.IdReserva
    -- Idempotencia: solo filas que todavia no estan corregidas.
    WHERE ISNULL(r.CancelacionATiempo, 0) = 0
       OR ISNULL(r.MotivoCancelacion, N'') NOT LIKE @Prefijo + N'%';

    SET @Filas = @@ROWCOUNT;

    -- Re-sellado de DVH/DVV de Reserva con el mecanismo existente (marcador de migracion).
    IF @Filas > 0
       AND NOT EXISTS (SELECT 1 FROM DVVertical WHERE NombreTabla = N'__Reseal:Reserva')
        INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo)
        VALUES (N'__Reseal:Reserva', 1, GETDATE());

COMMIT TRANSACTION;

IF @Filas > 0
    PRINT CONCAT('PN02/PN03: ', @Filas, ' reserva(s) cancelada(s) en cascada corregida(s) ',
                 '(CancelacionATiempo=1 + prefijo de motivo). Marcador __Reseal:Reserva listo: ',
                 'abrir la app para re-sellar DVH/DVV.');
ELSE
    PRINT 'PN02/PN03: no hay reservas canceladas en cascada pendientes de corregir (sin cambios).';
GO

-- ============================================================================
-- MODULO: 29_Datos_Demo_Volumen_2027.sql (anexado al instalador consolidado)
-- ============================================================================
/* ============================================================================
   29 - Datos de demostración: volumen dic-2026 a jun-2027 (PN01/PN02/PN03)
   ----------------------------------------------------------------------------
   GENERADO a partir de la carga de demo validada en ExperienceHubDB (no editar a mano).
   119 experiencias, 46 clientes, 43 suscripciones, 326 contrataciones,
   643 reservas (+1490 filas de historial), 26 calificaciones y 35 entradas de lista de espera.
   - FECHAS RELATIVAS: los datos se armaron con 'hoy' = 10/12/2026. Al instalar, TODAS las fechas
     se corren los días transcurridos desde entonces, para que lo pasado siga siendo pasado y lo
     futuro, futuro (estados de experiencias y reservas coherentes con la fecha de instalación).
     La oferta de lista de espera vigente se fecha 6 h antes de instalar.
   - Reglas respetadas (validadas): cupo, anticipación máxima del plan, acceso premium, invitados,
     ciudad, edad mínima, límite mensual, solapamiento, vigencia de la suscripción al reservar.
   - Referencias por NOMBRE (ciudad, categoría, organizador, plan, usuario agente): no depende de Ids.
   - DNI en texto plano (como el resto de los datos de demo del instalador): la clave de cifrado es
     por equipo (key.dat + DPAPI); la app los lee igual y los cifra al editarlos.
   - DVH: las filas nuevas entran sin DVH y se deja el marcador __Reseal:<tabla>; la app re-sella
     Cliente/Experiencia/Reserva al arrancar (mismo mecanismo que las migraciones 21 y 23).
   - IDEMPOTENTE: si ya existe la entrada 'CargaDatosDemo' en BitacoraNegocio, no hace nada.
   - Todo en UNA transacción: si algo falla se revierte y se informa, sin cortar la instalación.
   ============================================================================ */
SET NOCOUNT ON;
GO
IF EXISTS (SELECT 1 FROM BitacoraNegocio WHERE Tipo = N'CargaDatosDemo')
    PRINT 'Datos de demo 2027: ya estaban cargados (sin cambios).';
ELSE
BEGIN
BEGIN TRY
    SET XACT_ABORT ON;
    DECLARE @d INT = DATEDIFF(DAY, '2026-12-10', CAST(GETDATE() AS date));     -- corrimiento de fechas
    DECLARE @ofOrig DATETIME = '2026-12-10T12:14:13.020';                                   -- oferta vigente original
    DECLARE @ofNueva DATETIME = DATEADD(HOUR, -6, GETDATE());
    DECLARE @emp INT = (SELECT TOP 1 e.IdEmpleado FROM Empleado e JOIN Usuario u ON u.IdUsuario = e.IdUsuario WHERE u.Username = 'agente');
    IF @emp IS NULL SET @emp = (SELECT TOP 1 IdEmpleado FROM Empleado WHERE Legajo = 'L-001');
    DECLARE @uAgente INT = (SELECT IdUsuario FROM Usuario WHERE Username = 'agente');
    DECLARE @uCoord  INT = (SELECT IdUsuario FROM Usuario WHERE Username = 'coordinador');
    DECLARE @uAdmin  INT = (SELECT IdUsuario FROM Usuario WHERE Username = 'admin');

    DECLARE @cli TABLE (k INT PRIMARY KEY, Nombre NVARCHAR(100), Apellido NVARCHAR(100), DNI NVARCHAR(200), Email NVARCHAR(200), Ciudad NVARCHAR(100), FechaAlta DATETIME, FechaNac DATE);
    DECLARE @sus TABLE (k INT PRIMARY KEY, kCli INT, PlanN NVARCHAR(100), FechaInicio DATE, FechaVto DATE, Estado INT);
    DECLARE @con TABLE (n INT IDENTITY PRIMARY KEY, kCli INT, PlanN NVARCHAR(100), Importe DECIMAL(18,2), Estado INT, Intentos INT, Medio INT, FechaPago DATETIME, FechaComp DATETIME, kSus INT, FechaAlta DATETIME, Cuotas INT, Recargo DECIMAL(5,2), Total DECIMAL(18,2), Tipo INT, kSusRen INT);
    DECLARE @exp TABLE (k INT PRIMARY KEY, Nombre NVARCHAR(200), Descripcion NVARCHAR(500), Cat NVARCHAR(100), Ciudad NVARCHAR(100), Ubicacion NVARCHAR(200), Fecha DATE, Hora TIME, Dur INT, Org NVARCHAR(100), CupoMax INT, CupoDisp INT, EdadMin INT, Premium BIT, Estado INT);
    DECLARE @res TABLE (k INT PRIMARY KEY, kCli INT, kExp INT, Estado INT, FechaReserva DATETIME, Inv INT, FechaCanc DATETIME, Motivo NVARCHAR(300), kSus INT, ATiempo BIT);
    DECLARE @his TABLE (n INT IDENTITY PRIMARY KEY, kRes INT, Op INT, Fecha DATETIME, Usuario NVARCHAR(50), Accion NVARCHAR(50), Campo NVARCHAR(50), Ant NVARCHAR(400), Nue NVARCHAR(400));
    DECLARE @cal TABLE (n INT IDENTITY PRIMARY KEY, kRes INT, Puntaje INT, Comentario NVARCHAR(300), Fecha DATETIME);
    DECLARE @esp TABLE (n INT IDENTITY PRIMARY KEY, kExp INT, kCli INT, Pos INT, Ingreso DATETIME, Estado INT, Oferta DATETIME, Motivo NVARCHAR(20));

    INSERT INTO @cli (k, Nombre, Apellido, DNI, Email, Ciudad, FechaAlta, FechaNac) VALUES
        (534, N'Sofía', N'Pérez', N'40232646', N'sofia.perez@mail.com', N'La Plata', '2026-11-03T18:37:42.977', '1998-07-10'),
        (535, N'Lucas', N'González', N'39647433', N'lucas.gonzalez@mail.com', N'CABA', '2026-11-27T17:55:27.007', '1971-04-02'),
        (536, N'Lucía', N'Molina', N'38793893', N'lucia.molina@mail.com', N'CABA', '2026-11-16T09:44:26.537', '1977-03-01'),
        (537, N'Agustina', N'Benítez', N'36180336', N'agustina.benitez@mail.com', N'CABA', '2026-10-30T05:32:35.990', '1978-02-05'),
        (538, N'Camila', N'Gómez', N'36186710', N'camila.gomez@mail.com', N'Mendoza', '2026-10-28T10:12:13.310', '1976-12-20'),
        (539, N'Lucía', N'Giménez', N'39947765', N'lucia.gimenez@mail.com', N'La Plata', '2026-11-14T12:33:48.497', '1992-10-06'),
        (540, N'Leandro', N'Medina', N'31240210', N'leandro.medina@mail.com', N'Mendoza', '2026-10-25T00:58:41.997', '1994-06-21'),
        (541, N'Camila', N'Vega', N'31437153', N'camila.vega@mail.com', N'CABA', '2026-11-02T16:56:31.847', '1970-02-06'),
        (542, N'Ramiro', N'Silva', N'43193694', N'ramiro.silva@mail.com', N'Mendoza', '2026-10-20T14:29:08.333', '1998-11-01'),
        (543, N'Sofía', N'Ramírez', N'39496559', N'sofia.ramirez@mail.com', N'La Plata', '2026-11-15T05:13:55.733', '1986-05-27'),
        (544, N'Carolina', N'Acosta', N'35395534', N'carolina.acosta@mail.com', N'CABA', '2026-11-21T22:50:35.527', '1963-01-27'),
        (545, N'Santiago', N'Medina', N'30691309', N'santiago.medina@mail.com', N'CABA', '2026-11-06T08:38:36.500', '2000-05-25'),
        (546, N'Tomás', N'Rodríguez', N'42432688', N'tomas.rodriguez@mail.com', N'Córdoba', '2026-11-24T03:54:09.057', '2002-03-26'),
        (547, N'Joaquín', N'Luna', N'31596683', N'joaquin.luna@mail.com', N'La Plata', '2026-11-02T13:48:40.327', '1996-02-06'),
        (548, N'Leandro', N'Herrera', N'30046384', N'leandro.herrera@mail.com', N'Rosario', '2026-11-14T06:21:41.647', '1993-05-15'),
        (549, N'Ramiro', N'Fernández', N'38525818', N'ramiro.fernandez@mail.com', N'Rosario', '2026-10-31T12:54:24.693', '1996-07-05'),
        (550, N'Joaquín', N'Medina', N'32415561', N'joaquin.medina@mail.com', N'Rosario', '2026-11-11T07:00:34.743', '1987-02-15'),
        (551, N'Nicolás', N'Romero', N'34168224', N'nicolas.romero@mail.com', N'Mendoza', '2026-10-22T00:28:47.783', '2001-08-25'),
        (552, N'Micaela', N'Sánchez', N'38120502', N'micaela.sanchez@mail.com', N'La Plata', '2026-11-01T06:20:05.187', '1978-04-07'),
        (553, N'Santiago', N'Ríos', N'30383910', N'santiago.rios@mail.com', N'CABA', '2026-11-23T16:52:31.717', '1989-09-07'),
        (554, N'Federico', N'Flores', N'42698811', N'federico.flores@mail.com', N'CABA', '2026-10-29T13:16:54.343', '2001-08-05'),
        (555, N'Lucía', N'Silva', N'30370314', N'lucia.silva@mail.com', N'Córdoba', '2026-11-08T03:30:44.437', '1967-07-24'),
        (556, N'Julieta', N'Martínez', N'44539622', N'julieta.martinez@mail.com', N'Córdoba', '2026-11-10T22:32:07.187', '1964-11-07'),
        (557, N'Carolina', N'González', N'31086458', N'carolina.gonzalez@mail.com', N'Córdoba', '2026-11-14T16:45:15.473', '1965-08-14'),
        (558, N'Sofía', N'Romero', N'33435256', N'sofia.romero@mail.com', N'Córdoba', '2026-11-08T02:57:10.073', '1997-09-12'),
        (559, N'Lucía', N'Aguirre', N'33433340', N'lucia.aguirre@mail.com', N'Rosario', '2026-11-10T05:42:28.597', '1972-10-01'),
        (560, N'Lucía', N'Ortiz', N'40904508', N'lucia.ortiz@mail.com', N'Rosario', '2026-11-08T19:56:26.283', '1994-09-25'),
        (561, N'Florencia', N'Benítez', N'44120915', N'florencia.benitez@mail.com', N'CABA', '2026-11-25T17:58:33.270', '1986-07-20'),
        (562, N'Micaela', N'Fernández', N'37088777', N'micaela.fernandez@mail.com', N'CABA', '2026-11-22T18:56:12.913', '1974-05-10'),
        (563, N'Franco', N'Pérez', N'37322896', N'franco.perez@mail.com', N'La Plata', '2026-11-04T01:36:37.907', '1989-09-01'),
        (564, N'Sofía', N'Fernández', N'38809680', N'sofia.fernandez@mail.com', N'CABA', '2026-10-31T08:36:08.620', '2002-12-05'),
        (565, N'Carolina', N'Sánchez', N'33984185', N'carolina.sanchez@mail.com', N'CABA', '2026-11-02T04:40:07.807', '1995-06-04'),
        (566, N'Matías', N'Castro', N'32633331', N'matias.castro@mail.com', N'Córdoba', '2026-10-26T21:32:16.637', '1975-02-19'),
        (567, N'Mateo', N'Martínez', N'42049078', N'mateo.martinez@mail.com', N'CABA', '2026-11-12T00:22:33.537', '1972-07-09'),
        (568, N'Tomás', N'Sosa', N'44444759', N'tomas.sosa@mail.com', N'Rosario', '2026-11-09T02:32:23.730', '2003-06-13'),
        (569, N'Leandro', N'López', N'37949073', N'leandro.lopez@mail.com', N'CABA', '2026-10-21T15:51:59.873', '1968-01-20'),
        (570, N'Martina', N'Vega', N'36341447', N'martina.vega@mail.com', N'Córdoba', '2026-11-24T02:29:20.730', '1985-11-07'),
        (571, N'Rocío', N'Silva', N'43246906', N'rocio.silva@mail.com', N'CABA', '2026-11-20T23:11:04.107', '1972-08-03'),
        (572, N'Bruno', N'Molina', N'42982615', N'bruno.molina@mail.com', N'CABA', '2026-10-13T07:21:18.687', '1986-08-16'),
        (573, N'Paula', N'Castro', N'34004125', N'paula.castro@mail.com', N'Rosario', '2026-10-06T15:59:14.350', '1989-08-15'),
        (574, N'Mateo', N'Benítez', N'38295164', N'mateo.benitez@mail.com', N'Mendoza', '2026-10-09T17:21:59.730', '1968-05-26'),
        (575, N'Martina', N'Rodríguez', N'31679216', N'martina.rodriguez@mail.com', N'Mendoza', '2026-10-04T13:20:44.730', '1987-09-04'),
        (576, N'Sofía', N'Aguirre', N'31114784', N'sofia.aguirre@mail.com', N'La Plata', '2026-10-11T08:12:56.107', '1971-03-18'),
        (577, N'Carolina', N'Silva', N'39301855', N'carolina.silva@mail.com', N'Mendoza', '2026-12-05T14:00:00.000', '1963-03-20'),
        (578, N'Rocío', N'Álvarez', N'41754028', N'rocio.alvarez@mail.com', N'CABA', '2026-12-09T16:00:00.000', '1989-07-21'),
        (579, N'Mateo', N'Acosta', N'38440360', N'mateo.acosta@mail.com', N'Córdoba', '2026-12-07T17:00:00.000', '1988-09-26');
    INSERT INTO @sus (k, kCli, PlanN, FechaInicio, FechaVto, Estado) VALUES
        (531, 534, N'Premium', '2026-11-03', '2027-07-03', 0),
        (532, 535, N'Estándar', '2026-11-27', '2027-07-27', 0),
        (533, 536, N'Premium', '2026-11-16', '2027-07-16', 0),
        (534, 537, N'Estándar', '2026-10-30', '2027-06-30', 0),
        (535, 538, N'Estándar', '2026-10-28', '2027-07-28', 0),
        (536, 539, N'Premium', '2026-11-14', '2027-07-14', 0),
        (537, 540, N'Básico', '2026-10-25', '2027-07-25', 0),
        (538, 541, N'Básico', '2026-11-02', '2027-07-02', 0),
        (539, 542, N'Estándar', '2026-10-20', '2027-07-20', 0),
        (540, 543, N'Premium', '2026-11-15', '2027-07-15', 0),
        (541, 544, N'Estándar', '2026-11-21', '2027-07-21', 0),
        (542, 545, N'Estándar', '2026-11-06', '2027-07-06', 0),
        (543, 546, N'Básico', '2026-11-24', '2027-07-24', 0),
        (544, 547, N'Premium', '2026-11-02', '2027-07-02', 0),
        (545, 548, N'Estándar', '2026-11-14', '2027-07-14', 0),
        (546, 549, N'Básico', '2026-10-31', '2027-06-30', 0),
        (547, 550, N'Estándar', '2026-11-11', '2027-07-11', 0),
        (548, 551, N'Premium', '2026-10-22', '2027-07-22', 0),
        (549, 552, N'Premium', '2026-11-01', '2027-07-01', 0),
        (550, 553, N'Premium', '2026-11-23', '2027-07-23', 0),
        (551, 554, N'Básico', '2026-10-29', '2027-07-29', 0),
        (552, 555, N'Básico', '2026-11-08', '2027-07-08', 0),
        (553, 556, N'Premium', '2026-11-10', '2027-07-10', 0),
        (554, 557, N'Premium', '2026-11-14', '2027-07-14', 0),
        (555, 558, N'Básico', '2026-11-08', '2027-07-08', 0),
        (556, 559, N'Estándar', '2026-11-10', '2027-07-10', 0),
        (557, 560, N'Básico', '2026-11-08', '2027-07-08', 0),
        (558, 561, N'Básico', '2026-11-25', '2027-07-25', 0),
        (559, 562, N'Estándar', '2026-11-22', '2027-07-22', 0),
        (560, 563, N'Estándar', '2026-11-04', '2027-07-04', 0),
        (561, 564, N'Estándar', '2026-10-31', '2027-06-30', 0),
        (562, 565, N'Premium', '2026-11-02', '2027-07-02', 0),
        (563, 566, N'Estándar', '2026-10-26', '2027-07-26', 0),
        (564, 567, N'Estándar', '2026-11-12', '2027-07-12', 0),
        (565, 568, N'Estándar', '2026-11-09', '2027-07-09', 0),
        (566, 569, N'Premium', '2026-10-21', '2027-07-21', 0),
        (567, 570, N'Premium', '2026-11-24', '2027-07-24', 0),
        (568, 571, N'Básico', '2026-11-20', '2027-07-20', 0),
        (569, 572, N'Básico', '2026-10-13', '2026-11-13', 2),
        (570, 573, N'Estándar', '2026-10-06', '2026-11-06', 2),
        (571, 574, N'Estándar', '2026-10-09', '2026-11-09', 2),
        (572, 575, N'Estándar', '2026-10-04', '2026-11-04', 2),
        (573, 576, N'Premium', '2026-10-11', '2026-11-11', 2);
    INSERT INTO @con (kCli, PlanN, Importe, Estado, Intentos, Medio, FechaPago, FechaComp, kSus, FechaAlta, Cuotas, Recargo, Total, Tipo, kSusRen) VALUES
        (534, N'Premium', 25000.00, 3, 0, 1, '2026-11-03T18:37:42.977', '2026-11-03T18:37:42.977', 531, '2026-11-03T01:37:42.977', 1, 0.00, 25000.00, 0, NULL),
        (534, N'Premium', 25000.00, 3, 0, 1, '2026-12-03T13:00:00.000', '2026-12-03T13:00:00.000', 531, '2026-11-30T10:00:00.000', 3, 10.00, 27500.00, 1, 531),
        (534, N'Premium', 25000.00, 3, 0, 2, '2027-01-01T12:00:00.000', '2027-01-01T12:00:00.000', 531, '2026-12-31T10:00:00.000', 1, 0.00, 25000.00, 1, 531),
        (534, N'Premium', 25000.00, 3, 0, 1, '2027-02-03T09:00:00.000', '2027-02-03T09:00:00.000', 531, '2027-01-31T10:00:00.000', 3, 10.00, 27500.00, 1, 531),
        (534, N'Premium', 25000.00, 3, 0, 0, '2027-03-03T14:00:00.000', '2027-03-03T14:00:00.000', 531, '2027-02-28T10:00:00.000', 1, 0.00, 25000.00, 1, 531),
        (534, N'Premium', 25000.00, 3, 0, 0, '2027-04-01T16:00:00.000', '2027-04-01T16:00:00.000', 531, '2027-03-31T10:00:00.000', 1, 0.00, 25000.00, 1, 531),
        (534, N'Premium', 25000.00, 3, 0, 1, '2027-05-02T13:00:00.000', '2027-05-02T13:00:00.000', 531, '2027-04-30T10:00:00.000', 1, 0.00, 25000.00, 1, 531),
        (534, N'Premium', 25000.00, 3, 0, 0, '2027-06-03T17:00:00.000', '2027-06-03T17:00:00.000', 531, '2027-05-31T10:00:00.000', 1, 0.00, 25000.00, 1, 531),
        (535, N'Estándar', 15000.00, 3, 0, 2, '2026-11-27T17:55:27.007', '2026-11-27T17:55:27.007', 532, '2026-11-27T14:55:27.007', 1, 0.00, 15000.00, 0, NULL),
        (535, N'Estándar', 15000.00, 3, 0, 1, '2026-12-26T10:00:00.000', '2026-12-26T10:00:00.000', 532, '2026-12-24T10:00:00.000', 1, 0.00, 15000.00, 1, 532),
        (535, N'Estándar', 15000.00, 3, 0, 0, '2027-01-27T17:00:00.000', '2027-01-27T17:00:00.000', 532, '2027-01-24T10:00:00.000', 1, 0.00, 15000.00, 1, 532),
        (535, N'Estándar', 15000.00, 3, 0, 0, '2027-02-25T12:00:00.000', '2027-02-25T12:00:00.000', 532, '2027-02-24T10:00:00.000', 1, 0.00, 15000.00, 1, 532),
        (535, N'Estándar', 15000.00, 3, 0, 1, '2027-03-26T09:00:00.000', '2027-03-26T09:00:00.000', 532, '2027-03-24T10:00:00.000', 1, 0.00, 15000.00, 1, 532),
        (535, N'Estándar', 15000.00, 3, 0, 1, '2027-04-27T12:00:00.000', '2027-04-27T12:00:00.000', 532, '2027-04-24T10:00:00.000', 1, 0.00, 15000.00, 1, 532),
        (535, N'Estándar', 15000.00, 3, 0, 2, '2027-05-25T12:00:00.000', '2027-05-25T12:00:00.000', 532, '2027-05-24T10:00:00.000', 1, 0.00, 15000.00, 1, 532),
        (535, N'Estándar', 15000.00, 3, 0, 1, '2027-06-27T14:00:00.000', '2027-06-27T14:00:00.000', 532, '2027-06-24T10:00:00.000', 1, 0.00, 15000.00, 1, 532),
        (536, N'Premium', 25000.00, 3, 0, 1, '2026-11-16T09:44:26.537', '2026-11-16T09:44:26.537', 533, '2026-11-15T15:44:26.537', 1, 0.00, 25000.00, 0, NULL),
        (536, N'Premium', 25000.00, 3, 0, 1, '2026-12-14T16:00:00.000', '2026-12-14T16:00:00.000', 533, '2026-12-13T10:00:00.000', 1, 0.00, 25000.00, 1, 533),
        (536, N'Premium', 25000.00, 3, 0, 2, '2027-01-16T16:00:00.000', '2027-01-16T16:00:00.000', 533, '2027-01-13T10:00:00.000', 1, 0.00, 25000.00, 1, 533),
        (536, N'Premium', 25000.00, 3, 0, 1, '2027-02-15T14:00:00.000', '2027-02-15T14:00:00.000', 533, '2027-02-13T10:00:00.000', 1, 0.00, 25000.00, 1, 533),
        (536, N'Premium', 25000.00, 3, 0, 2, '2027-03-15T16:00:00.000', '2027-03-15T16:00:00.000', 533, '2027-03-13T10:00:00.000', 1, 0.00, 25000.00, 1, 533),
        (536, N'Premium', 25000.00, 3, 0, 0, '2027-04-14T14:00:00.000', '2027-04-14T14:00:00.000', 533, '2027-04-13T10:00:00.000', 1, 0.00, 25000.00, 1, 533),
        (536, N'Premium', 25000.00, 3, 0, 1, '2027-05-14T09:00:00.000', '2027-05-14T09:00:00.000', 533, '2027-05-13T10:00:00.000', 3, 10.00, 27500.00, 1, 533),
        (536, N'Premium', 25000.00, 3, 0, 0, '2027-06-16T15:00:00.000', '2027-06-16T15:00:00.000', 533, '2027-06-13T10:00:00.000', 1, 0.00, 25000.00, 1, 533),
        (537, N'Estándar', 15000.00, 3, 0, 2, '2026-10-30T05:32:35.990', '2026-10-30T05:32:35.990', 534, '2026-10-30T00:32:35.990', 1, 0.00, 15000.00, 0, NULL),
        (537, N'Estándar', 15000.00, 3, 0, 1, '2026-11-28T11:00:00.000', '2026-11-28T11:00:00.000', 534, '2026-11-27T10:00:00.000', 1, 0.00, 15000.00, 1, 534),
        (537, N'Estándar', 15000.00, 3, 0, 1, '2026-12-30T10:00:00.000', '2026-12-30T10:00:00.000', 534, '2026-12-27T10:00:00.000', 3, 10.00, 16500.00, 1, 534),
        (537, N'Estándar', 15000.00, 3, 0, 1, '2027-01-30T13:00:00.000', '2027-01-30T13:00:00.000', 534, '2027-01-27T10:00:00.000', 1, 0.00, 15000.00, 1, 534),
        (537, N'Estándar', 15000.00, 3, 0, 2, '2027-02-26T14:00:00.000', '2027-02-26T14:00:00.000', 534, '2027-02-25T10:00:00.000', 1, 0.00, 15000.00, 1, 534),
        (537, N'Estándar', 15000.00, 3, 0, 0, '2027-03-27T15:00:00.000', '2027-03-27T15:00:00.000', 534, '2027-03-25T10:00:00.000', 1, 0.00, 15000.00, 1, 534),
        (537, N'Estándar', 15000.00, 3, 0, 1, '2027-04-28T11:00:00.000', '2027-04-28T11:00:00.000', 534, '2027-04-25T10:00:00.000', 3, 10.00, 16500.00, 1, 534),
        (537, N'Estándar', 15000.00, 3, 0, 1, '2027-05-27T17:00:00.000', '2027-05-27T17:00:00.000', 534, '2027-05-25T10:00:00.000', 1, 0.00, 15000.00, 1, 534),
        (537, N'Estándar', 15000.00, 3, 0, 2, '2027-06-26T15:00:00.000', '2027-06-26T15:00:00.000', 534, '2027-06-25T10:00:00.000', 1, 0.00, 15000.00, 1, 534),
        (538, N'Estándar', 15000.00, 3, 0, 0, '2026-10-28T10:12:13.310', '2026-10-28T10:12:13.310', 535, '2026-10-28T01:12:13.310', 1, 0.00, 15000.00, 0, NULL),
        (538, N'Estándar', 15000.00, 3, 0, 1, '2026-11-27T12:00:00.000', '2026-11-27T12:00:00.000', 535, '2026-11-25T10:00:00.000', 1, 0.00, 15000.00, 1, 535),
        (538, N'Estándar', 15000.00, 3, 0, 2, '2026-12-26T17:00:00.000', '2026-12-26T17:00:00.000', 535, '2026-12-25T10:00:00.000', 1, 0.00, 15000.00, 1, 535),
        (538, N'Estándar', 15000.00, 3, 0, 2, '2027-01-28T11:00:00.000', '2027-01-28T11:00:00.000', 535, '2027-01-25T10:00:00.000', 1, 0.00, 15000.00, 1, 535),
        (538, N'Estándar', 15000.00, 3, 0, 0, '2027-02-27T16:00:00.000', '2027-02-27T16:00:00.000', 535, '2027-02-25T10:00:00.000', 1, 0.00, 15000.00, 1, 535),
        (538, N'Estándar', 15000.00, 3, 0, 0, '2027-03-26T12:00:00.000', '2027-03-26T12:00:00.000', 535, '2027-03-25T10:00:00.000', 1, 0.00, 15000.00, 1, 535),
        (538, N'Estándar', 15000.00, 3, 0, 2, '2027-04-27T15:00:00.000', '2027-04-27T15:00:00.000', 535, '2027-04-25T10:00:00.000', 1, 0.00, 15000.00, 1, 535),
        (538, N'Estándar', 15000.00, 3, 0, 0, '2027-05-27T12:00:00.000', '2027-05-27T12:00:00.000', 535, '2027-05-25T10:00:00.000', 1, 0.00, 15000.00, 1, 535),
        (538, N'Estándar', 15000.00, 3, 0, 2, '2027-06-26T09:00:00.000', '2027-06-26T09:00:00.000', 535, '2027-06-25T10:00:00.000', 1, 0.00, 15000.00, 1, 535),
        (539, N'Premium', 25000.00, 3, 0, 2, '2026-11-14T12:33:48.497', '2026-11-14T12:33:48.497', 536, '2026-11-13T20:33:48.497', 1, 0.00, 25000.00, 0, NULL),
        (539, N'Premium', 25000.00, 3, 0, 1, '2026-12-13T13:00:00.000', '2026-12-13T13:00:00.000', 536, '2026-12-11T10:00:00.000', 1, 0.00, 25000.00, 1, 536),
        (539, N'Premium', 25000.00, 3, 0, 1, '2027-01-13T14:00:00.000', '2027-01-13T14:00:00.000', 536, '2027-01-11T10:00:00.000', 3, 10.00, 27500.00, 1, 536),
        (539, N'Premium', 25000.00, 3, 0, 2, '2027-02-13T13:00:00.000', '2027-02-13T13:00:00.000', 536, '2027-02-11T10:00:00.000', 1, 0.00, 25000.00, 1, 536),
        (539, N'Premium', 25000.00, 3, 0, 2, '2027-03-14T14:00:00.000', '2027-03-14T14:00:00.000', 536, '2027-03-11T10:00:00.000', 1, 0.00, 25000.00, 1, 536),
        (539, N'Premium', 25000.00, 3, 0, 0, '2027-04-12T17:00:00.000', '2027-04-12T17:00:00.000', 536, '2027-04-11T10:00:00.000', 1, 0.00, 25000.00, 1, 536),
        (539, N'Premium', 25000.00, 3, 0, 0, '2027-05-14T11:00:00.000', '2027-05-14T11:00:00.000', 536, '2027-05-11T10:00:00.000', 1, 0.00, 25000.00, 1, 536),
        (539, N'Premium', 25000.00, 3, 0, 1, '2027-06-12T17:00:00.000', '2027-06-12T17:00:00.000', 536, '2027-06-11T10:00:00.000', 1, 0.00, 25000.00, 1, 536),
        (540, N'Básico', 8000.00, 3, 0, 2, '2026-10-25T00:58:41.997', '2026-10-25T00:58:41.997', 537, '2026-10-24T22:58:41.997', 1, 0.00, 8000.00, 0, NULL),
        (540, N'Básico', 8000.00, 3, 0, 0, '2026-11-23T15:00:00.000', '2026-11-23T15:00:00.000', 537, '2026-11-22T10:00:00.000', 1, 0.00, 8000.00, 1, 537),
        (540, N'Básico', 8000.00, 3, 0, 2, '2026-12-24T12:00:00.000', '2026-12-24T12:00:00.000', 537, '2026-12-22T10:00:00.000', 1, 0.00, 8000.00, 1, 537),
        (540, N'Básico', 8000.00, 3, 0, 1, '2027-01-23T10:00:00.000', '2027-01-23T10:00:00.000', 537, '2027-01-22T10:00:00.000', 1, 0.00, 8000.00, 1, 537),
        (540, N'Básico', 8000.00, 3, 0, 2, '2027-02-23T10:00:00.000', '2027-02-23T10:00:00.000', 537, '2027-02-22T10:00:00.000', 1, 0.00, 8000.00, 1, 537),
        (540, N'Básico', 8000.00, 3, 0, 2, '2027-03-25T17:00:00.000', '2027-03-25T17:00:00.000', 537, '2027-03-22T10:00:00.000', 1, 0.00, 8000.00, 1, 537),
        (540, N'Básico', 8000.00, 3, 0, 2, '2027-04-23T13:00:00.000', '2027-04-23T13:00:00.000', 537, '2027-04-22T10:00:00.000', 1, 0.00, 8000.00, 1, 537),
        (540, N'Básico', 8000.00, 3, 0, 1, '2027-05-24T10:00:00.000', '2027-05-24T10:00:00.000', 537, '2027-05-22T10:00:00.000', 1, 0.00, 8000.00, 1, 537),
        (540, N'Básico', 8000.00, 3, 0, 2, '2027-06-25T15:00:00.000', '2027-06-25T15:00:00.000', 537, '2027-06-22T10:00:00.000', 1, 0.00, 8000.00, 1, 537),
        (541, N'Básico', 8000.00, 3, 0, 2, '2026-11-02T16:56:31.847', '2026-11-02T16:56:31.847', 538, '2026-11-02T03:56:31.847', 1, 0.00, 8000.00, 0, NULL),
        (541, N'Básico', 8000.00, 3, 0, 2, '2026-11-30T13:00:00.000', '2026-11-30T13:00:00.000', 538, '2026-11-29T10:00:00.000', 1, 0.00, 8000.00, 1, 538),
        (541, N'Básico', 8000.00, 3, 0, 2, '2026-12-31T14:00:00.000', '2026-12-31T14:00:00.000', 538, '2026-12-30T10:00:00.000', 1, 0.00, 8000.00, 1, 538),
        (541, N'Básico', 8000.00, 3, 0, 2, '2027-01-31T14:00:00.000', '2027-01-31T14:00:00.000', 538, '2027-01-30T10:00:00.000', 1, 0.00, 8000.00, 1, 538),
        (541, N'Básico', 8000.00, 3, 0, 2, '2027-03-02T10:00:00.000', '2027-03-02T10:00:00.000', 538, '2027-02-27T10:00:00.000', 1, 0.00, 8000.00, 1, 538),
        (541, N'Básico', 8000.00, 3, 0, 1, '2027-04-01T12:00:00.000', '2027-04-01T12:00:00.000', 538, '2027-03-30T10:00:00.000', 3, 10.00, 8800.00, 1, 538),
        (541, N'Básico', 8000.00, 3, 0, 0, '2027-04-30T09:00:00.000', '2027-04-30T09:00:00.000', 538, '2027-04-29T10:00:00.000', 1, 0.00, 8000.00, 1, 538),
        (541, N'Básico', 8000.00, 3, 0, 0, '2027-06-02T10:00:00.000', '2027-06-02T10:00:00.000', 538, '2027-05-30T10:00:00.000', 1, 0.00, 8000.00, 1, 538),
        (542, N'Estándar', 15000.00, 3, 0, 0, '2026-10-20T14:29:08.333', '2026-10-20T14:29:08.333', 539, '2026-10-20T10:29:08.333', 1, 0.00, 15000.00, 0, NULL),
        (542, N'Estándar', 15000.00, 3, 0, 2, '2026-11-18T15:00:00.000', '2026-11-18T15:00:00.000', 539, '2026-11-17T10:00:00.000', 1, 0.00, 15000.00, 1, 539),
        (542, N'Estándar', 15000.00, 3, 0, 0, '2026-12-20T10:00:00.000', '2026-12-20T10:00:00.000', 539, '2026-12-17T10:00:00.000', 1, 0.00, 15000.00, 1, 539),
        (542, N'Estándar', 15000.00, 3, 0, 0, '2027-01-18T12:00:00.000', '2027-01-18T12:00:00.000', 539, '2027-01-17T10:00:00.000', 1, 0.00, 15000.00, 1, 539),
        (542, N'Estándar', 15000.00, 3, 0, 2, '2027-02-20T12:00:00.000', '2027-02-20T12:00:00.000', 539, '2027-02-17T10:00:00.000', 1, 0.00, 15000.00, 1, 539),
        (542, N'Estándar', 15000.00, 3, 0, 1, '2027-03-18T09:00:00.000', '2027-03-18T09:00:00.000', 539, '2027-03-17T10:00:00.000', 3, 10.00, 16500.00, 1, 539),
        (542, N'Estándar', 15000.00, 3, 0, 2, '2027-04-19T11:00:00.000', '2027-04-19T11:00:00.000', 539, '2027-04-17T10:00:00.000', 1, 0.00, 15000.00, 1, 539),
        (542, N'Estándar', 15000.00, 3, 0, 2, '2027-05-19T12:00:00.000', '2027-05-19T12:00:00.000', 539, '2027-05-17T10:00:00.000', 1, 0.00, 15000.00, 1, 539),
        (542, N'Estándar', 15000.00, 3, 0, 0, '2027-06-18T16:00:00.000', '2027-06-18T16:00:00.000', 539, '2027-06-17T10:00:00.000', 1, 0.00, 15000.00, 1, 539),
        (543, N'Premium', 25000.00, 3, 0, 0, '2026-11-15T05:13:55.733', '2026-11-15T05:13:55.733', 540, '2026-11-14T20:13:55.733', 1, 0.00, 25000.00, 0, NULL),
        (543, N'Premium', 25000.00, 3, 0, 1, '2026-12-14T16:00:00.000', '2026-12-14T16:00:00.000', 540, '2026-12-12T10:00:00.000', 1, 0.00, 25000.00, 1, 540),
        (543, N'Premium', 25000.00, 3, 0, 2, '2027-01-14T12:00:00.000', '2027-01-14T12:00:00.000', 540, '2027-01-12T10:00:00.000', 1, 0.00, 25000.00, 1, 540),
        (543, N'Premium', 25000.00, 3, 0, 2, '2027-02-15T17:00:00.000', '2027-02-15T17:00:00.000', 540, '2027-02-12T10:00:00.000', 1, 0.00, 25000.00, 1, 540),
        (543, N'Premium', 25000.00, 3, 0, 2, '2027-03-14T12:00:00.000', '2027-03-14T12:00:00.000', 540, '2027-03-12T10:00:00.000', 1, 0.00, 25000.00, 1, 540),
        (543, N'Premium', 25000.00, 3, 0, 1, '2027-04-14T15:00:00.000', '2027-04-14T15:00:00.000', 540, '2027-04-12T10:00:00.000', 3, 10.00, 27500.00, 1, 540),
        (543, N'Premium', 25000.00, 3, 0, 0, '2027-05-13T15:00:00.000', '2027-05-13T15:00:00.000', 540, '2027-05-12T10:00:00.000', 1, 0.00, 25000.00, 1, 540),
        (543, N'Premium', 25000.00, 3, 0, 2, '2027-06-13T13:00:00.000', '2027-06-13T13:00:00.000', 540, '2027-06-12T10:00:00.000', 1, 0.00, 25000.00, 1, 540),
        (544, N'Estándar', 15000.00, 3, 0, 2, '2026-11-21T22:50:35.527', '2026-11-21T22:50:35.527', 541, '2026-11-21T12:50:35.527', 1, 0.00, 15000.00, 0, NULL),
        (544, N'Estándar', 15000.00, 3, 0, 1, '2026-12-20T14:00:00.000', '2026-12-20T14:00:00.000', 541, '2026-12-18T10:00:00.000', 1, 0.00, 15000.00, 1, 541),
        (544, N'Estándar', 15000.00, 3, 0, 0, '2027-01-19T16:00:00.000', '2027-01-19T16:00:00.000', 541, '2027-01-18T10:00:00.000', 1, 0.00, 15000.00, 1, 541),
        (544, N'Estándar', 15000.00, 3, 0, 0, '2027-02-19T09:00:00.000', '2027-02-19T09:00:00.000', 541, '2027-02-18T10:00:00.000', 1, 0.00, 15000.00, 1, 541),
        (544, N'Estándar', 15000.00, 3, 0, 1, '2027-03-20T14:00:00.000', '2027-03-20T14:00:00.000', 541, '2027-03-18T10:00:00.000', 1, 0.00, 15000.00, 1, 541),
        (544, N'Estándar', 15000.00, 3, 0, 2, '2027-04-20T17:00:00.000', '2027-04-20T17:00:00.000', 541, '2027-04-18T10:00:00.000', 1, 0.00, 15000.00, 1, 541),
        (544, N'Estándar', 15000.00, 3, 0, 0, '2027-05-20T11:00:00.000', '2027-05-20T11:00:00.000', 541, '2027-05-18T10:00:00.000', 1, 0.00, 15000.00, 1, 541),
        (544, N'Estándar', 15000.00, 3, 0, 0, '2027-06-19T16:00:00.000', '2027-06-19T16:00:00.000', 541, '2027-06-18T10:00:00.000', 1, 0.00, 15000.00, 1, 541),
        (545, N'Estándar', 15000.00, 3, 0, 0, '2026-11-06T08:38:36.500', '2026-11-06T08:38:36.500', 542, '2026-11-05T20:38:36.500', 1, 0.00, 15000.00, 0, NULL),
        (545, N'Estándar', 15000.00, 3, 0, 0, '2026-12-04T16:00:00.000', '2026-12-04T16:00:00.000', 542, '2026-12-03T10:00:00.000', 1, 0.00, 15000.00, 1, 542),
        (545, N'Estándar', 15000.00, 3, 0, 0, '2027-01-06T10:00:00.000', '2027-01-06T10:00:00.000', 542, '2027-01-03T10:00:00.000', 1, 0.00, 15000.00, 1, 542),
        (545, N'Estándar', 15000.00, 3, 0, 2, '2027-02-04T09:00:00.000', '2027-02-04T09:00:00.000', 542, '2027-02-03T10:00:00.000', 1, 0.00, 15000.00, 1, 542),
        (545, N'Estándar', 15000.00, 3, 0, 0, '2027-03-06T15:00:00.000', '2027-03-06T15:00:00.000', 542, '2027-03-03T10:00:00.000', 1, 0.00, 15000.00, 1, 542),
        (545, N'Estándar', 15000.00, 3, 0, 0, '2027-04-06T11:00:00.000', '2027-04-06T11:00:00.000', 542, '2027-04-03T10:00:00.000', 1, 0.00, 15000.00, 1, 542),
        (545, N'Estándar', 15000.00, 3, 0, 2, '2027-05-06T14:00:00.000', '2027-05-06T14:00:00.000', 542, '2027-05-03T10:00:00.000', 1, 0.00, 15000.00, 1, 542),
        (545, N'Estándar', 15000.00, 3, 0, 2, '2027-06-05T10:00:00.000', '2027-06-05T10:00:00.000', 542, '2027-06-03T10:00:00.000', 1, 0.00, 15000.00, 1, 542),
        (546, N'Básico', 8000.00, 3, 0, 0, '2026-11-24T03:54:09.057', '2026-11-24T03:54:09.057', 543, '2026-11-23T13:54:09.057', 1, 0.00, 8000.00, 0, NULL),
        (546, N'Básico', 8000.00, 3, 0, 0, '2026-12-24T11:00:00.000', '2026-12-24T11:00:00.000', 543, '2026-12-21T10:00:00.000', 1, 0.00, 8000.00, 1, 543),
        (546, N'Básico', 8000.00, 3, 0, 1, '2027-01-22T14:00:00.000', '2027-01-22T14:00:00.000', 543, '2027-01-21T10:00:00.000', 3, 10.00, 8800.00, 1, 543),
        (546, N'Básico', 8000.00, 3, 0, 0, '2027-02-23T13:00:00.000', '2027-02-23T13:00:00.000', 543, '2027-02-21T10:00:00.000', 1, 0.00, 8000.00, 1, 543),
        (546, N'Básico', 8000.00, 3, 0, 2, '2027-03-23T17:00:00.000', '2027-03-23T17:00:00.000', 543, '2027-03-21T10:00:00.000', 1, 0.00, 8000.00, 1, 543),
        (546, N'Básico', 8000.00, 3, 0, 2, '2027-04-22T13:00:00.000', '2027-04-22T13:00:00.000', 543, '2027-04-21T10:00:00.000', 1, 0.00, 8000.00, 1, 543),
        (546, N'Básico', 8000.00, 3, 0, 1, '2027-05-24T14:00:00.000', '2027-05-24T14:00:00.000', 543, '2027-05-21T10:00:00.000', 1, 0.00, 8000.00, 1, 543),
        (546, N'Básico', 8000.00, 3, 0, 1, '2027-06-22T15:00:00.000', '2027-06-22T15:00:00.000', 543, '2027-06-21T10:00:00.000', 1, 0.00, 8000.00, 1, 543),
        (547, N'Premium', 25000.00, 3, 0, 0, '2026-11-02T13:48:40.327', '2026-11-02T13:48:40.327', 544, '2026-11-02T07:48:40.327', 1, 0.00, 25000.00, 0, NULL),
        (547, N'Premium', 25000.00, 3, 0, 0, '2026-11-30T10:00:00.000', '2026-11-30T10:00:00.000', 544, '2026-11-29T10:00:00.000', 1, 0.00, 25000.00, 1, 544),
        (547, N'Premium', 25000.00, 3, 0, 0, '2027-01-01T12:00:00.000', '2027-01-01T12:00:00.000', 544, '2026-12-30T10:00:00.000', 1, 0.00, 25000.00, 1, 544),
        (547, N'Premium', 25000.00, 3, 0, 0, '2027-02-02T15:00:00.000', '2027-02-02T15:00:00.000', 544, '2027-01-30T10:00:00.000', 1, 0.00, 25000.00, 1, 544),
        (547, N'Premium', 25000.00, 3, 0, 0, '2027-02-28T09:00:00.000', '2027-02-28T09:00:00.000', 544, '2027-02-27T10:00:00.000', 1, 0.00, 25000.00, 1, 544),
        (547, N'Premium', 25000.00, 3, 0, 1, '2027-04-01T15:00:00.000', '2027-04-01T15:00:00.000', 544, '2027-03-30T10:00:00.000', 3, 10.00, 27500.00, 1, 544),
        (547, N'Premium', 25000.00, 3, 0, 2, '2027-05-02T11:00:00.000', '2027-05-02T11:00:00.000', 544, '2027-04-29T10:00:00.000', 1, 0.00, 25000.00, 1, 544),
        (547, N'Premium', 25000.00, 3, 0, 0, '2027-06-02T10:00:00.000', '2027-06-02T10:00:00.000', 544, '2027-05-30T10:00:00.000', 1, 0.00, 25000.00, 1, 544),
        (548, N'Estándar', 15000.00, 3, 0, 2, '2026-11-14T06:21:41.647', '2026-11-14T06:21:41.647', 545, '2026-11-14T03:21:41.647', 1, 0.00, 15000.00, 0, NULL),
        (548, N'Estándar', 15000.00, 3, 0, 0, '2026-12-13T13:00:00.000', '2026-12-13T13:00:00.000', 545, '2026-12-11T10:00:00.000', 1, 0.00, 15000.00, 1, 545),
        (548, N'Estándar', 15000.00, 3, 0, 1, '2027-01-12T12:00:00.000', '2027-01-12T12:00:00.000', 545, '2027-01-11T10:00:00.000', 1, 0.00, 15000.00, 1, 545),
        (548, N'Estándar', 15000.00, 3, 0, 1, '2027-02-13T15:00:00.000', '2027-02-13T15:00:00.000', 545, '2027-02-11T10:00:00.000', 3, 10.00, 16500.00, 1, 545),
        (548, N'Estándar', 15000.00, 3, 0, 2, '2027-03-12T13:00:00.000', '2027-03-12T13:00:00.000', 545, '2027-03-11T10:00:00.000', 1, 0.00, 15000.00, 1, 545),
        (548, N'Estándar', 15000.00, 3, 0, 2, '2027-04-13T12:00:00.000', '2027-04-13T12:00:00.000', 545, '2027-04-11T10:00:00.000', 1, 0.00, 15000.00, 1, 545),
        (548, N'Estándar', 15000.00, 3, 0, 1, '2027-05-14T16:00:00.000', '2027-05-14T16:00:00.000', 545, '2027-05-11T10:00:00.000', 1, 0.00, 15000.00, 1, 545),
        (548, N'Estándar', 15000.00, 3, 0, 2, '2027-06-12T11:00:00.000', '2027-06-12T11:00:00.000', 545, '2027-06-11T10:00:00.000', 1, 0.00, 15000.00, 1, 545),
        (549, N'Básico', 8000.00, 3, 0, 1, '2026-10-31T12:54:24.693', '2026-10-31T12:54:24.693', 546, '2026-10-31T07:54:24.693', 1, 0.00, 8000.00, 0, NULL),
        (549, N'Básico', 8000.00, 3, 0, 2, '2026-11-29T16:00:00.000', '2026-11-29T16:00:00.000', 546, '2026-11-27T10:00:00.000', 1, 0.00, 8000.00, 1, 546),
        (549, N'Básico', 8000.00, 3, 0, 0, '2026-12-28T16:00:00.000', '2026-12-28T16:00:00.000', 546, '2026-12-27T10:00:00.000', 1, 0.00, 8000.00, 1, 546),
        (549, N'Básico', 8000.00, 3, 0, 2, '2027-01-30T10:00:00.000', '2027-01-30T10:00:00.000', 546, '2027-01-27T10:00:00.000', 1, 0.00, 8000.00, 1, 546),
        (549, N'Básico', 8000.00, 3, 0, 0, '2027-02-26T11:00:00.000', '2027-02-26T11:00:00.000', 546, '2027-02-25T10:00:00.000', 1, 0.00, 8000.00, 1, 546),
        (549, N'Básico', 8000.00, 3, 0, 1, '2027-03-26T12:00:00.000', '2027-03-26T12:00:00.000', 546, '2027-03-25T10:00:00.000', 3, 10.00, 8800.00, 1, 546),
        (549, N'Básico', 8000.00, 3, 0, 2, '2027-04-26T11:00:00.000', '2027-04-26T11:00:00.000', 546, '2027-04-25T10:00:00.000', 1, 0.00, 8000.00, 1, 546),
        (549, N'Básico', 8000.00, 3, 0, 1, '2027-05-26T11:00:00.000', '2027-05-26T11:00:00.000', 546, '2027-05-25T10:00:00.000', 3, 10.00, 8800.00, 1, 546),
        (549, N'Básico', 8000.00, 3, 0, 1, '2027-06-28T16:00:00.000', '2027-06-28T16:00:00.000', 546, '2027-06-25T10:00:00.000', 1, 0.00, 8000.00, 1, 546),
        (550, N'Estándar', 15000.00, 3, 0, 1, '2026-11-11T07:00:34.743', '2026-11-11T07:00:34.743', 547, '2026-11-11T03:00:34.743', 3, 10.00, 16500.00, 0, NULL),
        (550, N'Estándar', 15000.00, 3, 0, 0, '2026-12-10T13:00:00.000', '2026-12-10T13:00:00.000', 547, '2026-12-08T10:00:00.000', 1, 0.00, 15000.00, 1, 547),
        (550, N'Estándar', 15000.00, 3, 0, 2, '2027-01-09T10:00:00.000', '2027-01-09T10:00:00.000', 547, '2027-01-08T10:00:00.000', 1, 0.00, 15000.00, 1, 547),
        (550, N'Estándar', 15000.00, 3, 0, 1, '2027-02-09T13:00:00.000', '2027-02-09T13:00:00.000', 547, '2027-02-08T10:00:00.000', 1, 0.00, 15000.00, 1, 547),
        (550, N'Estándar', 15000.00, 3, 0, 2, '2027-03-10T15:00:00.000', '2027-03-10T15:00:00.000', 547, '2027-03-08T10:00:00.000', 1, 0.00, 15000.00, 1, 547),
        (550, N'Estándar', 15000.00, 3, 0, 0, '2027-04-10T15:00:00.000', '2027-04-10T15:00:00.000', 547, '2027-04-08T10:00:00.000', 1, 0.00, 15000.00, 1, 547),
        (550, N'Estándar', 15000.00, 3, 0, 1, '2027-05-11T10:00:00.000', '2027-05-11T10:00:00.000', 547, '2027-05-08T10:00:00.000', 1, 0.00, 15000.00, 1, 547),
        (550, N'Estándar', 15000.00, 3, 0, 1, '2027-06-11T14:00:00.000', '2027-06-11T14:00:00.000', 547, '2027-06-08T10:00:00.000', 1, 0.00, 15000.00, 1, 547),
        (551, N'Premium', 25000.00, 3, 0, 2, '2026-10-22T00:28:47.783', '2026-10-22T00:28:47.783', 548, '2026-10-21T19:28:47.783', 1, 0.00, 25000.00, 0, NULL),
        (551, N'Premium', 25000.00, 3, 0, 0, '2026-11-21T14:00:00.000', '2026-11-21T14:00:00.000', 548, '2026-11-19T10:00:00.000', 1, 0.00, 25000.00, 1, 548),
        (551, N'Premium', 25000.00, 3, 0, 2, '2026-12-21T12:00:00.000', '2026-12-21T12:00:00.000', 548, '2026-12-19T10:00:00.000', 1, 0.00, 25000.00, 1, 548),
        (551, N'Premium', 25000.00, 3, 0, 1, '2027-01-20T13:00:00.000', '2027-01-20T13:00:00.000', 548, '2027-01-19T10:00:00.000', 1, 0.00, 25000.00, 1, 548),
        (551, N'Premium', 25000.00, 3, 0, 0, '2027-02-22T16:00:00.000', '2027-02-22T16:00:00.000', 548, '2027-02-19T10:00:00.000', 1, 0.00, 25000.00, 1, 548),
        (551, N'Premium', 25000.00, 3, 0, 1, '2027-03-21T14:00:00.000', '2027-03-21T14:00:00.000', 548, '2027-03-19T10:00:00.000', 1, 0.00, 25000.00, 1, 548),
        (551, N'Premium', 25000.00, 3, 0, 1, '2027-04-22T12:00:00.000', '2027-04-22T12:00:00.000', 548, '2027-04-19T10:00:00.000', 1, 0.00, 25000.00, 1, 548),
        (551, N'Premium', 25000.00, 3, 0, 2, '2027-05-20T14:00:00.000', '2027-05-20T14:00:00.000', 548, '2027-05-19T10:00:00.000', 1, 0.00, 25000.00, 1, 548),
        (551, N'Premium', 25000.00, 3, 0, 2, '2027-06-22T13:00:00.000', '2027-06-22T13:00:00.000', 548, '2027-06-19T10:00:00.000', 1, 0.00, 25000.00, 1, 548),
        (552, N'Premium', 25000.00, 3, 0, 0, '2026-11-01T06:20:05.187', '2026-11-01T06:20:05.187', 549, '2026-10-31T14:20:05.187', 1, 0.00, 25000.00, 0, NULL),
        (552, N'Premium', 25000.00, 3, 0, 1, '2026-11-29T09:00:00.000', '2026-11-29T09:00:00.000', 549, '2026-11-28T10:00:00.000', 1, 0.00, 25000.00, 1, 549),
        (552, N'Premium', 25000.00, 3, 0, 0, '2026-12-31T12:00:00.000', '2026-12-31T12:00:00.000', 549, '2026-12-29T10:00:00.000', 1, 0.00, 25000.00, 1, 549),
        (552, N'Premium', 25000.00, 3, 0, 0, '2027-01-31T10:00:00.000', '2027-01-31T10:00:00.000', 549, '2027-01-29T10:00:00.000', 1, 0.00, 25000.00, 1, 549),
        (552, N'Premium', 25000.00, 3, 0, 0, '2027-02-28T17:00:00.000', '2027-02-28T17:00:00.000', 549, '2027-02-26T10:00:00.000', 1, 0.00, 25000.00, 1, 549),
        (552, N'Premium', 25000.00, 3, 0, 2, '2027-03-30T17:00:00.000', '2027-03-30T17:00:00.000', 549, '2027-03-29T10:00:00.000', 1, 0.00, 25000.00, 1, 549),
        (552, N'Premium', 25000.00, 3, 0, 2, '2027-05-01T17:00:00.000', '2027-05-01T17:00:00.000', 549, '2027-04-28T10:00:00.000', 1, 0.00, 25000.00, 1, 549),
        (552, N'Premium', 25000.00, 3, 0, 2, '2027-05-30T15:00:00.000', '2027-05-30T15:00:00.000', 549, '2027-05-29T10:00:00.000', 1, 0.00, 25000.00, 1, 549),
        (553, N'Premium', 25000.00, 3, 0, 0, '2026-11-23T16:52:31.717', '2026-11-23T16:52:31.717', 550, '2026-11-23T10:52:31.717', 1, 0.00, 25000.00, 0, NULL),
        (553, N'Premium', 25000.00, 3, 0, 1, '2026-12-21T09:00:00.000', '2026-12-21T09:00:00.000', 550, '2026-12-20T10:00:00.000', 3, 10.00, 27500.00, 1, 550),
        (553, N'Premium', 25000.00, 3, 0, 2, '2027-01-23T09:00:00.000', '2027-01-23T09:00:00.000', 550, '2027-01-20T10:00:00.000', 1, 0.00, 25000.00, 1, 550),
        (553, N'Premium', 25000.00, 3, 0, 1, '2027-02-23T17:00:00.000', '2027-02-23T17:00:00.000', 550, '2027-02-20T10:00:00.000', 1, 0.00, 25000.00, 1, 550),
        (553, N'Premium', 25000.00, 3, 0, 0, '2027-03-22T14:00:00.000', '2027-03-22T14:00:00.000', 550, '2027-03-20T10:00:00.000', 1, 0.00, 25000.00, 1, 550),
        (553, N'Premium', 25000.00, 3, 0, 1, '2027-04-21T10:00:00.000', '2027-04-21T10:00:00.000', 550, '2027-04-20T10:00:00.000', 3, 10.00, 27500.00, 1, 550),
        (553, N'Premium', 25000.00, 3, 0, 0, '2027-05-22T16:00:00.000', '2027-05-22T16:00:00.000', 550, '2027-05-20T10:00:00.000', 1, 0.00, 25000.00, 1, 550),
        (553, N'Premium', 25000.00, 3, 0, 0, '2027-06-22T13:00:00.000', '2027-06-22T13:00:00.000', 550, '2027-06-20T10:00:00.000', 1, 0.00, 25000.00, 1, 550),
        (554, N'Básico', 8000.00, 3, 0, 2, '2026-10-29T13:16:54.343', '2026-10-29T13:16:54.343', 551, '2026-10-29T00:16:54.343', 1, 0.00, 8000.00, 0, NULL),
        (554, N'Básico', 8000.00, 3, 0, 2, '2026-11-29T13:00:00.000', '2026-11-29T13:00:00.000', 551, '2026-11-26T10:00:00.000', 1, 0.00, 8000.00, 1, 551),
        (554, N'Básico', 8000.00, 3, 0, 2, '2026-12-27T11:00:00.000', '2026-12-27T11:00:00.000', 551, '2026-12-26T10:00:00.000', 1, 0.00, 8000.00, 1, 551),
        (554, N'Básico', 8000.00, 3, 0, 2, '2027-01-27T13:00:00.000', '2027-01-27T13:00:00.000', 551, '2027-01-26T10:00:00.000', 1, 0.00, 8000.00, 1, 551),
        (554, N'Básico', 8000.00, 3, 0, 0, '2027-02-28T16:00:00.000', '2027-02-28T16:00:00.000', 551, '2027-02-25T10:00:00.000', 1, 0.00, 8000.00, 1, 551),
        (554, N'Básico', 8000.00, 3, 0, 1, '2027-03-28T09:00:00.000', '2027-03-28T09:00:00.000', 551, '2027-03-25T10:00:00.000', 3, 10.00, 8800.00, 1, 551),
        (554, N'Básico', 8000.00, 3, 0, 0, '2027-04-28T16:00:00.000', '2027-04-28T16:00:00.000', 551, '2027-04-25T10:00:00.000', 1, 0.00, 8000.00, 1, 551),
        (554, N'Básico', 8000.00, 3, 0, 2, '2027-05-28T11:00:00.000', '2027-05-28T11:00:00.000', 551, '2027-05-25T10:00:00.000', 1, 0.00, 8000.00, 1, 551),
        (554, N'Básico', 8000.00, 3, 0, 1, '2027-06-28T15:00:00.000', '2027-06-28T15:00:00.000', 551, '2027-06-25T10:00:00.000', 1, 0.00, 8000.00, 1, 551),
        (554, N'Básico', 8000.00, 3, 0, 0, '2027-07-27T13:00:00.000', '2027-07-27T13:00:00.000', 551, '2027-07-25T10:00:00.000', 1, 0.00, 8000.00, 1, 551),
        (555, N'Básico', 8000.00, 3, 0, 1, '2026-11-08T03:30:44.437', '2026-11-08T03:30:44.437', 552, '2026-11-08T00:30:44.437', 1, 0.00, 8000.00, 0, NULL),
        (555, N'Básico', 8000.00, 3, 0, 2, '2026-12-07T12:00:00.000', '2026-12-07T12:00:00.000', 552, '2026-12-05T10:00:00.000', 1, 0.00, 8000.00, 1, 552),
        (555, N'Básico', 8000.00, 3, 0, 0, '2027-01-07T11:00:00.000', '2027-01-07T11:00:00.000', 552, '2027-01-05T10:00:00.000', 1, 0.00, 8000.00, 1, 552),
        (555, N'Básico', 8000.00, 3, 0, 2, '2027-02-08T09:00:00.000', '2027-02-08T09:00:00.000', 552, '2027-02-05T10:00:00.000', 1, 0.00, 8000.00, 1, 552),
        (555, N'Básico', 8000.00, 3, 0, 1, '2027-03-08T11:00:00.000', '2027-03-08T11:00:00.000', 552, '2027-03-05T10:00:00.000', 3, 10.00, 8800.00, 1, 552),
        (555, N'Básico', 8000.00, 3, 0, 1, '2027-04-07T10:00:00.000', '2027-04-07T10:00:00.000', 552, '2027-04-05T10:00:00.000', 1, 0.00, 8000.00, 1, 552),
        (555, N'Básico', 8000.00, 3, 0, 1, '2027-05-06T13:00:00.000', '2027-05-06T13:00:00.000', 552, '2027-05-05T10:00:00.000', 3, 10.00, 8800.00, 1, 552),
        (555, N'Básico', 8000.00, 3, 0, 0, '2027-06-08T14:00:00.000', '2027-06-08T14:00:00.000', 552, '2027-06-05T10:00:00.000', 1, 0.00, 8000.00, 1, 552),
        (556, N'Premium', 25000.00, 3, 0, 0, '2026-11-10T22:32:07.187', '2026-11-10T22:32:07.187', 553, '2026-11-10T14:32:07.187', 1, 0.00, 25000.00, 0, NULL),
        (556, N'Premium', 25000.00, 3, 0, 0, '2026-12-09T15:00:00.000', '2026-12-09T15:00:00.000', 553, '2026-12-07T10:00:00.000', 1, 0.00, 25000.00, 1, 553),
        (556, N'Premium', 25000.00, 3, 0, 2, '2027-01-09T13:00:00.000', '2027-01-09T13:00:00.000', 553, '2027-01-07T10:00:00.000', 1, 0.00, 25000.00, 1, 553),
        (556, N'Premium', 25000.00, 3, 0, 1, '2027-02-08T12:00:00.000', '2027-02-08T12:00:00.000', 553, '2027-02-07T10:00:00.000', 1, 0.00, 25000.00, 1, 553),
        (556, N'Premium', 25000.00, 3, 0, 2, '2027-03-10T09:00:00.000', '2027-03-10T09:00:00.000', 553, '2027-03-07T10:00:00.000', 1, 0.00, 25000.00, 1, 553),
        (556, N'Premium', 25000.00, 3, 0, 2, '2027-04-08T14:00:00.000', '2027-04-08T14:00:00.000', 553, '2027-04-07T10:00:00.000', 1, 0.00, 25000.00, 1, 553),
        (556, N'Premium', 25000.00, 3, 0, 2, '2027-05-09T10:00:00.000', '2027-05-09T10:00:00.000', 553, '2027-05-07T10:00:00.000', 1, 0.00, 25000.00, 1, 553),
        (556, N'Premium', 25000.00, 3, 0, 2, '2027-06-09T12:00:00.000', '2027-06-09T12:00:00.000', 553, '2027-06-07T10:00:00.000', 1, 0.00, 25000.00, 1, 553),
        (557, N'Premium', 25000.00, 3, 0, 2, '2026-11-14T16:45:15.473', '2026-11-14T16:45:15.473', 554, '2026-11-14T09:45:15.473', 1, 0.00, 25000.00, 0, NULL),
        (557, N'Premium', 25000.00, 3, 0, 1, '2026-12-14T11:00:00.000', '2026-12-14T11:00:00.000', 554, '2026-12-11T10:00:00.000', 1, 0.00, 25000.00, 1, 554),
        (557, N'Premium', 25000.00, 3, 0, 2, '2027-01-13T09:00:00.000', '2027-01-13T09:00:00.000', 554, '2027-01-11T10:00:00.000', 1, 0.00, 25000.00, 1, 554),
        (557, N'Premium', 25000.00, 3, 0, 2, '2027-02-12T17:00:00.000', '2027-02-12T17:00:00.000', 554, '2027-02-11T10:00:00.000', 1, 0.00, 25000.00, 1, 554),
        (557, N'Premium', 25000.00, 3, 0, 2, '2027-03-12T12:00:00.000', '2027-03-12T12:00:00.000', 554, '2027-03-11T10:00:00.000', 1, 0.00, 25000.00, 1, 554),
        (557, N'Premium', 25000.00, 3, 0, 1, '2027-04-13T14:00:00.000', '2027-04-13T14:00:00.000', 554, '2027-04-11T10:00:00.000', 1, 0.00, 25000.00, 1, 554),
        (557, N'Premium', 25000.00, 3, 0, 1, '2027-05-12T16:00:00.000', '2027-05-12T16:00:00.000', 554, '2027-05-11T10:00:00.000', 3, 10.00, 27500.00, 1, 554),
        (557, N'Premium', 25000.00, 3, 0, 1, '2027-06-13T16:00:00.000', '2027-06-13T16:00:00.000', 554, '2027-06-11T10:00:00.000', 3, 10.00, 27500.00, 1, 554),
        (558, N'Básico', 8000.00, 3, 0, 2, '2026-11-08T02:57:10.073', '2026-11-08T02:57:10.073', 555, '2026-11-07T22:57:10.073', 1, 0.00, 8000.00, 0, NULL),
        (558, N'Básico', 8000.00, 3, 0, 2, '2026-12-07T13:00:00.000', '2026-12-07T13:00:00.000', 555, '2026-12-05T10:00:00.000', 1, 0.00, 8000.00, 1, 555),
        (558, N'Básico', 8000.00, 3, 0, 1, '2027-01-06T13:00:00.000', '2027-01-06T13:00:00.000', 555, '2027-01-05T10:00:00.000', 3, 10.00, 8800.00, 1, 555),
        (558, N'Básico', 8000.00, 3, 0, 0, '2027-02-08T11:00:00.000', '2027-02-08T11:00:00.000', 555, '2027-02-05T10:00:00.000', 1, 0.00, 8000.00, 1, 555),
        (558, N'Básico', 8000.00, 3, 0, 1, '2027-03-06T09:00:00.000', '2027-03-06T09:00:00.000', 555, '2027-03-05T10:00:00.000', 1, 0.00, 8000.00, 1, 555),
        (558, N'Básico', 8000.00, 3, 0, 2, '2027-04-08T09:00:00.000', '2027-04-08T09:00:00.000', 555, '2027-04-05T10:00:00.000', 1, 0.00, 8000.00, 1, 555),
        (558, N'Básico', 8000.00, 3, 0, 0, '2027-05-08T11:00:00.000', '2027-05-08T11:00:00.000', 555, '2027-05-05T10:00:00.000', 1, 0.00, 8000.00, 1, 555),
        (558, N'Básico', 8000.00, 3, 0, 0, '2027-06-08T14:00:00.000', '2027-06-08T14:00:00.000', 555, '2027-06-05T10:00:00.000', 1, 0.00, 8000.00, 1, 555),
        (559, N'Estándar', 15000.00, 3, 0, 1, '2026-11-10T05:42:28.597', '2026-11-10T05:42:28.597', 556, '2026-11-09T13:42:28.597', 3, 10.00, 16500.00, 0, NULL),
        (559, N'Estándar', 15000.00, 3, 0, 2, '2026-12-08T14:00:00.000', '2026-12-08T14:00:00.000', 556, '2026-12-07T10:00:00.000', 1, 0.00, 15000.00, 1, 556),
        (559, N'Estándar', 15000.00, 3, 0, 2, '2027-01-09T09:00:00.000', '2027-01-09T09:00:00.000', 556, '2027-01-07T10:00:00.000', 1, 0.00, 15000.00, 1, 556),
        (559, N'Estándar', 15000.00, 3, 0, 1, '2027-02-10T11:00:00.000', '2027-02-10T11:00:00.000', 556, '2027-02-07T10:00:00.000', 3, 10.00, 16500.00, 1, 556),
        (559, N'Estándar', 15000.00, 3, 0, 0, '2027-03-10T09:00:00.000', '2027-03-10T09:00:00.000', 556, '2027-03-07T10:00:00.000', 1, 0.00, 15000.00, 1, 556),
        (559, N'Estándar', 15000.00, 3, 0, 0, '2027-04-08T13:00:00.000', '2027-04-08T13:00:00.000', 556, '2027-04-07T10:00:00.000', 1, 0.00, 15000.00, 1, 556),
        (559, N'Estándar', 15000.00, 3, 0, 0, '2027-05-09T10:00:00.000', '2027-05-09T10:00:00.000', 556, '2027-05-07T10:00:00.000', 1, 0.00, 15000.00, 1, 556),
        (559, N'Estándar', 15000.00, 3, 0, 2, '2027-06-08T11:00:00.000', '2027-06-08T11:00:00.000', 556, '2027-06-07T10:00:00.000', 1, 0.00, 15000.00, 1, 556),
        (560, N'Básico', 8000.00, 3, 0, 0, '2026-11-08T19:56:26.283', '2026-11-08T19:56:26.283', 557, '2026-11-08T17:56:26.283', 1, 0.00, 8000.00, 0, NULL),
        (560, N'Básico', 8000.00, 3, 0, 2, '2026-12-06T12:00:00.000', '2026-12-06T12:00:00.000', 557, '2026-12-05T10:00:00.000', 1, 0.00, 8000.00, 1, 557),
        (560, N'Básico', 8000.00, 3, 0, 2, '2027-01-06T15:00:00.000', '2027-01-06T15:00:00.000', 557, '2027-01-05T10:00:00.000', 1, 0.00, 8000.00, 1, 557),
        (560, N'Básico', 8000.00, 3, 0, 1, '2027-02-08T17:00:00.000', '2027-02-08T17:00:00.000', 557, '2027-02-05T10:00:00.000', 1, 0.00, 8000.00, 1, 557),
        (560, N'Básico', 8000.00, 3, 0, 1, '2027-03-07T15:00:00.000', '2027-03-07T15:00:00.000', 557, '2027-03-05T10:00:00.000', 1, 0.00, 8000.00, 1, 557),
        (560, N'Básico', 8000.00, 3, 0, 2, '2027-04-08T16:00:00.000', '2027-04-08T16:00:00.000', 557, '2027-04-05T10:00:00.000', 1, 0.00, 8000.00, 1, 557),
        (560, N'Básico', 8000.00, 3, 0, 2, '2027-05-08T11:00:00.000', '2027-05-08T11:00:00.000', 557, '2027-05-05T10:00:00.000', 1, 0.00, 8000.00, 1, 557),
        (560, N'Básico', 8000.00, 3, 0, 2, '2027-06-06T17:00:00.000', '2027-06-06T17:00:00.000', 557, '2027-06-05T10:00:00.000', 1, 0.00, 8000.00, 1, 557),
        (561, N'Básico', 8000.00, 3, 0, 2, '2026-11-25T17:58:33.270', '2026-11-25T17:58:33.270', 558, '2026-11-25T10:58:33.270', 1, 0.00, 8000.00, 0, NULL),
        (561, N'Básico', 8000.00, 3, 0, 0, '2026-12-23T10:00:00.000', '2026-12-23T10:00:00.000', 558, '2026-12-22T10:00:00.000', 1, 0.00, 8000.00, 1, 558),
        (561, N'Básico', 8000.00, 3, 0, 2, '2027-01-23T13:00:00.000', '2027-01-23T13:00:00.000', 558, '2027-01-22T10:00:00.000', 1, 0.00, 8000.00, 1, 558),
        (561, N'Básico', 8000.00, 3, 0, 1, '2027-02-23T13:00:00.000', '2027-02-23T13:00:00.000', 558, '2027-02-22T10:00:00.000', 1, 0.00, 8000.00, 1, 558),
        (561, N'Básico', 8000.00, 3, 0, 0, '2027-03-24T10:00:00.000', '2027-03-24T10:00:00.000', 558, '2027-03-22T10:00:00.000', 1, 0.00, 8000.00, 1, 558),
        (561, N'Básico', 8000.00, 3, 0, 0, '2027-04-24T15:00:00.000', '2027-04-24T15:00:00.000', 558, '2027-04-22T10:00:00.000', 1, 0.00, 8000.00, 1, 558),
        (561, N'Básico', 8000.00, 3, 0, 2, '2027-05-25T14:00:00.000', '2027-05-25T14:00:00.000', 558, '2027-05-22T10:00:00.000', 1, 0.00, 8000.00, 1, 558),
        (561, N'Básico', 8000.00, 3, 0, 1, '2027-06-25T16:00:00.000', '2027-06-25T16:00:00.000', 558, '2027-06-22T10:00:00.000', 1, 0.00, 8000.00, 1, 558),
        (562, N'Estándar', 15000.00, 3, 0, 0, '2026-11-22T18:56:12.913', '2026-11-22T18:56:12.913', 559, '2026-11-22T00:56:12.913', 1, 0.00, 15000.00, 0, NULL),
        (562, N'Estándar', 15000.00, 3, 0, 1, '2026-12-22T09:00:00.000', '2026-12-22T09:00:00.000', 559, '2026-12-19T10:00:00.000', 3, 10.00, 16500.00, 1, 559),
        (562, N'Estándar', 15000.00, 3, 0, 1, '2027-01-21T17:00:00.000', '2027-01-21T17:00:00.000', 559, '2027-01-19T10:00:00.000', 3, 10.00, 16500.00, 1, 559),
        (562, N'Estándar', 15000.00, 3, 0, 1, '2027-02-22T16:00:00.000', '2027-02-22T16:00:00.000', 559, '2027-02-19T10:00:00.000', 3, 10.00, 16500.00, 1, 559),
        (562, N'Estándar', 15000.00, 3, 0, 2, '2027-03-22T09:00:00.000', '2027-03-22T09:00:00.000', 559, '2027-03-19T10:00:00.000', 1, 0.00, 15000.00, 1, 559),
        (562, N'Estándar', 15000.00, 3, 0, 0, '2027-04-20T10:00:00.000', '2027-04-20T10:00:00.000', 559, '2027-04-19T10:00:00.000', 1, 0.00, 15000.00, 1, 559),
        (562, N'Estándar', 15000.00, 3, 0, 1, '2027-05-22T14:00:00.000', '2027-05-22T14:00:00.000', 559, '2027-05-19T10:00:00.000', 1, 0.00, 15000.00, 1, 559),
        (562, N'Estándar', 15000.00, 3, 0, 2, '2027-06-20T13:00:00.000', '2027-06-20T13:00:00.000', 559, '2027-06-19T10:00:00.000', 1, 0.00, 15000.00, 1, 559),
        (563, N'Estándar', 15000.00, 3, 0, 1, '2026-11-04T01:36:37.907', '2026-11-04T01:36:37.907', 560, '2026-11-03T10:36:37.907', 3, 10.00, 16500.00, 0, NULL),
        (563, N'Estándar', 15000.00, 3, 0, 1, '2026-12-02T17:00:00.000', '2026-12-02T17:00:00.000', 560, '2026-12-01T10:00:00.000', 1, 0.00, 15000.00, 1, 560),
        (563, N'Estándar', 15000.00, 3, 0, 1, '2027-01-04T14:00:00.000', '2027-01-04T14:00:00.000', 560, '2027-01-01T10:00:00.000', 1, 0.00, 15000.00, 1, 560),
        (563, N'Estándar', 15000.00, 3, 0, 2, '2027-02-04T12:00:00.000', '2027-02-04T12:00:00.000', 560, '2027-02-01T10:00:00.000', 1, 0.00, 15000.00, 1, 560),
        (563, N'Estándar', 15000.00, 3, 0, 2, '2027-03-02T11:00:00.000', '2027-03-02T11:00:00.000', 560, '2027-03-01T10:00:00.000', 1, 0.00, 15000.00, 1, 560),
        (563, N'Estándar', 15000.00, 3, 0, 0, '2027-04-02T15:00:00.000', '2027-04-02T15:00:00.000', 560, '2027-04-01T10:00:00.000', 1, 0.00, 15000.00, 1, 560),
        (563, N'Estándar', 15000.00, 3, 0, 1, '2027-05-02T17:00:00.000', '2027-05-02T17:00:00.000', 560, '2027-05-01T10:00:00.000', 3, 10.00, 16500.00, 1, 560),
        (563, N'Estándar', 15000.00, 3, 0, 0, '2027-06-03T14:00:00.000', '2027-06-03T14:00:00.000', 560, '2027-06-01T10:00:00.000', 1, 0.00, 15000.00, 1, 560),
        (564, N'Estándar', 15000.00, 3, 0, 1, '2026-10-31T08:36:08.620', '2026-10-31T08:36:08.620', 561, '2026-10-31T00:36:08.620', 1, 0.00, 15000.00, 0, NULL),
        (564, N'Estándar', 15000.00, 3, 0, 0, '2026-11-29T11:00:00.000', '2026-11-29T11:00:00.000', 561, '2026-11-27T10:00:00.000', 1, 0.00, 15000.00, 1, 561),
        (564, N'Estándar', 15000.00, 3, 0, 1, '2026-12-30T14:00:00.000', '2026-12-30T14:00:00.000', 561, '2026-12-27T10:00:00.000', 3, 10.00, 16500.00, 1, 561),
        (564, N'Estándar', 15000.00, 3, 0, 1, '2027-01-29T12:00:00.000', '2027-01-29T12:00:00.000', 561, '2027-01-27T10:00:00.000', 1, 0.00, 15000.00, 1, 561),
        (564, N'Estándar', 15000.00, 3, 0, 1, '2027-02-26T14:00:00.000', '2027-02-26T14:00:00.000', 561, '2027-02-25T10:00:00.000', 3, 10.00, 16500.00, 1, 561),
        (564, N'Estándar', 15000.00, 3, 0, 0, '2027-03-27T15:00:00.000', '2027-03-27T15:00:00.000', 561, '2027-03-25T10:00:00.000', 1, 0.00, 15000.00, 1, 561),
        (564, N'Estándar', 15000.00, 3, 0, 2, '2027-04-27T11:00:00.000', '2027-04-27T11:00:00.000', 561, '2027-04-25T10:00:00.000', 1, 0.00, 15000.00, 1, 561),
        (564, N'Estándar', 15000.00, 3, 0, 1, '2027-05-26T17:00:00.000', '2027-05-26T17:00:00.000', 561, '2027-05-25T10:00:00.000', 1, 0.00, 15000.00, 1, 561),
        (564, N'Estándar', 15000.00, 3, 0, 0, '2027-06-26T16:00:00.000', '2027-06-26T16:00:00.000', 561, '2027-06-25T10:00:00.000', 1, 0.00, 15000.00, 1, 561),
        (565, N'Premium', 25000.00, 3, 0, 0, '2026-11-02T04:40:07.807', '2026-11-02T04:40:07.807', 562, '2026-11-01T20:40:07.807', 1, 0.00, 25000.00, 0, NULL),
        (565, N'Premium', 25000.00, 3, 0, 2, '2026-12-02T10:00:00.000', '2026-12-02T10:00:00.000', 562, '2026-11-29T10:00:00.000', 1, 0.00, 25000.00, 1, 562),
        (565, N'Premium', 25000.00, 3, 0, 1, '2027-01-02T09:00:00.000', '2027-01-02T09:00:00.000', 562, '2026-12-30T10:00:00.000', 3, 10.00, 27500.00, 1, 562),
        (565, N'Premium', 25000.00, 3, 0, 0, '2027-02-02T12:00:00.000', '2027-02-02T12:00:00.000', 562, '2027-01-30T10:00:00.000', 1, 0.00, 25000.00, 1, 562),
        (565, N'Premium', 25000.00, 3, 0, 1, '2027-03-02T12:00:00.000', '2027-03-02T12:00:00.000', 562, '2027-02-27T10:00:00.000', 3, 10.00, 27500.00, 1, 562),
        (565, N'Premium', 25000.00, 3, 0, 0, '2027-04-02T09:00:00.000', '2027-04-02T09:00:00.000', 562, '2027-03-30T10:00:00.000', 1, 0.00, 25000.00, 1, 562),
        (565, N'Premium', 25000.00, 3, 0, 0, '2027-04-30T09:00:00.000', '2027-04-30T09:00:00.000', 562, '2027-04-29T10:00:00.000', 1, 0.00, 25000.00, 1, 562),
        (565, N'Premium', 25000.00, 3, 0, 2, '2027-05-31T09:00:00.000', '2027-05-31T09:00:00.000', 562, '2027-05-30T10:00:00.000', 1, 0.00, 25000.00, 1, 562),
        (566, N'Estándar', 15000.00, 3, 0, 2, '2026-10-26T21:32:16.637', '2026-10-26T21:32:16.637', 563, '2026-10-26T19:32:16.637', 1, 0.00, 15000.00, 0, NULL),
        (566, N'Estándar', 15000.00, 3, 0, 1, '2026-11-25T11:00:00.000', '2026-11-25T11:00:00.000', 563, '2026-11-23T10:00:00.000', 3, 10.00, 16500.00, 1, 563),
        (566, N'Estándar', 15000.00, 3, 0, 2, '2026-12-24T15:00:00.000', '2026-12-24T15:00:00.000', 563, '2026-12-23T10:00:00.000', 1, 0.00, 15000.00, 1, 563),
        (566, N'Estándar', 15000.00, 3, 0, 1, '2027-01-24T09:00:00.000', '2027-01-24T09:00:00.000', 563, '2027-01-23T10:00:00.000', 1, 0.00, 15000.00, 1, 563),
        (566, N'Estándar', 15000.00, 3, 0, 1, '2027-02-26T13:00:00.000', '2027-02-26T13:00:00.000', 563, '2027-02-23T10:00:00.000', 1, 0.00, 15000.00, 1, 563),
        (566, N'Estándar', 15000.00, 3, 0, 2, '2027-03-26T13:00:00.000', '2027-03-26T13:00:00.000', 563, '2027-03-23T10:00:00.000', 1, 0.00, 15000.00, 1, 563),
        (566, N'Estándar', 15000.00, 3, 0, 1, '2027-04-25T10:00:00.000', '2027-04-25T10:00:00.000', 563, '2027-04-23T10:00:00.000', 3, 10.00, 16500.00, 1, 563),
        (566, N'Estándar', 15000.00, 3, 0, 2, '2027-05-24T11:00:00.000', '2027-05-24T11:00:00.000', 563, '2027-05-23T10:00:00.000', 1, 0.00, 15000.00, 1, 563),
        (566, N'Estándar', 15000.00, 3, 0, 0, '2027-06-25T16:00:00.000', '2027-06-25T16:00:00.000', 563, '2027-06-23T10:00:00.000', 1, 0.00, 15000.00, 1, 563),
        (567, N'Estándar', 15000.00, 3, 0, 1, '2026-11-12T00:22:33.537', '2026-11-12T00:22:33.537', 564, '2026-11-11T19:22:33.537', 3, 10.00, 16500.00, 0, NULL),
        (567, N'Estándar', 15000.00, 3, 0, 1, '2026-12-11T15:00:00.000', '2026-12-11T15:00:00.000', 564, '2026-12-09T10:00:00.000', 1, 0.00, 15000.00, 1, 564),
        (567, N'Estándar', 15000.00, 3, 0, 2, '2027-01-12T14:00:00.000', '2027-01-12T14:00:00.000', 564, '2027-01-09T10:00:00.000', 1, 0.00, 15000.00, 1, 564),
        (567, N'Estándar', 15000.00, 3, 0, 0, '2027-02-11T12:00:00.000', '2027-02-11T12:00:00.000', 564, '2027-02-09T10:00:00.000', 1, 0.00, 15000.00, 1, 564),
        (567, N'Estándar', 15000.00, 3, 0, 2, '2027-03-11T13:00:00.000', '2027-03-11T13:00:00.000', 564, '2027-03-09T10:00:00.000', 1, 0.00, 15000.00, 1, 564),
        (567, N'Estándar', 15000.00, 3, 0, 2, '2027-04-12T17:00:00.000', '2027-04-12T17:00:00.000', 564, '2027-04-09T10:00:00.000', 1, 0.00, 15000.00, 1, 564),
        (567, N'Estándar', 15000.00, 3, 0, 2, '2027-05-11T12:00:00.000', '2027-05-11T12:00:00.000', 564, '2027-05-09T10:00:00.000', 1, 0.00, 15000.00, 1, 564),
        (567, N'Estándar', 15000.00, 3, 0, 1, '2027-06-11T09:00:00.000', '2027-06-11T09:00:00.000', 564, '2027-06-09T10:00:00.000', 1, 0.00, 15000.00, 1, 564),
        (568, N'Estándar', 15000.00, 3, 0, 0, '2026-11-09T02:32:23.730', '2026-11-09T02:32:23.730', 565, '2026-11-08T20:32:23.730', 1, 0.00, 15000.00, 0, NULL),
        (568, N'Estándar', 15000.00, 3, 0, 1, '2026-12-08T11:00:00.000', '2026-12-08T11:00:00.000', 565, '2026-12-06T10:00:00.000', 3, 10.00, 16500.00, 1, 565),
        (568, N'Estándar', 15000.00, 3, 0, 2, '2027-01-07T16:00:00.000', '2027-01-07T16:00:00.000', 565, '2027-01-06T10:00:00.000', 1, 0.00, 15000.00, 1, 565),
        (568, N'Estándar', 15000.00, 3, 0, 1, '2027-02-08T11:00:00.000', '2027-02-08T11:00:00.000', 565, '2027-02-06T10:00:00.000', 1, 0.00, 15000.00, 1, 565),
        (568, N'Estándar', 15000.00, 3, 0, 1, '2027-03-09T17:00:00.000', '2027-03-09T17:00:00.000', 565, '2027-03-06T10:00:00.000', 1, 0.00, 15000.00, 1, 565),
        (568, N'Estándar', 15000.00, 3, 0, 0, '2027-04-07T12:00:00.000', '2027-04-07T12:00:00.000', 565, '2027-04-06T10:00:00.000', 1, 0.00, 15000.00, 1, 565),
        (568, N'Estándar', 15000.00, 3, 0, 2, '2027-05-07T17:00:00.000', '2027-05-07T17:00:00.000', 565, '2027-05-06T10:00:00.000', 1, 0.00, 15000.00, 1, 565),
        (568, N'Estándar', 15000.00, 3, 0, 2, '2027-06-07T17:00:00.000', '2027-06-07T17:00:00.000', 565, '2027-06-06T10:00:00.000', 1, 0.00, 15000.00, 1, 565),
        (569, N'Premium', 25000.00, 3, 0, 1, '2026-10-21T15:51:59.873', '2026-10-21T15:51:59.873', 566, '2026-10-21T01:51:59.873', 1, 0.00, 25000.00, 0, NULL),
        (569, N'Premium', 25000.00, 3, 0, 2, '2026-11-21T09:00:00.000', '2026-11-21T09:00:00.000', 566, '2026-11-18T10:00:00.000', 1, 0.00, 25000.00, 1, 566),
        (569, N'Premium', 25000.00, 3, 0, 0, '2026-12-19T16:00:00.000', '2026-12-19T16:00:00.000', 566, '2026-12-18T10:00:00.000', 1, 0.00, 25000.00, 1, 566),
        (569, N'Premium', 25000.00, 3, 0, 0, '2027-01-21T12:00:00.000', '2027-01-21T12:00:00.000', 566, '2027-01-18T10:00:00.000', 1, 0.00, 25000.00, 1, 566),
        (569, N'Premium', 25000.00, 3, 0, 1, '2027-02-21T10:00:00.000', '2027-02-21T10:00:00.000', 566, '2027-02-18T10:00:00.000', 3, 10.00, 27500.00, 1, 566),
        (569, N'Premium', 25000.00, 3, 0, 2, '2027-03-20T16:00:00.000', '2027-03-20T16:00:00.000', 566, '2027-03-18T10:00:00.000', 1, 0.00, 25000.00, 1, 566),
        (569, N'Premium', 25000.00, 3, 0, 1, '2027-04-19T13:00:00.000', '2027-04-19T13:00:00.000', 566, '2027-04-18T10:00:00.000', 1, 0.00, 25000.00, 1, 566),
        (569, N'Premium', 25000.00, 3, 0, 1, '2027-05-19T12:00:00.000', '2027-05-19T12:00:00.000', 566, '2027-05-18T10:00:00.000', 1, 0.00, 25000.00, 1, 566),
        (569, N'Premium', 25000.00, 3, 0, 0, '2027-06-20T17:00:00.000', '2027-06-20T17:00:00.000', 566, '2027-06-18T10:00:00.000', 1, 0.00, 25000.00, 1, 566),
        (570, N'Premium', 25000.00, 3, 0, 2, '2026-11-24T02:29:20.730', '2026-11-24T02:29:20.730', 567, '2026-11-23T15:29:20.730', 1, 0.00, 25000.00, 0, NULL),
        (570, N'Premium', 25000.00, 3, 0, 1, '2026-12-24T14:00:00.000', '2026-12-24T14:00:00.000', 567, '2026-12-21T10:00:00.000', 1, 0.00, 25000.00, 1, 567),
        (570, N'Premium', 25000.00, 3, 0, 1, '2027-01-22T13:00:00.000', '2027-01-22T13:00:00.000', 567, '2027-01-21T10:00:00.000', 3, 10.00, 27500.00, 1, 567),
        (570, N'Premium', 25000.00, 3, 0, 0, '2027-02-23T14:00:00.000', '2027-02-23T14:00:00.000', 567, '2027-02-21T10:00:00.000', 1, 0.00, 25000.00, 1, 567),
        (570, N'Premium', 25000.00, 3, 0, 0, '2027-03-22T10:00:00.000', '2027-03-22T10:00:00.000', 567, '2027-03-21T10:00:00.000', 1, 0.00, 25000.00, 1, 567),
        (570, N'Premium', 25000.00, 3, 0, 1, '2027-04-23T10:00:00.000', '2027-04-23T10:00:00.000', 567, '2027-04-21T10:00:00.000', 1, 0.00, 25000.00, 1, 567),
        (570, N'Premium', 25000.00, 3, 0, 0, '2027-05-24T16:00:00.000', '2027-05-24T16:00:00.000', 567, '2027-05-21T10:00:00.000', 1, 0.00, 25000.00, 1, 567),
        (570, N'Premium', 25000.00, 3, 0, 0, '2027-06-24T12:00:00.000', '2027-06-24T12:00:00.000', 567, '2027-06-21T10:00:00.000', 1, 0.00, 25000.00, 1, 567),
        (571, N'Básico', 8000.00, 3, 0, 0, '2026-11-20T23:11:04.107', '2026-11-20T23:11:04.107', 568, '2026-11-20T07:11:04.107', 1, 0.00, 8000.00, 0, NULL),
        (571, N'Básico', 8000.00, 3, 0, 0, '2026-12-18T12:00:00.000', '2026-12-18T12:00:00.000', 568, '2026-12-17T10:00:00.000', 1, 0.00, 8000.00, 1, 568),
        (571, N'Básico', 8000.00, 3, 0, 2, '2027-01-19T17:00:00.000', '2027-01-19T17:00:00.000', 568, '2027-01-17T10:00:00.000', 1, 0.00, 8000.00, 1, 568),
        (571, N'Básico', 8000.00, 3, 0, 2, '2027-02-18T13:00:00.000', '2027-02-18T13:00:00.000', 568, '2027-02-17T10:00:00.000', 1, 0.00, 8000.00, 1, 568),
        (571, N'Básico', 8000.00, 3, 0, 2, '2027-03-18T14:00:00.000', '2027-03-18T14:00:00.000', 568, '2027-03-17T10:00:00.000', 1, 0.00, 8000.00, 1, 568),
        (571, N'Básico', 8000.00, 3, 0, 0, '2027-04-19T10:00:00.000', '2027-04-19T10:00:00.000', 568, '2027-04-17T10:00:00.000', 1, 0.00, 8000.00, 1, 568),
        (571, N'Básico', 8000.00, 3, 0, 2, '2027-05-19T12:00:00.000', '2027-05-19T12:00:00.000', 568, '2027-05-17T10:00:00.000', 1, 0.00, 8000.00, 1, 568),
        (571, N'Básico', 8000.00, 3, 0, 1, '2027-06-19T16:00:00.000', '2027-06-19T16:00:00.000', 568, '2027-06-17T10:00:00.000', 3, 10.00, 8800.00, 1, 568),
        (572, N'Básico', 8000.00, 3, 0, 1, '2026-10-13T07:21:18.687', '2026-10-13T07:21:18.687', 569, '2026-10-13T02:21:18.687', 1, 0.00, 8000.00, 0, NULL),
        (572, N'Básico', 8000.00, 0, 0, NULL, NULL, NULL, NULL, '2026-11-11T11:00:00.000', NULL, NULL, NULL, 1, 569),
        (573, N'Estándar', 15000.00, 3, 0, 2, '2026-10-06T15:59:14.350', '2026-10-06T15:59:14.350', 570, '2026-10-06T09:59:14.350', 1, 0.00, 15000.00, 0, NULL),
        (573, N'Estándar', 15000.00, 0, 1, NULL, NULL, NULL, NULL, '2026-11-04T11:00:00.000', NULL, NULL, NULL, 1, 570),
        (574, N'Estándar', 15000.00, 3, 0, 2, '2026-10-09T17:21:59.730', '2026-10-09T17:21:59.730', 571, '2026-10-09T03:21:59.730', 1, 0.00, 15000.00, 0, NULL),
        (574, N'Estándar', 15000.00, 0, 2, NULL, NULL, NULL, NULL, '2026-11-07T11:00:00.000', NULL, NULL, NULL, 1, 571),
        (575, N'Estándar', 15000.00, 3, 0, 0, '2026-10-04T13:20:44.730', '2026-10-04T13:20:44.730', 572, '2026-10-04T08:20:44.730', 1, 0.00, 15000.00, 0, NULL),
        (576, N'Premium', 25000.00, 3, 0, 2, '2026-10-11T08:12:56.107', '2026-10-11T08:12:56.107', 573, '2026-10-10T21:12:56.107', 1, 0.00, 25000.00, 0, NULL),
        (577, N'Estándar', 15000.00, 0, 0, NULL, NULL, NULL, NULL, '2026-12-05T14:00:00.000', NULL, NULL, NULL, 0, NULL),
        (578, N'Premium', 25000.00, 0, 1, NULL, NULL, NULL, NULL, '2026-12-09T16:00:00.000', NULL, NULL, NULL, 0, NULL),
        (579, N'Premium', 25000.00, 0, 2, NULL, NULL, NULL, NULL, '2026-12-07T17:00:00.000', NULL, NULL, NULL, 0, NULL);
    INSERT INTO @exp (k, Nombre, Descripcion, Cat, Ciudad, Ubicacion, Fecha, Hora, Dur, Org, CupoMax, CupoDisp, EdadMin, Premium, Estado) VALUES
        (601, N'Taller de Vinos Naturales — ed. 2', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'Mendoza', N'Centro', '2026-12-01', '19:00', 120, N'Bodega Los Andes', 10, 3, 18, 0, 3),
        (602, N'Brunch Gourmet — ed. 2', N'Brunch de autor con productos de estación.', N'Gastronomía', N'Rosario', N'Pichincha', '2026-12-03', '10:00', 120, N'Sabores Urbanos', 14, 5, 0, 0, 3),
        (603, N'Cata de Cafés de Especialidad — ed. 2', N'Cata guiada de cafés de origen con barista.', N'Cata', N'La Plata', N'Centro', '2026-12-04', '10:00', 90, N'Sabores Urbanos', 15, 5, 0, 0, 3),
        (604, N'Experiencia Astronómica — ed. 2', N'Observación con telescopios y guía de cielo.', N'Aire Libre', N'Mendoza', N'Luján de Cuyo', '2026-12-04', '21:00', 120, N'Aventura Outdoor', 12, 4, 0, 0, 3),
        (605, N'Taller Exprés de Manualidades', N'Manualidad rápida para llevarse a casa.', N'Taller', N'CABA', N'San Telmo', '2026-12-06', '18:00', 60, N'Eventos Express', 16, 14, 0, 0, 3),
        (606, N'Escape Room: El Faro — ed. 2', N'Misterio en un faro abandonado.', N'Escape Room', N'CABA', N'Palermo', '2026-12-08', '15:00', 60, N'EscapeLab', 6, 2, 12, 0, 3),
        (607, N'Yoga al Amanecer — ed. 2', N'Práctica de yoga al aire libre al salir el sol.', N'Aire Libre', N'Córdoba', N'Güemes', '2026-12-09', '07:00', 90, N'Aventura Outdoor', 16, 8, 0, 0, 3),
        (608, N'Clase de Pintura al Óleo — ed. 2', N'Técnica de óleo para principiantes.', N'Pintura', N'La Plata', N'Tolosa', '2026-12-09', '10:00', 120, N'Club de Arte', 10, 1, 0, 0, 3),
        (609, N'Ruta de Cervezas Artesanales — ed. 2', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'Rosario', N'Fisherton', '2026-12-09', '18:00', 180, N'Sabores Urbanos', 16, 6, 18, 0, 3),
        (610, N'Taller de Vinos Naturales — ed. 3', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'Córdoba', N'Güemes', '2026-12-09', '20:00', 120, N'Bodega Los Andes', 12, 5, 18, 0, 3),
        (611, N'Cata de Cafés de Especialidad — ed. 3', N'Cata guiada de cafés de origen con barista.', N'Cata', N'Rosario', N'Centro', '2026-12-11', '10:00', 90, N'Sabores Urbanos', 11, 1, 0, 0, 0),
        (612, N'Ruta de Cervezas Artesanales — ed. 3', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'CABA', N'San Telmo', '2026-12-13', '18:00', 180, N'Sabores Urbanos', 15, 3, 18, 0, 0),
        (613, N'Tour Gastronómico Urbano — ed. 2', N'Paradas en cinco bodegones y cafés notables.', N'Gastronomía', N'CABA', N'Núñez', '2026-12-23', '19:00', 180, N'Sabores Urbanos', 13, 5, 0, 0, 0),
        (614, N'Ruta de Cervezas Artesanales — ed. 4', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'Córdoba', N'Nueva Córdoba', '2026-12-25', '19:00', 180, N'Sabores Urbanos', 14, 4, 18, 0, 0),
        (615, N'Paseo en Velero — ed. 2', N'Navegación con instructor y merienda a bordo.', N'Aire Libre', N'CABA', N'Puerto Madero', '2026-12-28', '10:00', 180, N'Aventura Outdoor', 10, 2, 0, 1, 4),
        (616, N'Clase de Cerámica Artesanal — ed. 2', N'Modelado en torno y esmaltado.', N'Taller', N'CABA', N'Villa Crespo', '2026-12-28', '16:00', 150, N'Club de Arte', 14, 0, 0, 0, 4),
        (617, N'Degustación de Chocolates — ed. 2', N'Chocolates de origen y maridajes.', N'Gastronomía', N'La Plata', N'Tolosa', '2026-12-31', '17:00', 90, N'Sabores Urbanos', 10, 2, 0, 0, 0),
        (618, N'Paseo en Velero — ed. 3', N'Navegación con instructor y merienda a bordo.', N'Aire Libre', N'Rosario', N'Pichincha', '2027-01-05', '10:00', 180, N'Aventura Outdoor', 8, 2, 0, 0, 0),
        (619, N'Ruta del Vino Mendocino', N'Recorrido por dos bodegas con degustación guiada.', N'Cata', N'Mendoza', N'Chacras de Coria', '2027-01-09', '16:00', 180, N'Bodega Los Andes', 12, 5, 18, 0, 0),
        (620, N'Escape Room: El Faro — ed. 3', N'Misterio en un faro abandonado.', N'Escape Room', N'La Plata', N'Gonnet', '2027-01-09', '17:00', 60, N'EscapeLab', 6, 0, 12, 0, 4),
        (621, N'Senderismo Fotográfico — ed. 2', N'Caminata con consignas de fotografía de paisaje.', N'Fotografía', N'Mendoza', N'Luján de Cuyo', '2027-01-10', '08:00', 240, N'Aventura Outdoor', 11, 9, 12, 0, 0),
        (622, N'Clase de Cerámica Artesanal — ed. 3', N'Modelado en torno y esmaltado.', N'Taller', N'CABA', N'Puerto Madero', '2027-01-11', '10:00', 150, N'Club de Arte', 12, 1, 0, 0, 0),
        (623, N'Cata de Cafés de Especialidad — ed. 4', N'Cata guiada de cafés de origen con barista.', N'Cata', N'La Plata', N'City Bell', '2027-01-13', '17:00', 90, N'Sabores Urbanos', 16, 5, 0, 0, 0),
        (624, N'Ruta de Cervezas Artesanales — ed. 5', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'La Plata', N'City Bell', '2027-01-14', '18:00', 180, N'Sabores Urbanos', 14, 2, 18, 0, 0),
        (625, N'Degustación de Chocolates — ed. 3', N'Chocolates de origen y maridajes.', N'Gastronomía', N'CABA', N'Puerto Madero', '2027-01-16', '17:00', 90, N'Sabores Urbanos', 11, 0, 0, 0, 1),
        (626, N'Taller de Coctelería — ed. 2', N'Clásicos de coctelería con bartender invitado.', N'Gastronomía', N'Rosario', N'Pichincha', '2027-01-18', '19:00', 120, N'Sabores Urbanos', 14, 7, 18, 0, 0),
        (627, N'Escape Room: La Bóveda — ed. 2', N'Sesenta minutos para abrir la bóveda.', N'Escape Room', N'Córdoba', N'Cerro de las Rosas', '2027-01-21', '20:00', 60, N'EscapeLab', 7, 1, 12, 0, 4),
        (628, N'Masterclass de Alta Cocina — ed. 2', N'Menú de pasos con un chef invitado.', N'Cocina', N'CABA', N'San Telmo', '2027-01-22', '19:00', 180, N'Sabores Urbanos', 8, 1, 18, 1, 0),
        (629, N'Escape Room: El Faro — ed. 4', N'Misterio en un faro abandonado.', N'Escape Room', N'CABA', N'Núñez', '2027-01-23', '15:00', 60, N'EscapeLab', 6, 2, 12, 0, 0),
        (630, N'Brunch Gourmet — ed. 3', N'Brunch de autor con productos de estación.', N'Gastronomía', N'Córdoba', N'Cerro de las Rosas', '2027-01-24', '11:00', 120, N'Sabores Urbanos', 16, 7, 0, 0, 0),
        (631, N'Escape Room: La Bóveda — ed. 3', N'Sesenta minutos para abrir la bóveda.', N'Escape Room', N'CABA', N'Villa Crespo', '2027-01-26', '16:00', 60, N'EscapeLab', 8, 2, 12, 0, 0),
        (632, N'Clase de Pintura al Óleo — ed. 3', N'Técnica de óleo para principiantes.', N'Pintura', N'Rosario', N'Centro', '2027-01-26', '17:00', 120, N'Club de Arte', 13, 7, 0, 0, 0),
        (633, N'Paseo en Velero — ed. 4', N'Navegación con instructor y merienda a bordo.', N'Aire Libre', N'CABA', N'Puerto Madero', '2027-01-29', '10:00', 180, N'Aventura Outdoor', 10, 7, 0, 1, 0),
        (634, N'Taller de Vinos Naturales — ed. 4', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'Córdoba', N'Cerro de las Rosas', '2027-01-31', '20:00', 120, N'Bodega Los Andes', 11, 1, 18, 0, 0),
        (635, N'Escape Room: El Faro — ed. 5', N'Misterio en un faro abandonado.', N'Escape Room', N'La Plata', N'City Bell', '2027-02-01', '15:00', 60, N'EscapeLab', 6, 0, 12, 0, 1),
        (636, N'Taller de Coctelería — ed. 3', N'Clásicos de coctelería con bartender invitado.', N'Gastronomía', N'CABA', N'Villa Crespo', '2027-02-02', '19:00', 120, N'Sabores Urbanos', 12, 5, 18, 0, 0),
        (637, N'Taller de Sushi — ed. 2', N'Nigiris, makis y arroz de sushi desde cero.', N'Cocina', N'Córdoba', N'Güemes', '2027-02-02', '19:00', 150, N'Sabores Urbanos', 11, 4, 0, 0, 0),
        (638, N'Clase de Pintura al Óleo — ed. 4', N'Técnica de óleo para principiantes.', N'Pintura', N'Rosario', N'Fisherton', '2027-02-05', '10:00', 120, N'Club de Arte', 16, 10, 0, 0, 0),
        (639, N'Ruta de Cervezas Artesanales — ed. 6', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'La Plata', N'Centro', '2027-02-08', '19:00', 180, N'Sabores Urbanos', 13, 1, 18, 0, 0),
        (640, N'Masterclass de Alta Cocina — ed. 3', N'Menú de pasos con un chef invitado.', N'Cocina', N'Mendoza', N'Luján de Cuyo', '2027-02-08', '19:00', 180, N'Sabores Urbanos', 11, 7, 18, 0, 0),
        (641, N'Cata de Cafés de Especialidad — ed. 5', N'Cata guiada de cafés de origen con barista.', N'Cata', N'La Plata', N'Gonnet', '2027-02-09', '10:00', 90, N'Sabores Urbanos', 9, 1, 0, 0, 0),
        (642, N'Experiencia Astronómica — ed. 3', N'Observación con telescopios y guía de cielo.', N'Aire Libre', N'Córdoba', N'Nueva Córdoba', '2027-02-11', '21:00', 120, N'Aventura Outdoor', 16, 6, 0, 0, 0),
        (643, N'Escape Room: El Faro — ed. 6', N'Misterio en un faro abandonado.', N'Escape Room', N'CABA', N'San Telmo', '2027-02-14', '15:00', 60, N'EscapeLab', 6, 0, 12, 0, 1),
        (644, N'Ruta de Cervezas Artesanales — ed. 7', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'CABA', N'Recoleta', '2027-02-14', '19:00', 180, N'Sabores Urbanos', 20, 3, 18, 0, 0),
        (645, N'Clase de Pintura al Óleo — ed. 5', N'Técnica de óleo para principiantes.', N'Pintura', N'CABA', N'San Telmo', '2027-02-19', '10:00', 120, N'Club de Arte', 17, 6, 0, 0, 0),
        (646, N'Tour Gastronómico Urbano — ed. 3', N'Paradas en cinco bodegones y cafés notables.', N'Gastronomía', N'Córdoba', N'Nueva Córdoba', '2027-02-19', '12:00', 180, N'Sabores Urbanos', 16, 8, 0, 0, 0),
        (647, N'Taller Exprés de Manualidades — ed. 2', N'Manualidad rápida para llevarse a casa.', N'Taller', N'CABA', N'Recoleta', '2027-02-20', '18:00', 60, N'Eventos Express', 19, 13, 0, 0, 0),
        (648, N'Yoga al Amanecer — ed. 3', N'Práctica de yoga al aire libre al salir el sol.', N'Aire Libre', N'Mendoza', N'Chacras de Coria', '2027-02-22', '07:00', 90, N'Aventura Outdoor', 12, 8, 0, 0, 0),
        (649, N'Taller de Vinos Naturales — ed. 5', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'CABA', N'Recoleta', '2027-02-22', '19:00', 120, N'Bodega Los Andes', 18, 4, 18, 0, 0),
        (650, N'Ruta de Cervezas Artesanales — ed. 8', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'Rosario', N'Centro', '2027-02-25', '18:00', 180, N'Sabores Urbanos', 16, 8, 18, 0, 0),
        (651, N'Tour Gastronómico Urbano — ed. 4', N'Paradas en cinco bodegones y cafés notables.', N'Gastronomía', N'Rosario', N'Centro', '2027-02-27', '12:00', 180, N'Sabores Urbanos', 14, 6, 0, 0, 0),
        (652, N'Clase de Pintura al Óleo — ed. 6', N'Técnica de óleo para principiantes.', N'Pintura', N'Rosario', N'Pichincha', '2027-03-02', '10:00', 120, N'Club de Arte', 13, 5, 0, 0, 0),
        (653, N'Escape Room: La Bóveda — ed. 4', N'Sesenta minutos para abrir la bóveda.', N'Escape Room', N'CABA', N'Recoleta', '2027-03-05', '16:00', 60, N'EscapeLab', 7, 3, 12, 0, 0),
        (654, N'Clase de Pintura al Óleo — ed. 7', N'Técnica de óleo para principiantes.', N'Pintura', N'La Plata', N'Gonnet', '2027-03-08', '10:00', 120, N'Club de Arte', 12, 6, 0, 0, 0),
        (655, N'Brunch Gourmet — ed. 4', N'Brunch de autor con productos de estación.', N'Gastronomía', N'CABA', N'Belgrano', '2027-03-15', '10:00', 120, N'Sabores Urbanos', 20, 4, 0, 0, 0),
        (656, N'Senderismo Fotográfico — ed. 3', N'Caminata con consignas de fotografía de paisaje.', N'Fotografía', N'Córdoba', N'Güemes', '2027-03-17', '09:00', 240, N'Aventura Outdoor', 15, 5, 12, 0, 0),
        (657, N'Cata de Cafés de Especialidad — ed. 6', N'Cata guiada de cafés de origen con barista.', N'Cata', N'CABA', N'Villa Crespo', '2027-03-17', '10:00', 90, N'Sabores Urbanos', 9, 2, 0, 0, 0),
        (658, N'Experiencia Astronómica — ed. 4', N'Observación con telescopios y guía de cielo.', N'Aire Libre', N'Córdoba', N'Centro', '2027-03-19', '21:00', 120, N'Aventura Outdoor', 15, 4, 0, 0, 0),
        (659, N'Tour Gastronómico Urbano — ed. 5', N'Paradas en cinco bodegones y cafés notables.', N'Gastronomía', N'Rosario', N'Pichincha', '2027-03-20', '12:00', 180, N'Sabores Urbanos', 14, 7, 0, 0, 0),
        (660, N'Taller de Coctelería — ed. 4', N'Clásicos de coctelería con bartender invitado.', N'Gastronomía', N'Rosario', N'Fisherton', '2027-03-20', '20:00', 120, N'Sabores Urbanos', 13, 6, 18, 0, 0),
        (661, N'Tour Gastronómico Urbano — ed. 6', N'Paradas en cinco bodegones y cafés notables.', N'Gastronomía', N'Córdoba', N'Güemes', '2027-03-21', '19:00', 180, N'Sabores Urbanos', 13, 5, 0, 0, 0),
        (662, N'Ruta de Cervezas Artesanales — ed. 9', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'La Plata', N'Gonnet', '2027-03-22', '19:00', 180, N'Sabores Urbanos', 16, 8, 18, 0, 0),
        (663, N'Experiencia Astronómica — ed. 5', N'Observación con telescopios y guía de cielo.', N'Aire Libre', N'Mendoza', N'Maipú', '2027-03-24', '21:00', 120, N'Aventura Outdoor', 12, 8, 0, 0, 0),
        (664, N'Senderismo Fotográfico — ed. 4', N'Caminata con consignas de fotografía de paisaje.', N'Fotografía', N'Mendoza', N'Chacras de Coria', '2027-03-27', '09:00', 240, N'Aventura Outdoor', 11, 4, 12, 0, 0),
        (665, N'Taller Exprés de Manualidades — ed. 3', N'Manualidad rápida para llevarse a casa.', N'Taller', N'CABA', N'Palermo', '2027-03-27', '18:00', 60, N'Eventos Express', 18, 14, 0, 0, 0),
        (666, N'Taller de Sushi — ed. 3', N'Nigiris, makis y arroz de sushi desde cero.', N'Cocina', N'La Plata', N'Centro', '2027-03-27', '18:00', 150, N'Sabores Urbanos', 10, 0, 0, 0, 1),
        (667, N'Tour Gastronómico Urbano — ed. 7', N'Paradas en cinco bodegones y cafés notables.', N'Gastronomía', N'CABA', N'Recoleta', '2027-03-28', '12:00', 180, N'Sabores Urbanos', 17, 0, 0, 0, 1),
        (668, N'Taller de Vinos Naturales — ed. 6', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'CABA', N'Puerto Madero', '2027-03-31', '19:00', 120, N'Bodega Los Andes', 20, 5, 18, 0, 0),
        (669, N'Senderismo Fotográfico — ed. 5', N'Caminata con consignas de fotografía de paisaje.', N'Fotografía', N'Córdoba', N'Nueva Córdoba', '2027-04-01', '09:00', 240, N'Aventura Outdoor', 13, 4, 12, 0, 0),
        (670, N'Escape Room: La Bóveda — ed. 5', N'Sesenta minutos para abrir la bóveda.', N'Escape Room', N'Rosario', N'Fisherton', '2027-04-01', '18:00', 60, N'EscapeLab', 6, 4, 12, 0, 0),
        (671, N'Paseo en Velero — ed. 5', N'Navegación con instructor y merienda a bordo.', N'Aire Libre', N'Rosario', N'Fisherton', '2027-04-03', '10:00', 180, N'Aventura Outdoor', 9, 3, 0, 0, 0),
        (672, N'Escape Room: El Faro — ed. 7', N'Misterio en un faro abandonado.', N'Escape Room', N'La Plata', N'Centro', '2027-04-09', '17:00', 60, N'EscapeLab', 6, 2, 12, 0, 0),
        (673, N'Taller de Vinos Naturales — ed. 7', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'Mendoza', N'Chacras de Coria', '2027-04-09', '19:00', 120, N'Bodega Los Andes', 12, 6, 18, 0, 0),
        (674, N'Taller de Coctelería — ed. 5', N'Clásicos de coctelería con bartender invitado.', N'Gastronomía', N'CABA', N'Recoleta', '2027-04-10', '20:00', 120, N'Sabores Urbanos', 10, 1, 18, 0, 0),
        (675, N'Clase de Cerámica Artesanal — ed. 4', N'Modelado en torno y esmaltado.', N'Taller', N'CABA', N'Puerto Madero', '2027-04-14', '10:00', 150, N'Club de Arte', 12, 3, 0, 0, 0),
        (676, N'Experiencia Astronómica — ed. 6', N'Observación con telescopios y guía de cielo.', N'Aire Libre', N'Córdoba', N'Cerro de las Rosas', '2027-04-16', '21:00', 120, N'Aventura Outdoor', 15, 7, 0, 0, 0),
        (677, N'Taller de Sushi — ed. 4', N'Nigiris, makis y arroz de sushi desde cero.', N'Cocina', N'La Plata', N'Centro', '2027-04-18', '18:00', 150, N'Sabores Urbanos', 12, 3, 0, 0, 0),
        (678, N'Escape Room: El Faro — ed. 8', N'Misterio en un faro abandonado.', N'Escape Room', N'CABA', N'Puerto Madero', '2027-04-20', '15:00', 60, N'EscapeLab', 6, 2, 12, 0, 0),
        (679, N'Brunch Gourmet — ed. 5', N'Brunch de autor con productos de estación.', N'Gastronomía', N'CABA', N'Palermo', '2027-04-21', '11:00', 120, N'Sabores Urbanos', 21, 4, 0, 0, 0),
        (680, N'Degustación de Chocolates — ed. 4', N'Chocolates de origen y maridajes.', N'Gastronomía', N'La Plata', N'Gonnet', '2027-04-21', '18:00', 90, N'Sabores Urbanos', 16, 5, 0, 0, 0),
        (681, N'Clase de Cerámica Artesanal — ed. 5', N'Modelado en torno y esmaltado.', N'Taller', N'Mendoza', N'Luján de Cuyo', '2027-04-22', '10:00', 150, N'Club de Arte', 10, 3, 0, 0, 0),
        (682, N'Taller de Vinos Naturales — ed. 8', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'Córdoba', N'Nueva Córdoba', '2027-04-25', '19:00', 120, N'Bodega Los Andes', 13, 6, 18, 0, 0),
        (683, N'Clase de Pintura al Óleo — ed. 8', N'Técnica de óleo para principiantes.', N'Pintura', N'CABA', N'Recoleta', '2027-04-30', '17:00', 120, N'Club de Arte', 15, 0, 0, 0, 1),
        (684, N'Taller de Coctelería — ed. 6', N'Clásicos de coctelería con bartender invitado.', N'Gastronomía', N'Rosario', N'Costanera', '2027-04-30', '19:00', 120, N'Sabores Urbanos', 16, 8, 18, 0, 0),
        (685, N'Teatro Inmersivo — ed. 2', N'Obra en la que el público recorre la escena.', N'Teatro', N'CABA', N'Palermo', '2027-04-30', '21:00', 100, N'Teatro Central', 58, 36, 12, 0, 0),
        (686, N'Ruta de Cervezas Artesanales — ed. 10', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'Rosario', N'Centro', '2027-05-01', '19:00', 180, N'Sabores Urbanos', 16, 10, 18, 0, 0),
        (687, N'Tour Gastronómico Urbano — ed. 8', N'Paradas en cinco bodegones y cafés notables.', N'Gastronomía', N'Rosario', N'Pichincha', '2027-05-03', '19:00', 180, N'Sabores Urbanos', 14, 7, 0, 0, 0),
        (688, N'Ruta de Cervezas Artesanales — ed. 11', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'CABA', N'Núñez', '2027-05-05', '19:00', 180, N'Sabores Urbanos', 18, 3, 18, 0, 0),
        (689, N'Ruta de Cervezas Artesanales — ed. 12', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'La Plata', N'Tolosa', '2027-05-08', '19:00', 180, N'Sabores Urbanos', 14, 6, 18, 0, 0),
        (690, N'Degustación de Chocolates — ed. 5', N'Chocolates de origen y maridajes.', N'Gastronomía', N'La Plata', N'Gonnet', '2027-05-11', '17:00', 90, N'Sabores Urbanos', 15, 4, 0, 0, 0),
        (691, N'Taller de Coctelería — ed. 7', N'Clásicos de coctelería con bartender invitado.', N'Gastronomía', N'CABA', N'Recoleta', '2027-05-14', '19:00', 120, N'Sabores Urbanos', 12, 4, 18, 0, 0),
        (692, N'Ruta de Cervezas Artesanales — ed. 13', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'Córdoba', N'Nueva Córdoba', '2027-05-16', '18:00', 180, N'Sabores Urbanos', 16, 4, 18, 0, 0),
        (693, N'Senderismo Fotográfico — ed. 6', N'Caminata con consignas de fotografía de paisaje.', N'Fotografía', N'Mendoza', N'Centro', '2027-05-18', '08:00', 240, N'Aventura Outdoor', 12, 4, 12, 0, 0),
        (694, N'Taller de Vinos Naturales — ed. 9', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'Córdoba', N'Cerro de las Rosas', '2027-05-19', '19:00', 120, N'Bodega Los Andes', 15, 5, 18, 0, 0),
        (695, N'Taller Exprés de Manualidades — ed. 4', N'Manualidad rápida para llevarse a casa.', N'Taller', N'CABA', N'Palermo', '2027-05-20', '18:00', 60, N'Eventos Express', 17, 15, 0, 0, 0),
        (696, N'Concierto Acústico — ed. 2', N'Concierto acústico en formato reducido.', N'Cultural', N'La Plata', N'City Bell', '2027-05-21', '21:00', 120, N'Teatro Central', 20, 10, 0, 0, 0),
        (697, N'Yoga al Amanecer — ed. 4', N'Práctica de yoga al aire libre al salir el sol.', N'Aire Libre', N'CABA', N'Palermo', '2027-05-23', '07:00', 90, N'Aventura Outdoor', 19, 9, 0, 0, 0),
        (698, N'Taller de Sushi — ed. 5', N'Nigiris, makis y arroz de sushi desde cero.', N'Cocina', N'CABA', N'San Telmo', '2027-05-23', '18:00', 150, N'Sabores Urbanos', 16, 12, 0, 0, 0),
        (699, N'Taller de Coctelería — ed. 8', N'Clásicos de coctelería con bartender invitado.', N'Gastronomía', N'Rosario', N'Centro', '2027-05-25', '20:00', 120, N'Sabores Urbanos', 11, 4, 18, 0, 0),
        (700, N'Yoga al Amanecer — ed. 5', N'Práctica de yoga al aire libre al salir el sol.', N'Aire Libre', N'Córdoba', N'Centro', '2027-05-27', '07:00', 90, N'Aventura Outdoor', 15, 4, 0, 0, 0),
        (701, N'Brunch Gourmet — ed. 6', N'Brunch de autor con productos de estación.', N'Gastronomía', N'CABA', N'Puerto Madero', '2027-05-29', '10:00', 120, N'Sabores Urbanos', 21, 9, 0, 0, 0),
        (702, N'Masterclass de Alta Cocina — ed. 4', N'Menú de pasos con un chef invitado.', N'Cocina', N'Mendoza', N'Centro', '2027-05-29', '19:00', 180, N'Sabores Urbanos', 8, 4, 18, 0, 0),
        (703, N'Cata de Cafés de Especialidad — ed. 7', N'Cata guiada de cafés de origen con barista.', N'Cata', N'La Plata', N'City Bell', '2027-06-04', '10:00', 90, N'Sabores Urbanos', 16, 13, 0, 0, 0),
        (704, N'Escape Room: El Faro — ed. 9', N'Misterio en un faro abandonado.', N'Escape Room', N'La Plata', N'Gonnet', '2027-06-04', '15:00', 60, N'EscapeLab', 6, 0, 12, 0, 1),
        (705, N'Escape Room: La Bóveda — ed. 6', N'Sesenta minutos para abrir la bóveda.', N'Escape Room', N'Rosario', N'Fisherton', '2027-06-06', '20:00', 60, N'EscapeLab', 7, 1, 12, 0, 0),
        (706, N'Taller de Vinos Naturales — ed. 10', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'CABA', N'Recoleta', '2027-06-08', '20:00', 120, N'Bodega Los Andes', 15, 5, 18, 0, 0),
        (707, N'Escape Room: El Faro — ed. 10', N'Misterio en un faro abandonado.', N'Escape Room', N'CABA', N'Núñez', '2027-06-10', '19:00', 60, N'EscapeLab', 6, 0, 12, 0, 1),
        (708, N'Brunch Gourmet — ed. 7', N'Brunch de autor con productos de estación.', N'Gastronomía', N'Córdoba', N'Güemes', '2027-06-12', '10:00', 120, N'Sabores Urbanos', 12, 0, 0, 0, 1),
        (709, N'Cata de Cafés de Especialidad — ed. 8', N'Cata guiada de cafés de origen con barista.', N'Cata', N'Rosario', N'Fisherton', '2027-06-12', '17:00', 90, N'Sabores Urbanos', 14, 7, 0, 0, 0),
        (710, N'Experiencia Astronómica — ed. 7', N'Observación con telescopios y guía de cielo.', N'Aire Libre', N'Córdoba', N'Nueva Córdoba', '2027-06-13', '21:00', 120, N'Aventura Outdoor', 16, 5, 0, 0, 0),
        (711, N'Tour Gastronómico Urbano — ed. 9', N'Paradas en cinco bodegones y cafés notables.', N'Gastronomía', N'Rosario', N'Costanera', '2027-06-14', '12:00', 180, N'Sabores Urbanos', 13, 6, 0, 0, 0),
        (712, N'Taller de Coctelería — ed. 9', N'Clásicos de coctelería con bartender invitado.', N'Gastronomía', N'CABA', N'Belgrano', '2027-06-14', '19:00', 120, N'Sabores Urbanos', 14, 6, 18, 0, 0),
        (713, N'Taller de Vinos Naturales — ed. 11', N'Introducción a vinos naturales y de baja intervención.', N'Cata', N'Mendoza', N'Chacras de Coria', '2027-06-15', '20:00', 120, N'Bodega Los Andes', 10, 6, 18, 0, 0),
        (714, N'Degustación de Chocolates — ed. 6', N'Chocolates de origen y maridajes.', N'Gastronomía', N'La Plata', N'City Bell', '2027-06-16', '18:00', 90, N'Sabores Urbanos', 15, 4, 0, 0, 0),
        (715, N'Paseo en Velero — ed. 6', N'Navegación con instructor y merienda a bordo.', N'Aire Libre', N'CABA', N'Palermo', '2027-06-18', '16:00', 180, N'Aventura Outdoor', 7, 0, 0, 1, 1),
        (716, N'Clase de Cerámica Artesanal — ed. 6', N'Modelado en torno y esmaltado.', N'Taller', N'Córdoba', N'Cerro de las Rosas', '2027-06-23', '16:00', 150, N'Club de Arte', 8, 0, 0, 0, 1),
        (717, N'Ruta de Cervezas Artesanales — ed. 14', N'Tres cervecerías artesanales con maridaje.', N'Cata', N'CABA', N'Palermo', '2027-06-25', '18:00', 180, N'Sabores Urbanos', 20, 6, 18, 0, 0),
        (718, N'Taller de Sushi — ed. 6', N'Nigiris, makis y arroz de sushi desde cero.', N'Cocina', N'CABA', N'Recoleta', '2027-06-27', '19:00', 150, N'Sabores Urbanos', 16, 0, 0, 0, 1),
        (719, N'Clase de Cerámica Artesanal — ed. 7', N'Modelado en torno y esmaltado.', N'Taller', N'Mendoza', N'Luján de Cuyo', '2027-06-29', '16:00', 150, N'Club de Arte', 12, 6, 0, 0, 0);
    INSERT INTO @res (k, kCli, kExp, Estado, FechaReserva, Inv, FechaCanc, Motivo, kSus, ATiempo) VALUES
        (886, 575, 601, 3, '2026-10-20T19:58:00.000', 0, NULL, NULL, 572, NULL),
        (887, 574, 601, 3, '2026-10-27T15:03:00.000', 1, NULL, NULL, 571, NULL),
        (888, 542, 601, 3, '2026-10-30T14:58:00.000', 0, NULL, NULL, 539, NULL),
        (889, 538, 601, 3, '2026-11-13T10:46:00.000', 1, NULL, NULL, 535, NULL),
        (890, 540, 601, 4, '2026-11-28T11:41:00.000', 0, NULL, NULL, 537, NULL),
        (891, 573, 602, 3, '2026-10-31T10:50:00.000', 1, NULL, NULL, 570, NULL),
        (892, 549, 602, 3, '2026-11-03T17:03:00.000', 0, NULL, NULL, 546, NULL),
        (893, 568, 602, 3, '2026-11-09T09:26:00.000', 1, NULL, NULL, 565, NULL),
        (894, 550, 602, 3, '2026-11-13T14:06:00.000', 1, NULL, NULL, 547, NULL),
        (895, 548, 602, 2, '2026-11-22T13:49:00.000', 0, '2026-11-24T13:01:59.537', N'Me equivoqué de fecha al reservar.', 545, 1),
        (896, 560, 602, 3, '2026-11-26T13:13:00.000', 0, NULL, NULL, 557, NULL),
        (897, 559, 602, 3, '2026-11-27T14:41:00.000', 0, NULL, NULL, 556, NULL),
        (898, 576, 603, 3, '2026-10-30T10:54:00.000', 0, NULL, NULL, 573, NULL),
        (899, 547, 603, 3, '2026-11-03T14:55:00.000', 2, NULL, NULL, 544, NULL),
        (900, 552, 603, 2, '2026-11-06T19:20:00.000', 3, '2026-12-04T02:47:20.423', N'Superposición con otro compromiso.', 549, 0),
        (901, 563, 603, 3, '2026-11-08T16:00:00.000', 1, NULL, NULL, 560, NULL),
        (902, 539, 603, 3, '2026-11-16T15:47:00.000', 0, NULL, NULL, 536, NULL),
        (903, 543, 603, 3, '2026-11-20T19:06:00.000', 0, NULL, NULL, 540, NULL),
        (904, 534, 603, 3, '2026-11-29T14:36:00.000', 1, NULL, NULL, 531, NULL),
        (905, 574, 604, 2, '2026-10-21T10:03:00.000', 1, '2026-10-30T03:51:19.087', N'Cambio de planes familiares.', 571, 1),
        (906, 538, 604, 2, '2026-10-29T16:50:00.000', 1, '2026-12-03T00:40:53.940', N'Superposición con otro compromiso.', 535, 0),
        (907, 575, 604, 3, '2026-11-01T11:07:00.000', 1, NULL, NULL, 572, NULL),
        (908, 551, 604, 3, '2026-11-05T17:17:00.000', 3, NULL, NULL, 548, NULL),
        (909, 540, 604, 2, '2026-11-10T17:25:00.000', 0, '2026-11-24T17:03:45.153', N'Problemas de salud.', 537, 1),
        (910, 542, 604, 3, '2026-11-19T13:28:00.000', 1, NULL, NULL, 539, NULL),
        (911, 572, 605, 2, '2026-11-07T15:02:00.000', 0, '2026-12-06T07:05:38.563', N'Cambio de planes familiares.', 569, 0),
        (912, 545, 605, 4, '2026-11-11T18:59:00.000', 0, NULL, NULL, 542, NULL),
        (913, 544, 605, 3, '2026-12-06T12:04:00.000', 0, NULL, NULL, 541, NULL),
        (914, 572, 606, 3, '2026-11-09T13:12:00.000', 0, NULL, NULL, 569, NULL),
        (915, 567, 606, 3, '2026-11-26T15:52:00.000', 1, NULL, NULL, 564, NULL),
        (916, 571, 606, 3, '2026-11-29T15:43:00.000', 0, NULL, NULL, 568, NULL),
        (917, 566, 607, 3, '2026-10-31T19:49:00.000', 1, NULL, NULL, 563, NULL),
        (918, 556, 607, 2, '2026-11-18T12:45:00.000', 1, '2026-12-08T00:45:54.520', N'Me equivoqué de fecha al reservar.', 553, 0),
        (919, 557, 607, 3, '2026-11-22T12:02:00.000', 0, NULL, NULL, 554, NULL),
        (920, 546, 607, 3, '2026-11-26T15:48:00.000', 0, NULL, NULL, 543, NULL),
        (921, 555, 607, 4, '2026-11-27T16:14:00.000', 0, NULL, NULL, 552, NULL),
        (922, 570, 607, 3, '2026-12-04T14:28:00.000', 1, NULL, NULL, 567, NULL),
        (923, 558, 607, 3, '2026-12-08T11:39:00.000', 0, NULL, NULL, 555, NULL),
        (924, 576, 608, 3, '2026-11-02T10:46:00.000', 3, NULL, NULL, 573, NULL),
        (925, 552, 608, 3, '2026-11-26T19:32:00.000', 0, NULL, NULL, 549, NULL),
        (926, 534, 608, 3, '2026-12-05T15:39:00.000', 3, NULL, NULL, 531, NULL),
        (927, 573, 609, 3, '2026-11-03T11:12:00.000', 1, NULL, NULL, 570, NULL),
        (928, 559, 609, 3, '2026-11-18T16:04:00.000', 1, NULL, NULL, 556, NULL),
        (929, 548, 609, 4, '2026-11-19T13:01:00.000', 1, NULL, NULL, 545, NULL),
        (930, 568, 609, 3, '2026-11-25T15:48:00.000', 1, NULL, NULL, 565, NULL),
        (931, 549, 609, 2, '2026-11-27T13:24:00.000', 0, '2026-11-27T19:16:16.723', N'Cambio de planes familiares.', 546, 1),
        (932, 550, 609, 4, '2026-11-27T14:21:00.000', 0, NULL, NULL, 547, NULL),
        (933, 560, 609, 3, '2026-12-05T14:50:00.000', 0, NULL, NULL, 557, NULL),
        (934, 566, 610, 3, '2026-11-04T16:23:00.000', 1, NULL, NULL, 563, NULL),
        (935, 555, 610, 3, '2026-11-12T13:25:00.000', 0, NULL, NULL, 552, NULL),
        (936, 556, 610, 4, '2026-11-17T18:32:00.000', 1, NULL, NULL, 553, NULL),
        (937, 570, 610, 4, '2026-11-29T18:50:00.000', 1, NULL, NULL, 567, NULL),
        (938, 573, 611, 1, '2026-11-02T17:55:00.000', 0, NULL, NULL, 570, NULL),
        (939, 560, 611, 1, '2026-11-12T10:00:00.000', 0, NULL, NULL, 557, NULL),
        (940, 549, 611, 1, '2026-11-19T17:11:00.000', 0, NULL, NULL, 546, NULL),
        (941, 559, 611, 1, '2026-11-27T11:50:00.000', 1, NULL, NULL, 556, NULL),
        (942, 548, 611, 1, '2026-11-28T18:42:00.000', 0, NULL, NULL, 545, NULL),
        (943, 550, 611, 1, '2026-12-07T09:58:00.000', 1, NULL, NULL, 547, NULL),
        (944, 568, 611, 1, '2026-12-07T15:44:00.000', 1, NULL, NULL, 565, NULL),
        (945, 572, 612, 1, '2026-11-13T15:50:00.000', 0, NULL, NULL, 569, NULL),
        (946, 545, 612, 2, '2026-11-20T15:53:00.000', 1, '2026-11-28T10:10:43.533', N'Viaje de trabajo imprevisto.', 542, 1),
        (947, 564, 612, 2, '2026-11-21T09:50:00.000', 1, '2026-12-10T01:52:38.587', N'No consigo quien cuide a los chicos.', 561, 1),
        (948, 536, 612, 2, '2026-11-27T14:49:00.000', 0, '2026-12-13T02:39:26.870', N'No consigo quien cuide a los chicos.', 533, 0),
        (949, 535, 612, 2, '2026-11-29T10:01:00.000', 1, '2026-12-07T01:56:42.703', N'Viaje de trabajo imprevisto.', 532, 1),
        (950, 569, 612, 1, '2026-11-30T16:41:00.000', 3, NULL, NULL, 566, NULL),
        (951, 541, 612, 1, '2026-11-30T16:47:00.000', 0, NULL, NULL, 538, NULL),
        (952, 553, 612, 1, '2026-12-01T12:34:00.000', 1, NULL, NULL, 550, NULL),
        (953, 567, 612, 1, '2026-12-03T09:47:00.000', 0, NULL, NULL, 564, NULL),
        (954, 571, 612, 1, '2026-12-04T16:45:00.000', 0, NULL, NULL, 568, NULL),
        (955, 562, 612, 1, '2026-12-09T12:02:00.000', 1, NULL, NULL, 559, NULL),
        (956, 567, 613, 1, '2026-11-17T10:25:00.000', 1, NULL, NULL, 564, NULL),
        (957, 562, 613, 1, '2026-12-02T19:57:00.000', 1, NULL, NULL, 559, NULL),
        (958, 561, 613, 1, '2026-12-03T14:32:00.000', 0, NULL, NULL, 558, NULL),
        (959, 544, 613, 1, '2026-12-08T13:30:00.000', 1, NULL, NULL, 541, NULL),
        (960, 554, 613, 1, '2026-12-09T11:25:00.000', 0, NULL, NULL, 551, NULL),
        (961, 556, 614, 1, '2026-11-14T16:52:00.000', 3, NULL, NULL, 553, NULL),
        (962, 555, 614, 2, '2026-11-25T13:11:00.000', 0, '2026-12-23T15:43:43.043', N'No consigo quien cuide a los chicos.', 552, 1),
        (963, 570, 614, 1, '2026-11-25T13:47:00.000', 0, NULL, NULL, 567, NULL),
        (964, 546, 614, 1, '2026-11-28T17:29:00.000', 0, NULL, NULL, 543, NULL),
        (965, 566, 614, 1, '2026-11-30T15:21:00.000', 1, NULL, NULL, 563, NULL),
        (966, 557, 614, 1, '2026-12-02T11:55:00.000', 0, NULL, NULL, 554, NULL),
        (967, 558, 614, 1, '2026-12-03T09:00:00.000', 0, NULL, NULL, 555, NULL),
        (968, 565, 615, 2, '2026-11-11T12:26:00.000', 3, '2026-12-07T14:00:00.000', N'Cancelación de la experiencia: Corte de servicios en el lugar del evento.', 562, 1),
        (969, 553, 615, 2, '2026-11-24T13:02:00.000', 2, '2026-12-07T14:00:00.000', N'Cancelación de la experiencia: Corte de servicios en el lugar del evento.', 550, 1),
        (970, 536, 615, 2, '2026-12-03T10:20:00.000', 0, '2026-12-07T14:00:00.000', N'Cancelación de la experiencia: Corte de servicios en el lugar del evento.', 533, 1),
        (971, 564, 616, 2, '2026-11-13T18:45:00.000', 1, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 561, 1),
        (972, 545, 616, 2, '2026-11-22T11:29:00.000', 1, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 542, 1),
        (973, 541, 616, 2, '2026-11-29T09:12:00.000', 0, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 538, 1),
        (974, 535, 616, 2, '2026-12-01T12:13:00.000', 1, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 532, 1),
        (975, 553, 616, 2, '2026-12-03T09:54:00.000', 2, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 550, 1),
        (976, 561, 616, 2, '2026-12-03T12:03:00.000', 0, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 558, 1),
        (977, 544, 616, 2, '2026-12-05T13:02:00.000', 0, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 541, 1),
        (978, 554, 616, 2, '2026-12-07T19:40:00.000', 0, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 551, 1),
        (979, 567, 616, 2, '2026-12-08T19:18:00.000', 0, '2026-12-09T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 564, 1),
        (980, 576, 617, 1, '2026-11-04T16:10:00.000', 0, NULL, NULL, 573, NULL),
        (981, 534, 617, 1, '2026-11-06T09:13:00.000', 0, NULL, NULL, 531, NULL),
        (982, 563, 617, 1, '2026-11-17T12:35:00.000', 1, NULL, NULL, 560, NULL),
        (983, 539, 617, 1, '2026-12-08T19:31:00.000', 3, NULL, NULL, 536, NULL),
        (984, 550, 618, 1, '2026-11-28T13:41:00.000', 1, NULL, NULL, 547, NULL),
        (985, 559, 618, 1, '2026-11-30T11:33:00.000', 1, NULL, NULL, 556, NULL),
        (986, 549, 618, 1, '2026-12-09T15:10:00.000', 0, NULL, NULL, 546, NULL),
        (987, 560, 618, 1, '2026-12-09T16:39:00.000', 0, NULL, NULL, 557, NULL),
        (988, 538, 619, 1, '2026-11-26T16:23:00.000', 1, NULL, NULL, 535, NULL),
        (989, 551, 619, 1, '2026-12-05T09:59:00.000', 1, NULL, NULL, 548, NULL),
        (990, 542, 619, 1, '2026-12-09T19:12:00.000', 1, NULL, NULL, 539, NULL),
        (991, 540, 619, 1, '2026-12-10T14:37:00.000', 0, NULL, NULL, 537, NULL),
        (992, 576, 620, 2, '2026-11-10T09:01:00.000', 2, '2026-12-08T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 573, 1),
        (993, 534, 620, 2, '2026-11-12T15:21:00.000', 0, '2026-12-08T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 531, 1),
        (994, 563, 620, 2, '2026-11-26T10:35:00.000', 1, '2026-12-08T12:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 560, 1),
        (995, 538, 621, 2, '2026-12-07T18:37:00.000', 0, '2026-12-29T07:33:16.867', N'Cambio de planes familiares.', 535, 1),
        (996, 551, 621, 1, '2026-12-09T09:32:00.000', 0, NULL, NULL, 548, NULL),
        (997, 542, 621, 2, '2026-12-10T12:02:00.000', 1, '2026-12-16T01:28:34.320', N'Viaje de trabajo imprevisto.', 539, 1),
        (998, 540, 621, 1, '2027-01-02T14:41:00.000', 0, NULL, NULL, 537, NULL),
        (999, 569, 622, 2, '2026-11-12T18:46:00.000', 0, '2026-12-10T12:14:13.020', N'No consigo quien cuide a los chicos.', 566, 1),
        (1000, 535, 622, 1, '2026-11-28T18:24:00.000', 1, NULL, NULL, 532, NULL),
        (1001, 553, 622, 1, '2026-11-28T19:37:00.000', 3, NULL, NULL, 550, NULL),
        (1002, 537, 622, 1, '2026-12-01T13:36:00.000', 1, NULL, NULL, 534, NULL),
        (1003, 565, 622, 1, '2026-12-01T17:20:00.000', 0, NULL, NULL, 562, NULL),
        (1004, 545, 622, 1, '2026-12-05T13:31:00.000', 1, NULL, NULL, 542, NULL),
        (1005, 552, 623, 1, '2026-11-14T11:42:00.000', 3, NULL, NULL, 549, NULL),
        (1006, 539, 623, 1, '2026-11-18T19:32:00.000', 2, NULL, NULL, 536, NULL),
        (1007, 543, 623, 2, '2026-12-01T09:33:00.000', 0, '2026-12-28T07:44:09.170', N'Problemas de salud.', 540, 1),
        (1008, 547, 623, 1, '2026-12-05T11:01:00.000', 0, NULL, NULL, 544, NULL),
        (1009, 563, 623, 1, '2026-12-07T19:30:00.000', 1, NULL, NULL, 560, NULL),
        (1010, 534, 623, 1, '2026-12-08T17:47:00.000', 0, NULL, NULL, 531, NULL),
        (1011, 539, 624, 1, '2026-11-18T09:22:00.000', 3, NULL, NULL, 536, NULL),
        (1012, 543, 624, 1, '2026-11-23T19:07:00.000', 3, NULL, NULL, 540, NULL),
        (1013, 534, 624, 1, '2026-11-27T19:53:00.000', 0, NULL, NULL, 531, NULL),
        (1014, 563, 624, 1, '2026-12-01T19:48:00.000', 1, NULL, NULL, 560, NULL),
        (1015, 552, 624, 1, '2026-12-07T19:35:00.000', 0, NULL, NULL, 549, NULL),
        (1016, 553, 625, 1, '2026-11-27T13:54:00.000', 3, NULL, NULL, 550, NULL),
        (1017, 544, 625, 2, '2026-12-02T17:47:00.000', 0, '2026-12-07T18:14:13.020', N'Cambio de planes familiares.', 541, 1),
        (1018, 567, 625, 1, '2026-12-05T09:53:00.000', 0, NULL, NULL, 564, NULL),
        (1019, 569, 625, 1, '2026-12-05T12:53:00.000', 2, NULL, NULL, 566, NULL),
        (1020, 564, 625, 1, '2026-12-05T13:59:00.000', 1, NULL, NULL, 561, NULL),
        (1021, 537, 625, 1, '2026-12-08T20:14:13.020', 0, NULL, NULL, 534, NULL),
        (1022, 550, 626, 1, '2026-12-05T12:26:00.000', 1, NULL, NULL, 547, NULL),
        (1023, 548, 626, 1, '2026-12-07T09:05:00.000', 0, NULL, NULL, 545, NULL),
        (1024, 568, 626, 1, '2026-12-09T09:21:00.000', 0, NULL, NULL, 565, NULL),
        (1025, 559, 626, 1, '2026-12-09T15:46:00.000', 1, NULL, NULL, 556, NULL),
        (1026, 560, 626, 1, '2026-12-27T17:15:00.000', 0, NULL, NULL, 557, NULL),
        (1027, 549, 626, 2, '2027-01-13T10:01:00.000', 0, '2027-01-17T17:07:37.187', N'Me equivoqué de fecha al reservar.', 546, 0),
        (1028, 557, 627, 2, '2026-11-22T09:17:00.000', 1, '2026-12-08T15:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 554, 1),
        (1029, 556, 627, 2, '2026-11-22T16:34:00.000', 1, '2026-12-08T15:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 553, 1),
        (1030, 566, 627, 2, '2026-12-08T03:00:00.000', 1, '2026-12-08T15:00:00.000', N'Cancelación de la experiencia: Enfermedad del instructor a cargo.', 563, 1),
        (1031, 569, 628, 1, '2026-11-23T19:01:00.000', 0, NULL, NULL, 566, NULL),
        (1032, 565, 628, 1, '2026-11-26T18:49:00.000', 3, NULL, NULL, 562, NULL),
        (1033, 536, 628, 1, '2026-12-02T10:26:00.000', 1, NULL, NULL, 533, NULL),
        (1034, 553, 629, 1, '2026-11-24T19:17:00.000', 1, NULL, NULL, 550, NULL),
        (1035, 554, 629, 1, '2027-01-11T14:31:00.000', 0, NULL, NULL, 551, NULL),
        (1036, 561, 629, 1, '2027-01-21T17:21:00.000', 0, NULL, NULL, 558, NULL),
        (1037, 557, 630, 1, '2026-11-29T17:53:00.000', 2, NULL, NULL, 554, NULL),
        (1038, 556, 630, 1, '2026-11-30T10:59:00.000', 0, NULL, NULL, 553, NULL),
        (1039, 570, 630, 1, '2026-12-09T12:20:00.000', 0, NULL, NULL, 567, NULL),
        (1040, 566, 630, 1, '2026-12-10T15:34:00.000', 0, NULL, NULL, 563, NULL),
        (1041, 546, 630, 1, '2026-12-30T18:33:00.000', 0, NULL, NULL, 543, NULL),
        (1042, 558, 630, 1, '2027-01-06T14:13:00.000', 0, NULL, NULL, 555, NULL),
        (1043, 555, 630, 1, '2027-01-13T09:52:00.000', 0, NULL, NULL, 552, NULL),
        (1044, 565, 631, 1, '2026-12-02T18:20:00.000', 2, NULL, NULL, 562, NULL),
        (1045, 571, 631, 2, '2027-01-04T09:02:00.000', 0, '2027-01-22T07:42:51.670', N'No consigo quien cuide a los chicos.', 568, 1),
        (1046, 541, 631, 1, '2027-01-16T17:54:00.000', 0, NULL, NULL, 538, NULL),
        (1047, 537, 631, 1, '2027-01-24T10:40:00.000', 1, NULL, NULL, 534, NULL),
        (1048, 549, 632, 1, '2027-01-03T15:21:00.000', 0, NULL, NULL, 546, NULL),
        (1049, 560, 632, 1, '2027-01-13T11:30:00.000', 0, NULL, NULL, 557, NULL),
        (1050, 559, 632, 1, '2027-01-16T12:26:00.000', 1, NULL, NULL, 556, NULL),
        (1051, 568, 632, 1, '2027-01-20T14:13:00.000', 1, NULL, NULL, 565, NULL),
        (1052, 565, 633, 1, '2026-12-06T16:15:00.000', 2, NULL, NULL, 562, NULL),
        (1053, 570, 634, 1, '2026-12-05T16:22:00.000', 0, NULL, NULL, 567, NULL),
        (1054, 556, 634, 1, '2026-12-09T15:35:00.000', 1, NULL, NULL, 553, NULL),
        (1055, 557, 634, 1, '2026-12-10T12:12:00.000', 3, NULL, NULL, 554, NULL),
        (1056, 546, 634, 1, '2027-01-07T12:10:00.000', 0, NULL, NULL, 543, NULL),
        (1057, 555, 634, 1, '2027-01-14T09:47:00.000', 0, NULL, NULL, 552, NULL),
        (1058, 558, 634, 1, '2027-01-18T14:54:00.000', 0, NULL, NULL, 555, NULL),
        (1059, 547, 635, 1, '2026-12-03T13:11:00.000', 1, NULL, NULL, 544, NULL),
        (1060, 552, 635, 1, '2026-12-05T13:06:00.000', 1, NULL, NULL, 549, NULL),
        (1061, 539, 635, 1, '2026-12-06T15:15:00.000', 0, NULL, NULL, 536, NULL),
        (1062, 563, 635, 1, '2026-12-23T17:30:00.000', 0, NULL, NULL, 560, NULL),
        (1063, 536, 636, 1, '2026-12-04T09:51:00.000', 0, NULL, NULL, 533, NULL),
        (1064, 564, 636, 1, '2027-01-02T09:16:00.000', 1, NULL, NULL, 561, NULL),
        (1065, 537, 636, 1, '2027-01-24T11:25:00.000', 1, NULL, NULL, 534, NULL),
        (1066, 545, 636, 1, '2027-01-29T10:41:00.000', 1, NULL, NULL, 542, NULL),
        (1067, 570, 637, 2, '2026-12-04T18:49:00.000', 1, '2027-02-02T06:03:42.727', N'Superposición con otro compromiso.', 567, 0),
        (1068, 557, 637, 1, '2026-12-08T15:18:00.000', 3, NULL, NULL, 554, NULL),
        (1069, 556, 637, 1, '2026-12-09T17:32:00.000', 0, NULL, NULL, 553, NULL),
        (1070, 566, 637, 1, '2027-01-17T13:20:00.000', 1, NULL, NULL, 563, NULL),
        (1071, 559, 638, 1, '2026-12-22T18:50:00.000', 0, NULL, NULL, 556, NULL),
        (1072, 568, 638, 1, '2026-12-28T11:03:00.000', 0, NULL, NULL, 565, NULL),
        (1073, 548, 638, 1, '2027-01-04T16:04:00.000', 0, NULL, NULL, 545, NULL),
        (1074, 550, 638, 1, '2027-01-07T14:15:00.000', 0, NULL, NULL, 547, NULL),
        (1075, 560, 638, 1, '2027-01-30T17:29:00.000', 0, NULL, NULL, 557, NULL),
        (1076, 549, 638, 1, '2027-02-04T19:58:00.000', 0, NULL, NULL, 546, NULL),
        (1077, 547, 639, 1, '2026-12-10T13:05:00.000', 0, NULL, NULL, 544, NULL),
        (1078, 534, 639, 1, '2026-12-10T13:39:00.000', 2, NULL, NULL, 531, NULL),
        (1079, 539, 639, 1, '2026-12-10T15:38:00.000', 1, NULL, NULL, 536, NULL),
        (1080, 543, 639, 1, '2026-12-10T17:14:13.020', 3, NULL, NULL, 540, NULL),
        (1081, 563, 639, 1, '2027-02-02T17:27:00.000', 1, NULL, NULL, 560, NULL),
        (1082, 551, 640, 2, '2026-12-10T17:14:13.020', 0, '2027-01-22T04:07:16.513', N'Cambio de planes familiares.', 548, 1),
        (1083, 542, 640, 1, '2026-12-25T09:31:00.000', 1, NULL, NULL, 539, NULL),
        (1084, 538, 640, 1, '2027-01-12T12:38:00.000', 0, NULL, NULL, 535, NULL),
        (1085, 540, 640, 1, '2027-02-03T11:57:00.000', 0, NULL, NULL, 537, NULL),
        (1086, 543, 641, 1, '2026-12-25T17:04:00.000', 3, NULL, NULL, 540, NULL),
        (1087, 539, 641, 1, '2027-01-09T17:48:00.000', 2, NULL, NULL, 536, NULL),
        (1088, 547, 641, 1, '2027-01-30T12:31:00.000', 0, NULL, NULL, 544, NULL),
        (1089, 557, 642, 1, '2026-12-20T12:50:00.000', 0, NULL, NULL, 554, NULL),
        (1090, 570, 642, 1, '2027-01-03T10:16:00.000', 2, NULL, NULL, 567, NULL),
        (1091, 555, 642, 1, '2027-01-19T15:11:00.000', 0, NULL, NULL, 552, NULL),
        (1092, 556, 642, 1, '2027-01-22T14:08:00.000', 0, NULL, NULL, 553, NULL),
        (1093, 566, 642, 1, '2027-01-23T17:08:00.000', 1, NULL, NULL, 563, NULL),
        (1094, 558, 642, 1, '2027-02-01T19:50:00.000', 0, NULL, NULL, 555, NULL),
        (1095, 546, 642, 1, '2027-02-08T14:15:00.000', 0, NULL, NULL, 543, NULL),
        (1096, 553, 643, 1, '2027-01-07T19:02:00.000', 2, NULL, NULL, 550, NULL),
        (1097, 554, 643, 1, '2027-01-23T16:25:00.000', 0, NULL, NULL, 551, NULL),
        (1098, 562, 643, 1, '2027-02-05T19:52:00.000', 1, NULL, NULL, 559, NULL),
        (1099, 553, 644, 1, '2026-12-16T15:03:00.000', 2, NULL, NULL, 550, NULL),
        (1100, 536, 644, 1, '2026-12-18T10:49:00.000', 0, NULL, NULL, 533, NULL),
        (1101, 545, 644, 1, '2027-01-13T14:03:00.000', 0, NULL, NULL, 542, NULL),
        (1102, 541, 644, 2, '2027-01-15T13:25:00.000', 0, '2027-02-11T23:23:24.240', N'Me equivoqué de fecha al reservar.', 538, 1),
        (1103, 561, 644, 1, '2027-01-18T11:40:00.000', 0, NULL, NULL, 558, NULL),
        (1104, 569, 644, 1, '2027-01-19T10:43:00.000', 0, NULL, NULL, 566, NULL),
        (1105, 537, 644, 2, '2027-01-23T16:31:00.000', 1, '2027-02-14T11:37:32.393', N'Cambio de planes familiares.', 534, 0),
        (1106, 565, 644, 1, '2027-01-27T13:06:00.000', 1, NULL, NULL, 562, NULL),
        (1107, 562, 644, 1, '2027-01-29T11:25:00.000', 0, NULL, NULL, 559, NULL),
        (1108, 567, 644, 1, '2027-02-07T13:26:00.000', 1, NULL, NULL, 564, NULL),
        (1109, 535, 644, 1, '2027-02-09T18:11:00.000', 1, NULL, NULL, 532, NULL),
        (1110, 554, 644, 1, '2027-02-10T17:52:00.000', 0, NULL, NULL, 551, NULL),
        (1111, 544, 644, 1, '2027-02-11T13:50:00.000', 0, NULL, NULL, 541, NULL),
        (1112, 571, 644, 1, '2027-02-12T13:49:00.000', 0, NULL, NULL, 568, NULL),
        (1113, 569, 645, 1, '2026-12-23T12:00:00.000', 1, NULL, NULL, 566, NULL),
        (1114, 565, 645, 1, '2026-12-24T12:35:00.000', 3, NULL, NULL, 562, NULL),
        (1115, 537, 645, 1, '2027-01-24T14:28:00.000', 0, NULL, NULL, 534, NULL),
        (1116, 541, 645, 1, '2027-01-26T15:29:00.000', 0, NULL, NULL, 538, NULL),
        (1117, 562, 645, 2, '2027-01-28T14:31:00.000', 1, '2027-02-17T20:44:21.217', N'Problemas de salud.', 559, 0),
        (1118, 554, 645, 1, '2027-02-03T13:24:00.000', 0, NULL, NULL, 551, NULL),
        (1119, 564, 645, 1, '2027-02-08T18:47:00.000', 1, NULL, NULL, 561, NULL),
        (1120, 557, 646, 1, '2027-01-04T18:00:00.000', 0, NULL, NULL, 554, NULL),
        (1121, 558, 646, 1, '2027-01-20T09:48:00.000', 0, NULL, NULL, 555, NULL),
        (1122, 566, 646, 1, '2027-01-30T19:40:00.000', 1, NULL, NULL, 563, NULL),
        (1123, 555, 646, 1, '2027-02-07T10:38:00.000', 0, NULL, NULL, 552, NULL),
        (1124, 556, 646, 1, '2027-02-07T12:38:00.000', 0, NULL, NULL, 553, NULL),
        (1125, 546, 646, 1, '2027-02-12T10:28:00.000', 0, NULL, NULL, 543, NULL),
        (1126, 570, 646, 1, '2027-02-13T12:37:00.000', 0, NULL, NULL, 567, NULL),
        (1127, 553, 647, 1, '2026-12-30T10:38:00.000', 1, NULL, NULL, 550, NULL),
        (1128, 567, 647, 1, '2027-01-19T10:21:00.000', 1, NULL, NULL, 564, NULL),
        (1129, 541, 647, 1, '2027-01-26T16:23:00.000', 0, NULL, NULL, 538, NULL),
        (1130, 564, 647, 1, '2027-02-15T12:52:00.000', 0, NULL, NULL, 561, NULL),
        (1131, 551, 648, 1, '2027-01-09T13:36:00.000', 0, NULL, NULL, 548, NULL),
        (1132, 538, 648, 1, '2027-01-31T13:33:00.000', 0, NULL, NULL, 535, NULL),
        (1133, 542, 648, 1, '2027-02-06T16:58:00.000', 0, NULL, NULL, 539, NULL),
        (1134, 540, 648, 1, '2027-02-14T14:30:00.000', 0, NULL, NULL, 537, NULL),
        (1135, 553, 649, 1, '2027-01-09T10:03:00.000', 3, NULL, NULL, 550, NULL),
        (1136, 564, 649, 1, '2027-01-09T11:26:00.000', 1, NULL, NULL, 561, NULL),
        (1137, 565, 649, 1, '2027-01-10T10:58:00.000', 0, NULL, NULL, 562, NULL),
        (1138, 545, 649, 1, '2027-01-29T19:23:00.000', 0, NULL, NULL, 542, NULL),
        (1139, 569, 649, 1, '2027-01-30T13:22:00.000', 3, NULL, NULL, 566, NULL),
        (1140, 554, 649, 1, '2027-02-01T18:12:00.000', 0, NULL, NULL, 551, NULL),
        (1141, 537, 649, 1, '2027-02-19T19:44:00.000', 0, NULL, NULL, 534, NULL),
        (1142, 548, 650, 1, '2027-01-15T15:21:00.000', 1, NULL, NULL, 545, NULL),
        (1143, 568, 650, 1, '2027-01-27T12:36:00.000', 1, NULL, NULL, 565, NULL),
        (1144, 559, 650, 2, '2027-01-31T13:39:00.000', 0, '2027-02-02T03:11:04.397', N'Cambio de planes familiares.', 556, 1),
        (1145, 560, 650, 1, '2027-02-07T10:26:00.000', 0, NULL, NULL, 557, NULL),
        (1146, 550, 650, 1, '2027-02-11T12:02:00.000', 1, NULL, NULL, 547, NULL),
        (1147, 549, 650, 1, '2027-02-20T17:46:00.000', 0, NULL, NULL, 546, NULL),
        (1148, 568, 651, 1, '2027-01-15T17:35:00.000', 1, NULL, NULL, 565, NULL),
        (1149, 548, 651, 1, '2027-01-15T19:09:00.000', 1, NULL, NULL, 545, NULL),
        (1150, 559, 651, 1, '2027-01-20T14:56:00.000', 0, NULL, NULL, 556, NULL),
        (1151, 549, 651, 1, '2027-02-14T13:23:00.000', 0, NULL, NULL, 546, NULL),
        (1152, 560, 651, 2, '2027-02-21T12:51:00.000', 0, '2027-02-24T11:49:39.857', N'Problemas de salud.', 557, 1),
        (1153, 550, 651, 1, '2027-02-25T12:11:00.000', 1, NULL, NULL, 547, NULL),
        (1154, 550, 652, 1, '2027-01-23T09:20:00.000', 1, NULL, NULL, 547, NULL),
        (1155, 559, 652, 1, '2027-02-03T09:34:00.000', 1, NULL, NULL, 556, NULL),
        (1156, 549, 652, 1, '2027-02-17T12:39:00.000', 0, NULL, NULL, 546, NULL),
        (1157, 568, 652, 1, '2027-02-20T13:21:00.000', 1, NULL, NULL, 565, NULL),
        (1158, 560, 652, 1, '2027-02-24T17:22:00.000', 0, NULL, NULL, 557, NULL),
        (1159, 565, 653, 1, '2027-01-07T19:29:00.000', 3, NULL, NULL, 562, NULL),
        (1160, 552, 654, 1, '2027-02-08T16:53:00.000', 3, NULL, NULL, 549, NULL),
        (1161, 563, 654, 1, '2027-02-26T13:21:00.000', 1, NULL, NULL, 560, NULL),
        (1162, 553, 655, 1, '2027-02-03T13:09:00.000', 3, NULL, NULL, 550, NULL),
        (1163, 567, 655, 2, '2027-02-03T17:05:00.000', 0, '2027-02-05T05:55:23.970', N'Problemas de salud.', 564, 1),
        (1164, 564, 655, 1, '2027-02-12T18:14:00.000', 0, NULL, NULL, 561, NULL),
        (1165, 545, 655, 1, '2027-02-14T09:20:00.000', 0, NULL, NULL, 542, NULL),
        (1166, 544, 655, 1, '2027-03-03T18:52:00.000', 1, NULL, NULL, 541, NULL),
        (1167, 571, 655, 1, '2027-03-05T10:07:00.000', 0, NULL, NULL, 568, NULL),
        (1168, 535, 655, 2, '2027-03-05T16:09:00.000', 1, '2027-03-11T23:56:13.033', N'Viaje de trabajo imprevisto.', 532, 1),
        (1169, 537, 655, 1, '2027-03-08T10:36:00.000', 1, NULL, NULL, 534, NULL),
        (1170, 569, 655, 1, '2027-03-11T09:37:00.000', 3, NULL, NULL, 566, NULL),
        (1171, 541, 655, 1, '2027-03-11T19:24:00.000', 0, NULL, NULL, 538, NULL),
        (1172, 570, 656, 1, '2027-01-18T12:03:00.000', 3, NULL, NULL, 567, NULL),
        (1173, 566, 656, 1, '2027-02-12T19:00:00.000', 0, NULL, NULL, 563, NULL),
        (1174, 555, 656, 1, '2027-02-15T19:56:00.000', 0, NULL, NULL, 552, NULL),
        (1175, 557, 656, 1, '2027-02-21T11:18:00.000', 0, NULL, NULL, 554, NULL),
        (1176, 558, 656, 1, '2027-02-27T14:56:00.000', 0, NULL, NULL, 555, NULL),
        (1177, 546, 656, 2, '2027-03-07T14:39:00.000', 0, '2027-03-15T12:31:48.707', N'Superposición con otro compromiso.', 543, 0),
        (1178, 556, 656, 1, '2027-03-12T16:32:00.000', 1, NULL, NULL, 553, NULL),
        (1179, 553, 657, 1, '2027-01-31T14:28:00.000', 3, NULL, NULL, 550, NULL),
        (1180, 561, 657, 1, '2027-02-26T09:16:00.000', 0, NULL, NULL, 558, NULL),
        (1181, 571, 657, 1, '2027-03-11T15:07:00.000', 0, NULL, NULL, 568, NULL),
        (1182, 541, 657, 1, '2027-03-14T11:14:00.000', 0, NULL, NULL, 538, NULL),
        (1183, 556, 658, 1, '2027-02-04T09:12:00.000', 3, NULL, NULL, 553, NULL),
        (1184, 566, 658, 1, '2027-02-06T18:43:00.000', 0, NULL, NULL, 563, NULL),
        (1185, 570, 658, 1, '2027-02-09T14:31:00.000', 1, NULL, NULL, 567, NULL),
        (1186, 555, 658, 1, '2027-02-28T10:36:00.000', 0, NULL, NULL, 552, NULL),
        (1187, 558, 658, 1, '2027-03-04T13:32:00.000', 0, NULL, NULL, 555, NULL),
        (1188, 546, 658, 1, '2027-03-15T19:18:00.000', 0, NULL, NULL, 543, NULL),
        (1189, 557, 658, 1, '2027-03-17T10:04:00.000', 0, NULL, NULL, 554, NULL),
        (1190, 548, 659, 1, '2027-02-04T19:26:00.000', 1, NULL, NULL, 545, NULL),
        (1191, 550, 659, 2, '2027-02-28T10:42:00.000', 1, '2027-03-11T15:14:40.677', N'Superposición con otro compromiso.', 547, 1),
        (1192, 559, 659, 1, '2027-03-06T09:31:00.000', 1, NULL, NULL, 556, NULL),
        (1193, 549, 659, 1, '2027-03-12T11:07:00.000', 0, NULL, NULL, 546, NULL),
        (1194, 560, 659, 2, '2027-03-16T14:50:00.000', 0, '2027-03-18T15:48:27.197', N'Viaje de trabajo imprevisto.', 557, 0),
        (1195, 568, 659, 1, '2027-03-18T18:48:00.000', 1, NULL, NULL, 565, NULL),
        (1196, 550, 660, 1, '2027-02-07T09:13:00.000', 1, NULL, NULL, 547, NULL),
        (1197, 548, 660, 1, '2027-02-17T16:02:00.000', 0, NULL, NULL, 545, NULL),
        (1198, 549, 660, 1, '2027-02-18T13:36:00.000', 0, NULL, NULL, 546, NULL),
        (1199, 559, 660, 2, '2027-02-23T18:34:00.000', 0, '2027-03-19T09:17:55.020', N'Me equivoqué de fecha al reservar.', 556, 0),
        (1200, 568, 660, 1, '2027-03-01T12:24:00.000', 1, NULL, NULL, 565, NULL),
        (1201, 560, 660, 1, '2027-03-03T10:00:00.000', 0, NULL, NULL, 557, NULL),
        (1202, 556, 661, 1, '2027-02-08T16:27:00.000', 3, NULL, NULL, 553, NULL),
        (1203, 558, 661, 1, '2027-03-03T10:14:00.000', 0, NULL, NULL, 555, NULL),
        (1204, 546, 661, 1, '2027-03-05T11:40:00.000', 0, NULL, NULL, 543, NULL),
        (1205, 566, 661, 1, '2027-03-08T11:59:00.000', 1, NULL, NULL, 563, NULL),
        (1206, 539, 662, 1, '2027-02-10T11:28:00.000', 0, NULL, NULL, 536, NULL),
        (1207, 543, 662, 2, '2027-02-15T15:40:00.000', 0, '2027-03-21T03:14:51.750', N'Me equivoqué de fecha al reservar.', 540, 0),
        (1208, 563, 662, 1, '2027-02-20T10:08:00.000', 1, NULL, NULL, 560, NULL),
        (1209, 547, 662, 1, '2027-02-22T17:40:00.000', 0, NULL, NULL, 544, NULL),
        (1210, 552, 662, 1, '2027-02-27T11:21:00.000', 3, NULL, NULL, 549, NULL),
        (1211, 534, 662, 2, '2027-03-04T19:09:00.000', 2, '2027-03-14T11:51:16.323', N'Problemas de salud.', 531, 1),
        (1212, 551, 663, 1, '2027-02-13T11:43:00.000', 0, NULL, NULL, 548, NULL),
        (1213, 540, 663, 1, '2027-03-11T18:05:00.000', 0, NULL, NULL, 537, NULL),
        (1214, 538, 663, 1, '2027-03-18T16:18:00.000', 1, NULL, NULL, 535, NULL),
        (1215, 542, 663, 2, '2027-03-20T10:59:00.000', 0, '2027-03-23T19:44:34.850', N'Superposición con otro compromiso.', 539, 0),
        (1216, 542, 664, 1, '2027-03-05T17:53:00.000', 0, NULL, NULL, 539, NULL),
        (1217, 551, 664, 1, '2027-03-07T15:01:00.000', 2, NULL, NULL, 548, NULL),
        (1218, 538, 664, 1, '2027-03-20T18:50:00.000', 1, NULL, NULL, 535, NULL),
        (1219, 540, 664, 1, '2027-03-25T12:36:00.000', 0, NULL, NULL, 537, NULL),
        (1220, 565, 665, 1, '2027-02-22T18:06:00.000', 3, NULL, NULL, 562, NULL),
        (1221, 563, 666, 1, '2027-02-14T15:32:00.000', 1, NULL, NULL, 560, NULL),
        (1222, 534, 666, 1, '2027-03-05T18:11:00.000', 3, NULL, NULL, 531, NULL),
        (1223, 552, 666, 1, '2027-03-12T17:16:00.000', 3, NULL, NULL, 549, NULL),
        (1224, 569, 667, 1, '2027-01-29T15:54:00.000', 0, NULL, NULL, 566, NULL),
        (1225, 564, 667, 1, '2027-02-21T19:18:00.000', 0, NULL, NULL, 561, NULL),
        (1226, 567, 667, 1, '2027-02-23T10:59:00.000', 0, NULL, NULL, 564, NULL),
        (1227, 535, 667, 1, '2027-03-03T12:56:00.000', 1, NULL, NULL, 532, NULL),
        (1228, 554, 667, 1, '2027-03-05T15:59:00.000', 0, NULL, NULL, 551, NULL),
        (1229, 562, 667, 1, '2027-03-07T12:38:00.000', 0, NULL, NULL, 559, NULL),
        (1230, 536, 667, 1, '2027-03-10T15:10:00.000', 0, NULL, NULL, 533, NULL),
        (1231, 544, 667, 1, '2027-03-10T15:12:00.000', 1, NULL, NULL, 541, NULL),
        (1232, 545, 667, 1, '2027-03-17T09:17:00.000', 1, NULL, NULL, 542, NULL),
        (1233, 541, 667, 1, '2027-03-21T16:33:00.000', 0, NULL, NULL, 538, NULL),
        (1234, 553, 667, 1, '2027-03-23T16:00:00.000', 3, NULL, NULL, 550, NULL),
        (1235, 565, 668, 1, '2027-02-15T12:52:00.000', 3, NULL, NULL, 562, NULL),
        (1236, 535, 668, 1, '2027-02-17T14:21:00.000', 1, NULL, NULL, 532, NULL),
        (1237, 545, 668, 1, '2027-03-01T10:16:00.000', 0, NULL, NULL, 542, NULL),
        (1238, 567, 668, 1, '2027-03-01T17:55:00.000', 0, NULL, NULL, 564, NULL),
        (1239, 554, 668, 1, '2027-03-06T15:55:00.000', 0, NULL, NULL, 551, NULL),
        (1240, 561, 668, 1, '2027-03-11T19:16:00.000', 0, NULL, NULL, 558, NULL),
        (1241, 569, 668, 1, '2027-03-28T11:45:00.000', 2, NULL, NULL, 566, NULL),
        (1242, 537, 668, 1, '2027-03-29T17:48:00.000', 1, NULL, NULL, 534, NULL),
        (1243, 556, 669, 1, '2027-01-31T11:57:00.000', 0, NULL, NULL, 553, NULL),
        (1244, 555, 669, 1, '2027-03-05T17:10:00.000', 0, NULL, NULL, 552, NULL),
        (1245, 566, 669, 2, '2027-03-14T17:37:00.000', 0, '2027-04-01T02:31:25.613', N'Cambio de planes familiares.', 563, 0),
        (1246, 546, 669, 1, '2027-03-15T15:24:00.000', 0, NULL, NULL, 543, NULL),
        (1247, 558, 669, 1, '2027-03-19T14:00:00.000', 0, NULL, NULL, 555, NULL),
        (1248, 557, 669, 1, '2027-03-19T15:40:00.000', 0, NULL, NULL, 554, NULL),
        (1249, 570, 669, 1, '2027-03-21T18:44:00.000', 3, NULL, NULL, 567, NULL),
        (1250, 568, 670, 1, '2027-03-06T18:18:00.000', 1, NULL, NULL, 565, NULL),
        (1251, 548, 671, 1, '2027-02-22T18:56:00.000', 0, NULL, NULL, 545, NULL),
        (1252, 550, 671, 2, '2027-03-04T14:59:00.000', 1, '2027-03-14T08:23:12.410', N'Cambio de planes familiares.', 547, 1),
        (1253, 549, 671, 1, '2027-03-05T15:17:00.000', 0, NULL, NULL, 546, NULL),
        (1254, 560, 671, 1, '2027-03-08T16:45:00.000', 0, NULL, NULL, 557, NULL),
        (1255, 568, 671, 1, '2027-03-20T17:21:00.000', 1, NULL, NULL, 565, NULL),
        (1256, 559, 671, 1, '2027-04-02T12:10:00.000', 0, NULL, NULL, 556, NULL),
        (1257, 543, 672, 2, '2027-02-08T12:08:00.000', 2, '2027-04-08T18:48:23.887', N'Me equivoqué de fecha al reservar.', 540, 0),
        (1258, 547, 672, 1, '2027-02-25T14:09:00.000', 0, NULL, NULL, 544, NULL),
        (1259, 552, 672, 1, '2027-03-21T11:33:00.000', 0, NULL, NULL, 549, NULL),
        (1260, 539, 672, 1, '2027-03-31T10:46:00.000', 1, NULL, NULL, 536, NULL),
        (1261, 563, 672, 2, '2027-04-02T11:31:00.000', 1, '2027-04-09T06:52:04.103', N'Superposición con otro compromiso.', 560, 0),
        (1262, 542, 673, 1, '2027-02-25T19:14:00.000', 1, NULL, NULL, 539, NULL),
        (1263, 551, 673, 1, '2027-03-06T16:22:00.000', 0, NULL, NULL, 548, NULL),
        (1264, 538, 673, 1, '2027-03-24T18:43:00.000', 1, NULL, NULL, 535, NULL),
        (1265, 540, 673, 1, '2027-04-07T19:17:00.000', 0, NULL, NULL, 537, NULL),
        (1266, 536, 674, 1, '2027-02-12T14:07:00.000', 0, NULL, NULL, 533, NULL),
        (1267, 535, 674, 1, '2027-03-07T09:53:00.000', 0, NULL, NULL, 532, NULL),
        (1268, 569, 674, 1, '2027-03-22T12:01:00.000', 2, NULL, NULL, 566, NULL),
        (1269, 554, 674, 1, '2027-03-27T13:29:00.000', 0, NULL, NULL, 551, NULL),
        (1270, 571, 674, 1, '2027-03-31T18:57:00.000', 0, NULL, NULL, 568, NULL),
        (1271, 545, 674, 1, '2027-04-08T09:51:00.000', 1, NULL, NULL, 542, NULL),
        (1272, 564, 675, 1, '2027-03-03T14:51:00.000', 0, NULL, NULL, 561, NULL),
        (1273, 536, 675, 1, '2027-03-16T16:13:00.000', 2, NULL, NULL, 533, NULL),
        (1274, 554, 675, 1, '2027-04-12T11:22:00.000', 0, NULL, NULL, 551, NULL),
        (1275, 567, 675, 1, '2027-04-13T11:36:00.000', 1, NULL, NULL, 564, NULL),
        (1276, 535, 675, 1, '2027-04-13T18:30:00.000', 1, NULL, NULL, 532, NULL),
        (1277, 556, 676, 1, '2027-03-12T18:10:00.000', 0, NULL, NULL, 553, NULL),
        (1278, 566, 676, 1, '2027-03-14T18:44:00.000', 1, NULL, NULL, 563, NULL),
        (1279, 558, 676, 1, '2027-03-22T19:43:00.000', 0, NULL, NULL, 555, NULL),
        (1280, 555, 676, 2, '2027-03-25T11:39:00.000', 0, '2027-04-16T10:28:06.600', N'Cambio de planes familiares.', 552, 0),
        (1281, 557, 676, 1, '2027-03-30T14:15:00.000', 0, NULL, NULL, 554, NULL),
        (1282, 546, 676, 1, '2027-04-01T14:52:00.000', 0, NULL, NULL, 543, NULL),
        (1283, 570, 676, 1, '2027-04-07T10:54:00.000', 1, NULL, NULL, 567, NULL),
        (1284, 539, 677, 1, '2027-02-24T18:29:00.000', 3, NULL, NULL, 536, NULL),
        (1285, 543, 677, 1, '2027-02-25T13:06:00.000', 0, NULL, NULL, 540, NULL),
        (1286, 547, 677, 1, '2027-02-27T17:37:00.000', 2, NULL, NULL, 544, NULL),
        (1287, 563, 677, 1, '2027-04-15T15:41:00.000', 0, NULL, NULL, 560, NULL),
        (1288, 562, 678, 1, '2027-04-09T11:06:00.000', 1, NULL, NULL, 559, NULL),
        (1289, 537, 678, 1, '2027-04-12T13:29:00.000', 1, NULL, NULL, 534, NULL),
        (1290, 545, 679, 1, '2027-03-11T13:22:00.000', 0, NULL, NULL, 542, NULL),
        (1291, 535, 679, 1, '2027-03-19T10:11:00.000', 1, NULL, NULL, 532, NULL),
        (1292, 553, 679, 1, '2027-03-22T12:44:00.000', 0, NULL, NULL, 550, NULL),
        (1293, 537, 679, 1, '2027-04-01T15:01:00.000', 0, NULL, NULL, 534, NULL),
        (1294, 562, 679, 1, '2027-04-03T14:52:00.000', 1, NULL, NULL, 559, NULL),
        (1295, 536, 679, 1, '2027-04-04T10:04:00.000', 3, NULL, NULL, 533, NULL),
        (1296, 541, 679, 1, '2027-04-13T16:53:00.000', 0, NULL, NULL, 538, NULL),
        (1297, 569, 679, 1, '2027-04-16T13:55:00.000', 2, NULL, NULL, 566, NULL),
        (1298, 554, 679, 1, '2027-04-17T10:53:00.000', 0, NULL, NULL, 551, NULL),
        (1299, 571, 679, 1, '2027-04-17T12:06:00.000', 0, NULL, NULL, 568, NULL),
        (1300, 547, 680, 1, '2027-03-15T10:33:00.000', 3, NULL, NULL, 544, NULL),
        (1301, 534, 680, 1, '2027-03-29T15:21:00.000', 2, NULL, NULL, 531, NULL),
        (1302, 543, 680, 1, '2027-04-18T15:22:00.000', 0, NULL, NULL, 540, NULL),
        (1303, 552, 680, 1, '2027-04-20T10:45:00.000', 2, NULL, NULL, 549, NULL),
        (1304, 551, 681, 1, '2027-03-11T14:46:00.000', 3, NULL, NULL, 548, NULL),
        (1305, 538, 681, 1, '2027-03-25T19:22:00.000', 1, NULL, NULL, 535, NULL),
        (1306, 540, 681, 1, '2027-04-20T14:40:00.000', 0, NULL, NULL, 537, NULL),
        (1307, 570, 682, 1, '2027-03-14T13:37:00.000', 3, NULL, NULL, 567, NULL),
        (1308, 557, 682, 1, '2027-03-23T14:58:00.000', 0, NULL, NULL, 554, NULL),
        (1309, 566, 682, 2, '2027-03-31T19:11:00.000', 0, '2027-04-25T16:33:39.323', N'Superposición con otro compromiso.', 563, 0),
        (1310, 558, 682, 1, '2027-04-13T10:25:00.000', 0, NULL, NULL, 555, NULL),
        (1311, 555, 682, 2, '2027-04-17T17:58:00.000', 0, '2027-04-18T01:07:51.807', N'Cambio de planes familiares.', 552, 1),
        (1312, 546, 682, 1, '2027-04-20T10:59:00.000', 0, NULL, NULL, 543, NULL),
        (1313, 545, 683, 1, '2027-03-16T09:55:00.000', 1, NULL, NULL, 542, NULL),
        (1314, 567, 683, 1, '2027-03-25T13:46:00.000', 1, NULL, NULL, 564, NULL),
        (1315, 564, 683, 1, '2027-03-31T11:42:00.000', 0, NULL, NULL, 561, NULL),
        (1316, 562, 683, 1, '2027-03-31T13:26:00.000', 0, NULL, NULL, 559, NULL),
        (1317, 536, 683, 1, '2027-04-04T10:16:00.000', 3, NULL, NULL, 533, NULL),
        (1318, 541, 683, 1, '2027-04-06T19:21:00.000', 0, NULL, NULL, 538, NULL),
        (1319, 535, 683, 1, '2027-04-07T13:06:00.000', 1, NULL, NULL, 532, NULL),
        (1320, 571, 683, 1, '2027-04-22T15:13:00.000', 0, NULL, NULL, 568, NULL),
        (1321, 569, 683, 1, '2027-04-23T16:34:00.000', 0, NULL, NULL, 566, NULL),
        (1322, 548, 684, 1, '2027-03-31T10:29:00.000', 1, NULL, NULL, 545, NULL),
        (1323, 568, 684, 1, '2027-04-10T09:05:00.000', 1, NULL, NULL, 565, NULL),
        (1324, 550, 684, 1, '2027-04-10T19:45:00.000', 1, NULL, NULL, 547, NULL),
        (1325, 559, 684, 2, '2027-04-11T14:47:00.000', 1, '2027-04-25T00:30:46.300', N'Superposición con otro compromiso.', 556, 1),
        (1326, 560, 684, 1, '2027-04-19T18:16:00.000', 0, NULL, NULL, 557, NULL),
        (1327, 549, 684, 1, '2027-04-23T15:48:00.000', 0, NULL, NULL, 546, NULL),
        (1328, 553, 685, 1, '2027-03-10T12:22:00.000', 2, NULL, NULL, 550, NULL),
        (1329, 567, 685, 1, '2027-03-16T15:15:00.000', 1, NULL, NULL, 564, NULL),
        (1330, 536, 685, 2, '2027-03-24T12:10:00.000', 3, '2027-04-30T12:05:39.287', N'No consigo quien cuide a los chicos.', 533, 0),
        (1331, 565, 685, 1, '2027-03-27T19:12:00.000', 2, NULL, NULL, 562, NULL),
        (1332, 535, 685, 1, '2027-03-31T16:22:00.000', 0, NULL, NULL, 532, NULL),
        (1333, 537, 685, 1, '2027-04-02T13:38:00.000', 1, NULL, NULL, 534, NULL),
        (1334, 544, 685, 1, '2027-04-04T09:42:00.000', 0, NULL, NULL, 541, NULL),
        (1335, 541, 685, 1, '2027-04-05T19:14:00.000', 0, NULL, NULL, 538, NULL),
        (1336, 564, 685, 1, '2027-04-07T12:06:00.000', 0, NULL, NULL, 561, NULL),
        (1337, 545, 685, 1, '2027-04-07T19:48:00.000', 1, NULL, NULL, 542, NULL),
        (1338, 571, 685, 1, '2027-04-10T09:30:00.000', 0, NULL, NULL, 568, NULL),
        (1339, 561, 685, 1, '2027-04-14T11:48:00.000', 0, NULL, NULL, 558, NULL),
        (1340, 562, 685, 1, '2027-04-19T17:02:00.000', 0, NULL, NULL, 559, NULL),
        (1341, 569, 685, 1, '2027-04-19T19:46:00.000', 1, NULL, NULL, 566, NULL),
        (1342, 554, 685, 1, '2027-04-27T11:28:00.000', 0, NULL, NULL, 551, NULL),
        (1343, 568, 686, 1, '2027-04-02T13:47:00.000', 0, NULL, NULL, 565, NULL),
        (1344, 560, 686, 1, '2027-04-04T18:05:00.000', 0, NULL, NULL, 557, NULL),
        (1345, 548, 686, 1, '2027-04-09T18:46:00.000', 1, NULL, NULL, 545, NULL),
        (1346, 550, 686, 2, '2027-04-22T18:20:00.000', 1, '2027-04-25T09:11:42.927', N'Viaje de trabajo imprevisto.', 547, 1),
        (1347, 559, 686, 1, '2027-04-27T16:09:00.000', 0, NULL, NULL, 556, NULL),
        (1348, 549, 686, 1, '2027-04-28T09:50:00.000', 0, NULL, NULL, 546, NULL),
        (1349, 568, 687, 1, '2027-03-20T10:11:00.000', 1, NULL, NULL, 565, NULL),
        (1350, 548, 687, 1, '2027-03-22T14:09:00.000', 1, NULL, NULL, 545, NULL),
        (1351, 559, 687, 1, '2027-04-25T11:38:00.000', 1, NULL, NULL, 556, NULL),
        (1352, 549, 687, 2, '2027-04-29T09:31:00.000', 0, '2027-05-02T00:14:19.727', N'Viaje de trabajo imprevisto.', 546, 0),
        (1353, 560, 687, 1, '2027-04-29T16:37:00.000', 0, NULL, NULL, 557, NULL),
        (1354, 569, 688, 1, '2027-03-13T10:57:00.000', 1, NULL, NULL, 566, NULL),
        (1355, 565, 688, 1, '2027-03-19T09:03:00.000', 0, NULL, NULL, 562, NULL),
        (1356, 567, 688, 1, '2027-03-21T10:01:00.000', 1, NULL, NULL, 564, NULL),
        (1357, 536, 688, 1, '2027-03-26T16:06:00.000', 1, NULL, NULL, 533, NULL),
        (1358, 564, 688, 1, '2027-03-31T09:02:00.000', 0, NULL, NULL, 561, NULL),
        (1359, 545, 688, 1, '2027-04-18T13:16:00.000', 0, NULL, NULL, 542, NULL),
        (1360, 553, 688, 1, '2027-04-19T13:14:00.000', 1, NULL, NULL, 550, NULL),
        (1361, 537, 688, 1, '2027-04-26T10:25:00.000', 0, NULL, NULL, 534, NULL),
        (1362, 541, 688, 1, '2027-04-28T12:53:00.000', 0, NULL, NULL, 538, NULL),
        (1363, 562, 688, 1, '2027-04-30T13:34:00.000', 0, NULL, NULL, 559, NULL),
        (1364, 554, 688, 1, '2027-04-30T16:18:00.000', 0, NULL, NULL, 551, NULL),
        (1365, 552, 689, 1, '2027-03-18T15:01:00.000', 0, NULL, NULL, 549, NULL),
        (1366, 543, 689, 1, '2027-03-29T13:22:00.000', 0, NULL, NULL, 540, NULL),
        (1367, 563, 689, 1, '2027-04-06T12:07:00.000', 1, NULL, NULL, 560, NULL),
        (1368, 547, 689, 1, '2027-04-22T10:47:00.000', 3, NULL, NULL, 544, NULL),
        (1369, 547, 690, 1, '2027-03-21T18:12:00.000', 0, NULL, NULL, 544, NULL),
        (1370, 563, 690, 1, '2027-04-11T09:06:00.000', 1, NULL, NULL, 560, NULL),
        (1371, 539, 690, 1, '2027-04-12T13:14:00.000', 2, NULL, NULL, 536, NULL),
        (1372, 543, 690, 1, '2027-04-16T10:38:00.000', 3, NULL, NULL, 540, NULL),
        (1373, 534, 690, 2, '2027-04-21T15:41:00.000', 2, '2027-05-03T15:37:06.033', N'Problemas de salud.', 531, 1),
        (1374, 552, 690, 1, '2027-04-25T14:50:00.000', 0, NULL, NULL, 549, NULL),
        (1375, 545, 691, 1, '2027-04-04T17:10:00.000', 1, NULL, NULL, 542, NULL),
        (1376, 571, 691, 1, '2027-04-15T11:57:00.000', 0, NULL, NULL, 568, NULL),
        (1377, 567, 691, 1, '2027-04-24T17:50:00.000', 0, NULL, NULL, 564, NULL),
        (1378, 541, 691, 1, '2027-05-09T15:57:00.000', 0, NULL, NULL, 538, NULL),
        (1379, 564, 691, 1, '2027-05-10T15:16:00.000', 0, NULL, NULL, 561, NULL),
        (1380, 535, 691, 1, '2027-05-12T16:18:00.000', 1, NULL, NULL, 532, NULL),
        (1381, 566, 692, 1, '2027-04-08T15:34:00.000', 1, NULL, NULL, 563, NULL),
        (1382, 556, 692, 1, '2027-04-17T13:31:00.000', 3, NULL, NULL, 553, NULL),
        (1383, 546, 692, 1, '2027-04-22T18:30:00.000', 0, NULL, NULL, 543, NULL),
        (1384, 555, 692, 1, '2027-04-25T11:56:00.000', 0, NULL, NULL, 552, NULL),
        (1385, 570, 692, 1, '2027-04-26T11:36:00.000', 1, NULL, NULL, 567, NULL);
    INSERT INTO @res (k, kCli, kExp, Estado, FechaReserva, Inv, FechaCanc, Motivo, kSus, ATiempo) VALUES
        (1386, 557, 692, 1, '2027-04-28T13:18:00.000', 1, NULL, NULL, 554, NULL),
        (1387, 558, 692, 2, '2027-05-05T09:02:00.000', 0, '2027-05-15T11:53:54.377', N'Cambio de planes familiares.', 555, 0),
        (1388, 538, 693, 1, '2027-04-10T11:28:00.000', 0, NULL, NULL, 535, NULL),
        (1389, 542, 693, 1, '2027-04-14T16:57:00.000', 1, NULL, NULL, 539, NULL),
        (1390, 540, 693, 1, '2027-05-08T16:55:00.000', 0, NULL, NULL, 537, NULL),
        (1391, 551, 693, 1, '2027-05-17T11:12:00.000', 3, NULL, NULL, 548, NULL),
        (1392, 566, 694, 1, '2027-04-24T15:40:00.000', 1, NULL, NULL, 563, NULL),
        (1393, 556, 694, 1, '2027-04-27T11:30:00.000', 2, NULL, NULL, 553, NULL),
        (1394, 570, 694, 2, '2027-05-01T12:57:00.000', 2, '2027-05-18T00:49:20.400', N'Superposición con otro compromiso.', 567, 0),
        (1395, 555, 694, 1, '2027-05-04T12:13:00.000', 0, NULL, NULL, 552, NULL),
        (1396, 546, 694, 1, '2027-05-10T12:11:00.000', 0, NULL, NULL, 543, NULL),
        (1397, 558, 694, 2, '2027-05-15T09:49:00.000', 0, '2027-05-17T21:53:23.037', N'Cambio de planes familiares.', 555, 0),
        (1398, 557, 694, 1, '2027-05-19T10:34:00.000', 2, NULL, NULL, 554, NULL),
        (1399, 567, 695, 1, '2027-05-05T11:46:00.000', 1, NULL, NULL, 564, NULL),
        (1400, 543, 696, 1, '2027-04-10T19:40:00.000', 1, NULL, NULL, 540, NULL),
        (1401, 547, 696, 1, '2027-04-11T11:01:00.000', 0, NULL, NULL, 544, NULL),
        (1402, 534, 696, 1, '2027-04-25T16:22:00.000', 1, NULL, NULL, 531, NULL),
        (1403, 563, 696, 1, '2027-04-28T13:13:00.000', 1, NULL, NULL, 560, NULL),
        (1404, 539, 696, 1, '2027-04-30T11:21:00.000', 0, NULL, NULL, 536, NULL),
        (1405, 552, 696, 1, '2027-05-17T14:03:00.000', 1, NULL, NULL, 549, NULL),
        (1406, 553, 697, 1, '2027-04-21T11:19:00.000', 3, NULL, NULL, 550, NULL),
        (1407, 562, 697, 1, '2027-04-29T09:48:00.000', 0, NULL, NULL, 559, NULL),
        (1408, 565, 697, 1, '2027-05-02T11:26:00.000', 0, NULL, NULL, 562, NULL),
        (1409, 569, 697, 2, '2027-05-06T12:43:00.000', 0, '2027-05-22T04:43:58.697', N'Cambio de planes familiares.', 566, 0),
        (1410, 537, 697, 1, '2027-05-07T19:39:00.000', 1, NULL, NULL, 534, NULL),
        (1411, 544, 697, 1, '2027-05-21T14:11:00.000', 1, NULL, NULL, 541, NULL),
        (1412, 535, 698, 1, '2027-04-19T18:25:00.000', 1, NULL, NULL, 532, NULL),
        (1413, 567, 698, 1, '2027-05-12T19:29:00.000', 1, NULL, NULL, 564, NULL),
        (1414, 559, 699, 1, '2027-04-18T09:25:00.000', 1, NULL, NULL, 556, NULL),
        (1415, 550, 699, 2, '2027-04-26T13:13:00.000', 0, '2027-05-08T06:37:50.897', N'Superposición con otro compromiso.', 547, 1),
        (1416, 568, 699, 1, '2027-05-05T17:23:00.000', 0, NULL, NULL, 565, NULL),
        (1417, 560, 699, 1, '2027-05-11T11:37:00.000', 0, NULL, NULL, 557, NULL),
        (1418, 548, 699, 1, '2027-05-17T11:27:00.000', 1, NULL, NULL, 545, NULL),
        (1419, 549, 699, 1, '2027-05-20T16:49:00.000', 0, NULL, NULL, 546, NULL),
        (1420, 556, 700, 1, '2027-03-28T12:18:00.000', 2, NULL, NULL, 553, NULL),
        (1421, 557, 700, 1, '2027-04-01T10:33:00.000', 3, NULL, NULL, 554, NULL),
        (1422, 570, 700, 1, '2027-04-19T10:25:00.000', 2, NULL, NULL, 567, NULL),
        (1423, 566, 700, 2, '2027-05-06T18:56:00.000', 1, '2027-05-14T07:26:33.447', N'Me equivoqué de fecha al reservar.', 563, 1),
        (1424, 555, 700, 1, '2027-05-14T10:25:00.000', 0, NULL, NULL, 552, NULL),
        (1425, 564, 701, 1, '2027-04-16T16:41:00.000', 0, NULL, NULL, 561, NULL),
        (1426, 545, 701, 1, '2027-04-20T10:40:00.000', 0, NULL, NULL, 542, NULL),
        (1427, 544, 701, 1, '2027-04-22T15:25:00.000', 0, NULL, NULL, 541, NULL),
        (1428, 562, 701, 1, '2027-05-03T17:55:00.000', 1, NULL, NULL, 559, NULL),
        (1429, 571, 701, 1, '2027-05-04T13:43:00.000', 0, NULL, NULL, 568, NULL),
        (1430, 536, 701, 1, '2027-05-10T19:02:00.000', 0, NULL, NULL, 533, NULL),
        (1431, 569, 701, 1, '2027-05-14T18:25:00.000', 2, NULL, NULL, 566, NULL),
        (1432, 561, 701, 1, '2027-05-19T12:22:00.000', 0, NULL, NULL, 558, NULL),
        (1433, 541, 701, 1, '2027-05-28T13:52:00.000', 0, NULL, NULL, 538, NULL),
        (1434, 538, 702, 1, '2027-04-21T14:13:00.000', 1, NULL, NULL, 535, NULL),
        (1435, 551, 702, 1, '2027-05-02T12:07:00.000', 1, NULL, NULL, 548, NULL),
        (1436, 563, 703, 1, '2027-04-24T17:32:00.000', 1, NULL, NULL, 560, NULL),
        (1437, 543, 703, 1, '2027-05-25T11:47:00.000', 0, NULL, NULL, 540, NULL),
        (1438, 552, 704, 2, '2027-04-19T12:04:00.000', 3, '2027-05-18T11:04:29.683', N'Me equivoqué de fecha al reservar.', 549, 1),
        (1439, 543, 704, 1, '2027-05-08T17:53:00.000', 0, NULL, NULL, 540, NULL),
        (1440, 539, 704, 1, '2027-05-09T18:20:00.000', 1, NULL, NULL, 536, NULL),
        (1441, 534, 704, 1, '2027-05-18T16:31:00.000', 1, NULL, NULL, 531, NULL),
        (1442, 563, 704, 1, '2027-05-27T13:39:00.000', 0, NULL, NULL, 560, NULL),
        (1443, 568, 705, 1, '2027-04-22T14:53:00.000', 0, NULL, NULL, 565, NULL),
        (1444, 550, 705, 1, '2027-05-11T19:51:00.000', 1, NULL, NULL, 547, NULL),
        (1445, 548, 705, 1, '2027-05-19T14:47:00.000', 0, NULL, NULL, 545, NULL),
        (1446, 560, 705, 1, '2027-05-25T15:05:00.000', 0, NULL, NULL, 557, NULL),
        (1447, 549, 705, 1, '2027-05-26T10:18:00.000', 0, NULL, NULL, 546, NULL),
        (1448, 565, 706, 1, '2027-04-12T18:40:00.000', 2, NULL, NULL, 562, NULL),
        (1449, 564, 706, 1, '2027-05-09T13:56:00.000', 0, NULL, NULL, 561, NULL),
        (1450, 569, 706, 1, '2027-05-10T13:12:00.000', 1, NULL, NULL, 566, NULL),
        (1451, 553, 706, 1, '2027-05-26T09:27:00.000', 0, NULL, NULL, 550, NULL),
        (1452, 541, 706, 1, '2027-05-26T19:09:00.000', 0, NULL, NULL, 538, NULL),
        (1453, 544, 706, 1, '2027-05-29T18:58:00.000', 0, NULL, NULL, 541, NULL),
        (1454, 554, 706, 1, '2027-05-30T17:45:00.000', 0, NULL, NULL, 551, NULL),
        (1455, 536, 707, 1, '2027-05-05T10:56:00.000', 2, NULL, NULL, 533, NULL),
        (1456, 545, 707, 1, '2027-05-20T14:37:00.000', 1, NULL, NULL, 542, NULL),
        (1457, 554, 707, 1, '2027-05-26T17:38:00.000', 0, NULL, NULL, 551, NULL),
        (1458, 557, 708, 1, '2027-04-15T11:45:00.000', 0, NULL, NULL, 554, NULL),
        (1459, 556, 708, 1, '2027-05-02T19:07:00.000', 3, NULL, NULL, 553, NULL),
        (1460, 566, 708, 1, '2027-05-13T10:41:00.000', 0, NULL, NULL, 563, NULL),
        (1461, 558, 708, 1, '2027-05-17T11:47:00.000', 0, NULL, NULL, 555, NULL),
        (1462, 570, 708, 1, '2027-05-24T13:22:00.000', 3, NULL, NULL, 567, NULL),
        (1463, 546, 708, 1, '2027-06-01T19:56:00.000', 0, NULL, NULL, 543, NULL),
        (1464, 555, 708, 2, '2027-06-06T14:47:00.000', 0, '2027-06-10T01:33:28.857', N'Me equivoqué de fecha al reservar.', 552, 1),
        (1465, 568, 709, 1, '2027-05-08T14:22:00.000', 0, NULL, NULL, 565, NULL),
        (1466, 548, 709, 1, '2027-05-23T17:30:00.000', 1, NULL, NULL, 545, NULL),
        (1467, 550, 709, 1, '2027-05-23T19:52:00.000', 1, NULL, NULL, 547, NULL),
        (1468, 559, 709, 1, '2027-05-29T19:24:00.000', 1, NULL, NULL, 556, NULL),
        (1469, 556, 710, 1, '2027-04-16T12:16:00.000', 0, NULL, NULL, 553, NULL),
        (1470, 570, 710, 1, '2027-04-27T12:52:00.000', 3, NULL, NULL, 567, NULL),
        (1471, 557, 710, 1, '2027-05-04T11:22:00.000', 2, NULL, NULL, 554, NULL),
        (1472, 558, 710, 1, '2027-05-16T18:06:00.000', 0, NULL, NULL, 555, NULL),
        (1473, 566, 710, 1, '2027-05-23T17:21:00.000', 0, NULL, NULL, 563, NULL),
        (1474, 555, 710, 2, '2027-05-31T09:02:00.000', 0, '2027-06-04T10:06:24.390', N'Problemas de salud.', 552, 1),
        (1475, 546, 710, 1, '2027-06-01T19:46:00.000', 0, NULL, NULL, 543, NULL),
        (1476, 559, 711, 1, '2027-05-15T18:11:00.000', 1, NULL, NULL, 556, NULL),
        (1477, 550, 711, 2, '2027-05-17T12:54:00.000', 1, '2027-06-04T09:47:10.100', N'Cambio de planes familiares.', 547, 1),
        (1478, 548, 711, 1, '2027-05-20T13:49:00.000', 1, NULL, NULL, 545, NULL),
        (1479, 560, 711, 1, '2027-05-25T17:19:00.000', 0, NULL, NULL, 557, NULL),
        (1480, 549, 711, 1, '2027-06-08T17:32:00.000', 0, NULL, NULL, 546, NULL),
        (1481, 568, 711, 1, '2027-06-10T13:45:00.000', 0, NULL, NULL, 565, NULL),
        (1482, 536, 712, 1, '2027-05-08T15:42:00.000', 3, NULL, NULL, 533, NULL),
        (1483, 569, 712, 1, '2027-05-18T13:45:00.000', 0, NULL, NULL, 566, NULL),
        (1484, 544, 712, 1, '2027-05-21T13:10:00.000', 0, NULL, NULL, 541, NULL),
        (1485, 545, 712, 1, '2027-05-28T14:12:00.000', 0, NULL, NULL, 542, NULL),
        (1486, 553, 712, 1, '2027-06-06T14:46:00.000', 0, NULL, NULL, 550, NULL),
        (1487, 551, 713, 2, '2027-05-08T17:34:00.000', 2, '2027-06-12T16:44:27.527', N'Me equivoqué de fecha al reservar.', 548, 1),
        (1488, 538, 713, 1, '2027-05-17T09:20:00.000', 1, NULL, NULL, 535, NULL),
        (1489, 542, 713, 1, '2027-05-28T10:45:00.000', 0, NULL, NULL, 539, NULL),
        (1490, 540, 713, 1, '2027-06-03T14:17:00.000', 0, NULL, NULL, 537, NULL),
        (1491, 539, 714, 1, '2027-04-27T10:19:00.000', 3, NULL, NULL, 536, NULL),
        (1492, 552, 714, 1, '2027-05-13T14:25:00.000', 0, NULL, NULL, 549, NULL),
        (1493, 534, 714, 2, '2027-05-19T18:29:00.000', 2, '2027-05-26T20:10:02.220', N'Viaje de trabajo imprevisto.', 531, 1),
        (1494, 543, 714, 1, '2027-05-31T17:20:00.000', 2, NULL, NULL, 540, NULL),
        (1495, 563, 714, 1, '2027-06-02T16:02:00.000', 0, NULL, NULL, 560, NULL),
        (1496, 547, 714, 1, '2027-06-04T14:56:00.000', 1, NULL, NULL, 544, NULL),
        (1497, 553, 715, 1, '2027-06-09T09:03:00.000', 3, NULL, NULL, 550, NULL),
        (1498, 565, 715, 1, '2027-06-12T09:37:00.000', 2, NULL, NULL, 562, NULL),
        (1499, 556, 716, 1, '2027-05-19T13:59:00.000', 0, NULL, NULL, 553, NULL),
        (1500, 555, 716, 1, '2027-05-24T12:52:00.000', 0, NULL, NULL, 552, NULL),
        (1501, 566, 716, 1, '2027-06-01T19:29:00.000', 1, NULL, NULL, 563, NULL),
        (1502, 557, 716, 1, '2027-06-10T18:00:00.000', 3, NULL, NULL, 554, NULL),
        (1503, 536, 717, 1, '2027-04-26T13:18:00.000', 3, NULL, NULL, 533, NULL),
        (1504, 544, 717, 1, '2027-05-18T10:35:00.000', 1, NULL, NULL, 541, NULL),
        (1505, 567, 717, 1, '2027-05-30T14:53:00.000', 0, NULL, NULL, 564, NULL),
        (1506, 537, 717, 1, '2027-05-30T19:41:00.000', 0, NULL, NULL, 534, NULL),
        (1507, 545, 717, 1, '2027-06-10T19:16:00.000', 1, NULL, NULL, 542, NULL),
        (1508, 571, 717, 1, '2027-06-10T19:29:00.000', 0, NULL, NULL, 568, NULL),
        (1509, 561, 717, 1, '2027-06-11T19:46:00.000', 0, NULL, NULL, 558, NULL),
        (1510, 569, 717, 2, '2027-06-23T10:56:00.000', 3, '2027-06-25T03:10:21.367', N'Superposición con otro compromiso.', 566, 0),
        (1511, 535, 717, 1, '2027-06-25T13:17:00.000', 1, NULL, NULL, 532, NULL),
        (1512, 553, 718, 1, '2027-05-07T11:29:00.000', 0, NULL, NULL, 550, NULL),
        (1513, 565, 718, 1, '2027-05-15T09:22:00.000', 2, NULL, NULL, 562, NULL),
        (1514, 562, 718, 1, '2027-05-24T14:42:00.000', 1, NULL, NULL, 559, NULL),
        (1515, 569, 718, 2, '2027-06-01T13:52:00.000', 0, '2027-06-26T05:55:39.593', N'Superposición con otro compromiso.', 566, 0),
        (1516, 567, 718, 1, '2027-06-13T18:35:00.000', 1, NULL, NULL, 564, NULL),
        (1517, 571, 718, 1, '2027-06-17T18:00:00.000', 0, NULL, NULL, 568, NULL),
        (1518, 535, 718, 1, '2027-06-18T15:04:00.000', 0, NULL, NULL, 532, NULL),
        (1519, 545, 718, 1, '2027-06-20T13:40:00.000', 0, NULL, NULL, 542, NULL),
        (1520, 541, 718, 1, '2027-06-22T09:23:00.000', 0, NULL, NULL, 538, NULL),
        (1521, 554, 718, 1, '2027-06-22T15:30:00.000', 0, NULL, NULL, 551, NULL),
        (1522, 564, 718, 1, '2027-06-22T19:22:00.000', 0, NULL, NULL, 561, NULL),
        (1523, 544, 718, 1, '2027-06-23T11:00:00.000', 0, NULL, NULL, 541, NULL),
        (1524, 561, 718, 1, '2027-06-23T18:07:00.000', 0, NULL, NULL, 558, NULL),
        (1525, 551, 719, 1, '2027-05-15T17:50:00.000', 0, NULL, NULL, 548, NULL),
        (1526, 538, 719, 1, '2027-05-29T18:21:00.000', 1, NULL, NULL, 535, NULL),
        (1527, 540, 719, 1, '2027-06-04T12:54:00.000', 0, NULL, NULL, 537, NULL),
        (1528, 542, 719, 1, '2027-06-25T10:09:00.000', 1, NULL, NULL, 539, NULL);
    INSERT INTO @his (kRes, Op, Fecha, Usuario, Accion, Campo, Ant, Nue) VALUES
        (886, 1, '2026-10-20T19:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (886, 1, '2026-10-20T19:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-10-20 19:58:00'),
        (886, 2, '2026-12-01T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (887, 1, '2026-10-27T15:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (887, 1, '2026-10-27T15:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-10-27 15:03:00'),
        (887, 2, '2026-12-01T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (888, 1, '2026-10-30T14:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (888, 1, '2026-10-30T14:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-10-30 14:58:00'),
        (888, 2, '2026-12-01T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (889, 1, '2026-11-13T10:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (889, 1, '2026-11-13T10:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-13 10:46:00'),
        (889, 2, '2026-12-01T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (890, 1, '2026-11-28T11:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (890, 1, '2026-11-28T11:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-28 11:41:00'),
        (890, 2, '2026-12-01T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'NoAsistio'),
        (891, 1, '2026-10-31T10:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (891, 1, '2026-10-31T10:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-10-31 10:50:00'),
        (891, 2, '2026-12-03T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (892, 1, '2026-11-03T17:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (892, 1, '2026-11-03T17:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-03 17:03:00'),
        (892, 2, '2026-12-03T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (893, 1, '2026-11-09T09:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (893, 1, '2026-11-09T09:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-09 09:26:00'),
        (893, 2, '2026-12-03T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (894, 1, '2026-11-13T14:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (894, 1, '2026-11-13T14:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-13 14:06:00'),
        (894, 2, '2026-12-03T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (895, 1, '2026-11-22T13:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (895, 1, '2026-11-22T13:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-22 13:49:00'),
        (895, 2, '2026-11-24T13:01:59.537', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (895, 2, '2026-11-24T13:01:59.537', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (896, 1, '2026-11-26T13:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (896, 1, '2026-11-26T13:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-26 13:13:00'),
        (896, 2, '2026-12-03T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (897, 1, '2026-11-27T14:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (897, 1, '2026-11-27T14:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-27 14:41:00'),
        (897, 2, '2026-12-03T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (898, 1, '2026-10-30T10:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (898, 1, '2026-10-30T10:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-10-30 10:54:00'),
        (898, 2, '2026-12-04T12:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (899, 1, '2026-11-03T14:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (899, 1, '2026-11-03T14:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-03 14:55:00'),
        (899, 2, '2026-12-04T12:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (900, 1, '2026-11-06T19:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (900, 1, '2026-11-06T19:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-06 19:20:00'),
        (900, 2, '2026-12-04T02:47:20.423', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (900, 2, '2026-12-04T02:47:20.423', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (901, 1, '2026-11-08T16:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (901, 1, '2026-11-08T16:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-08 16:00:00'),
        (901, 2, '2026-12-04T12:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (902, 1, '2026-11-16T15:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (902, 1, '2026-11-16T15:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-16 15:47:00'),
        (902, 2, '2026-12-04T12:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (903, 1, '2026-11-20T19:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (903, 1, '2026-11-20T19:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-20 19:06:00'),
        (903, 2, '2026-12-04T12:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (904, 1, '2026-11-29T14:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (904, 1, '2026-11-29T14:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-29 14:36:00'),
        (904, 2, '2026-12-04T12:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (905, 1, '2026-10-21T10:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (905, 1, '2026-10-21T10:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-10-21 10:03:00'),
        (905, 2, '2026-10-30T03:51:19.087', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (905, 2, '2026-10-30T03:51:19.087', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (906, 1, '2026-10-29T16:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (906, 1, '2026-10-29T16:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-10-29 16:50:00'),
        (906, 2, '2026-12-03T00:40:53.940', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (906, 2, '2026-12-03T00:40:53.940', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (907, 1, '2026-11-01T11:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (907, 1, '2026-11-01T11:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-01 11:07:00'),
        (907, 2, '2026-12-04T23:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (908, 1, '2026-11-05T17:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (908, 1, '2026-11-05T17:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-05 17:17:00'),
        (908, 2, '2026-12-04T23:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (909, 1, '2026-11-10T17:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (909, 1, '2026-11-10T17:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-10 17:25:00'),
        (909, 2, '2026-11-24T17:03:45.153', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (909, 2, '2026-11-24T17:03:45.153', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Problemas de salud.'),
        (910, 1, '2026-11-19T13:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (910, 1, '2026-11-19T13:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-19 13:28:00'),
        (910, 2, '2026-12-04T23:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (911, 1, '2026-11-07T15:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (911, 1, '2026-11-07T15:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-07 15:02:00'),
        (911, 2, '2026-12-06T07:05:38.563', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (911, 2, '2026-12-06T07:05:38.563', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (912, 1, '2026-11-11T18:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (912, 1, '2026-11-11T18:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-11 18:59:00'),
        (912, 2, '2026-12-06T19:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'NoAsistio'),
        (913, 1, '2026-12-06T12:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (913, 1, '2026-12-06T12:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-06 12:04:00'),
        (913, 2, '2026-12-06T19:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (914, 1, '2026-11-09T13:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (914, 1, '2026-11-09T13:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-09 13:12:00'),
        (914, 2, '2026-12-08T16:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (915, 1, '2026-11-26T15:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (915, 1, '2026-11-26T15:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-26 15:52:00'),
        (915, 2, '2026-12-08T16:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (916, 1, '2026-11-29T15:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (916, 1, '2026-11-29T15:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-29 15:43:00'),
        (916, 2, '2026-12-08T16:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (917, 1, '2026-10-31T19:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (917, 1, '2026-10-31T19:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-10-31 19:49:00'),
        (917, 2, '2026-12-09T09:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (918, 1, '2026-11-18T12:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (918, 1, '2026-11-18T12:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-18 12:45:00'),
        (918, 2, '2026-12-08T00:45:54.520', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (918, 2, '2026-12-08T00:45:54.520', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (919, 1, '2026-11-22T12:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (919, 1, '2026-11-22T12:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-22 12:02:00'),
        (919, 2, '2026-12-09T09:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (920, 1, '2026-11-26T15:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (920, 1, '2026-11-26T15:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-26 15:48:00'),
        (920, 2, '2026-12-09T09:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (921, 1, '2026-11-27T16:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (921, 1, '2026-11-27T16:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-27 16:14:00'),
        (921, 2, '2026-12-09T09:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'NoAsistio'),
        (922, 1, '2026-12-04T14:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (922, 1, '2026-12-04T14:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-04 14:28:00'),
        (922, 2, '2026-12-09T09:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (923, 1, '2026-12-08T11:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (923, 1, '2026-12-08T11:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-08 11:39:00'),
        (923, 2, '2026-12-09T09:00:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (924, 1, '2026-11-02T10:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (924, 1, '2026-11-02T10:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-02 10:46:00'),
        (924, 2, '2026-12-09T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (925, 1, '2026-11-26T19:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (925, 1, '2026-11-26T19:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-26 19:32:00'),
        (925, 2, '2026-12-09T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (926, 1, '2026-12-05T15:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (926, 1, '2026-12-05T15:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 15:39:00'),
        (926, 2, '2026-12-09T12:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (927, 1, '2026-11-03T11:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (927, 1, '2026-11-03T11:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-03 11:12:00'),
        (927, 2, '2026-12-09T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (928, 1, '2026-11-18T16:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (928, 1, '2026-11-18T16:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-18 16:04:00'),
        (928, 2, '2026-12-09T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (929, 1, '2026-11-19T13:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (929, 1, '2026-11-19T13:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-19 13:01:00'),
        (929, 2, '2026-12-09T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'NoAsistio'),
        (930, 1, '2026-11-25T15:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (930, 1, '2026-11-25T15:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-25 15:48:00'),
        (930, 2, '2026-12-09T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (931, 1, '2026-11-27T13:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (931, 1, '2026-11-27T13:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-27 13:24:00'),
        (931, 2, '2026-11-27T19:16:16.723', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (931, 2, '2026-11-27T19:16:16.723', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (932, 1, '2026-11-27T14:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (932, 1, '2026-11-27T14:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-27 14:21:00'),
        (932, 2, '2026-12-09T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'NoAsistio'),
        (933, 1, '2026-12-05T14:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (933, 1, '2026-12-05T14:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 14:50:00'),
        (933, 2, '2026-12-09T21:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (934, 1, '2026-11-04T16:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (934, 1, '2026-11-04T16:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-04 16:23:00'),
        (934, 2, '2026-12-09T22:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (935, 1, '2026-11-12T13:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (935, 1, '2026-11-12T13:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-12 13:25:00'),
        (935, 2, '2026-12-09T22:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'Asistio'),
        (936, 1, '2026-11-17T18:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (936, 1, '2026-11-17T18:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-17 18:32:00'),
        (936, 2, '2026-12-09T22:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'NoAsistio'),
        (937, 1, '2026-11-29T18:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (937, 1, '2026-11-29T18:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-29 18:50:00'),
        (937, 2, '2026-12-09T22:30:00.000', N'agente', N'ASISTENCIA', N'Estado', N'Confirmada', N'NoAsistio'),
        (938, 1, '2026-11-02T17:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (938, 1, '2026-11-02T17:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-02 17:55:00'),
        (939, 1, '2026-11-12T10:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (939, 1, '2026-11-12T10:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-12 10:00:00'),
        (940, 1, '2026-11-19T17:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (940, 1, '2026-11-19T17:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-19 17:11:00'),
        (941, 1, '2026-11-27T11:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (941, 1, '2026-11-27T11:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-27 11:50:00'),
        (942, 1, '2026-11-28T18:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (942, 1, '2026-11-28T18:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-28 18:42:00'),
        (943, 1, '2026-12-07T09:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (943, 1, '2026-12-07T09:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-07 09:58:00'),
        (944, 1, '2026-12-07T15:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (944, 1, '2026-12-07T15:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-07 15:44:00'),
        (945, 1, '2026-11-13T15:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (945, 1, '2026-11-13T15:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-13 15:50:00'),
        (946, 1, '2026-11-20T15:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (946, 1, '2026-11-20T15:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-20 15:53:00'),
        (946, 2, '2026-11-28T10:10:43.533', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (946, 2, '2026-11-28T10:10:43.533', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Viaje de trabajo imprevisto.'),
        (947, 1, '2026-11-21T09:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (947, 1, '2026-11-21T09:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-21 09:50:00'),
        (947, 2, '2026-12-10T01:52:38.587', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (947, 2, '2026-12-10T01:52:38.587', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'No consigo quien cuide a los chicos.'),
        (948, 1, '2026-11-27T14:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (948, 1, '2026-11-27T14:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-27 14:49:00'),
        (948, 2, '2026-12-13T02:39:26.870', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (948, 2, '2026-12-13T02:39:26.870', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'No consigo quien cuide a los chicos.'),
        (949, 1, '2026-11-29T10:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (949, 1, '2026-11-29T10:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-29 10:01:00'),
        (949, 2, '2026-12-07T01:56:42.703', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (949, 2, '2026-12-07T01:56:42.703', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Viaje de trabajo imprevisto.'),
        (950, 1, '2026-11-30T16:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (950, 1, '2026-11-30T16:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-30 16:41:00'),
        (951, 1, '2026-11-30T16:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (951, 1, '2026-11-30T16:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-30 16:47:00'),
        (952, 1, '2026-12-01T12:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (952, 1, '2026-12-01T12:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-01 12:34:00'),
        (953, 1, '2026-12-03T09:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (953, 1, '2026-12-03T09:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-03 09:47:00'),
        (954, 1, '2026-12-04T16:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (954, 1, '2026-12-04T16:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-04 16:45:00'),
        (955, 1, '2026-12-09T12:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (955, 1, '2026-12-09T12:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 12:02:00'),
        (956, 1, '2026-11-17T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (956, 1, '2026-11-17T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-17 10:25:00'),
        (957, 1, '2026-12-02T19:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (957, 1, '2026-12-02T19:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-02 19:57:00'),
        (958, 1, '2026-12-03T14:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (958, 1, '2026-12-03T14:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-03 14:32:00'),
        (959, 1, '2026-12-08T13:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (959, 1, '2026-12-08T13:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-08 13:30:00'),
        (960, 1, '2026-12-09T11:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (960, 1, '2026-12-09T11:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 11:25:00'),
        (961, 1, '2026-11-14T16:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (961, 1, '2026-11-14T16:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-14 16:52:00'),
        (962, 1, '2026-11-25T13:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (962, 1, '2026-11-25T13:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-25 13:11:00'),
        (962, 2, '2026-12-23T15:43:43.043', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (962, 2, '2026-12-23T15:43:43.043', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'No consigo quien cuide a los chicos.'),
        (963, 1, '2026-11-25T13:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (963, 1, '2026-11-25T13:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-25 13:47:00'),
        (964, 1, '2026-11-28T17:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (964, 1, '2026-11-28T17:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-28 17:29:00'),
        (965, 1, '2026-11-30T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (965, 1, '2026-11-30T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-30 15:21:00'),
        (966, 1, '2026-12-02T11:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (966, 1, '2026-12-02T11:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-02 11:55:00'),
        (967, 1, '2026-12-03T09:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (967, 1, '2026-12-03T09:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-03 09:00:00'),
        (968, 1, '2026-11-11T12:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (968, 1, '2026-11-11T12:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-11 12:26:00'),
        (968, 2, '2026-12-07T14:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (968, 2, '2026-12-07T14:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Corte de servicios en el lugar del evento.'),
        (969, 1, '2026-11-24T13:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (969, 1, '2026-11-24T13:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-24 13:02:00'),
        (969, 2, '2026-12-07T14:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (969, 2, '2026-12-07T14:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Corte de servicios en el lugar del evento.'),
        (970, 1, '2026-12-03T10:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (970, 1, '2026-12-03T10:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-03 10:20:00'),
        (970, 2, '2026-12-07T14:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (970, 2, '2026-12-07T14:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Corte de servicios en el lugar del evento.'),
        (971, 1, '2026-11-13T18:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (971, 1, '2026-11-13T18:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-13 18:45:00'),
        (971, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (971, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (972, 1, '2026-11-22T11:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (972, 1, '2026-11-22T11:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-22 11:29:00'),
        (972, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (972, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (973, 1, '2026-11-29T09:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (973, 1, '2026-11-29T09:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-29 09:12:00'),
        (973, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (973, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (974, 1, '2026-12-01T12:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (974, 1, '2026-12-01T12:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-01 12:13:00'),
        (974, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (974, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (975, 1, '2026-12-03T09:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (975, 1, '2026-12-03T09:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-03 09:54:00'),
        (975, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (975, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (976, 1, '2026-12-03T12:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (976, 1, '2026-12-03T12:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-03 12:03:00'),
        (976, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (976, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (977, 1, '2026-12-05T13:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (977, 1, '2026-12-05T13:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 13:02:00'),
        (977, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (977, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (978, 1, '2026-12-07T19:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (978, 1, '2026-12-07T19:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-07 19:40:00'),
        (978, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (978, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (979, 1, '2026-12-08T19:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (979, 1, '2026-12-08T19:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-08 19:18:00'),
        (979, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (979, 2, '2026-12-09T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (980, 1, '2026-11-04T16:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (980, 1, '2026-11-04T16:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-04 16:10:00'),
        (981, 1, '2026-11-06T09:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (981, 1, '2026-11-06T09:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-06 09:13:00'),
        (982, 1, '2026-11-17T12:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (982, 1, '2026-11-17T12:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-17 12:35:00'),
        (983, 1, '2026-12-08T19:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (983, 1, '2026-12-08T19:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-08 19:31:00'),
        (984, 1, '2026-11-28T13:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (984, 1, '2026-11-28T13:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-28 13:41:00'),
        (985, 1, '2026-11-30T11:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (985, 1, '2026-11-30T11:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-30 11:33:00'),
        (986, 1, '2026-12-09T15:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (986, 1, '2026-12-09T15:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 15:10:00'),
        (987, 1, '2026-12-09T16:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (987, 1, '2026-12-09T16:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 16:39:00'),
        (988, 1, '2026-11-26T16:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (988, 1, '2026-11-26T16:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-26 16:23:00'),
        (989, 1, '2026-12-05T09:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (989, 1, '2026-12-05T09:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 09:59:00'),
        (990, 1, '2026-12-09T19:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (990, 1, '2026-12-09T19:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 19:12:00'),
        (991, 1, '2026-12-10T14:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (991, 1, '2026-12-10T14:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 14:37:00'),
        (992, 1, '2026-11-10T09:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (992, 1, '2026-11-10T09:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-10 09:01:00'),
        (992, 2, '2026-12-08T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (992, 2, '2026-12-08T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (993, 1, '2026-11-12T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (993, 1, '2026-11-12T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-12 15:21:00'),
        (993, 2, '2026-12-08T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (993, 2, '2026-12-08T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (994, 1, '2026-11-26T10:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (994, 1, '2026-11-26T10:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-26 10:35:00'),
        (994, 2, '2026-12-08T12:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (994, 2, '2026-12-08T12:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (995, 1, '2026-12-07T18:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (995, 1, '2026-12-07T18:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-07 18:37:00'),
        (995, 2, '2026-12-29T07:33:16.867', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (995, 2, '2026-12-29T07:33:16.867', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (996, 1, '2026-12-09T09:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (996, 1, '2026-12-09T09:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 09:32:00'),
        (997, 1, '2026-12-10T12:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (997, 1, '2026-12-10T12:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 12:02:00'),
        (997, 2, '2026-12-16T01:28:34.320', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (997, 2, '2026-12-16T01:28:34.320', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Viaje de trabajo imprevisto.'),
        (998, 1, '2027-01-02T14:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (998, 1, '2027-01-02T14:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-02 14:41:00'),
        (999, 1, '2026-11-12T18:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (999, 1, '2026-11-12T18:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-12 18:46:00'),
        (999, 2, '2026-12-10T12:14:13.020', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (999, 2, '2026-12-10T12:14:13.020', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'No consigo quien cuide a los chicos.'),
        (1000, 1, '2026-11-28T18:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1000, 1, '2026-11-28T18:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-28 18:24:00'),
        (1001, 1, '2026-11-28T19:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1001, 1, '2026-11-28T19:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-28 19:37:00'),
        (1002, 1, '2026-12-01T13:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1002, 1, '2026-12-01T13:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-01 13:36:00'),
        (1003, 1, '2026-12-01T17:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1003, 1, '2026-12-01T17:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-01 17:20:00'),
        (1004, 1, '2026-12-05T13:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1004, 1, '2026-12-05T13:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 13:31:00'),
        (1005, 1, '2026-11-14T11:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1005, 1, '2026-11-14T11:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-14 11:42:00'),
        (1006, 1, '2026-11-18T19:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1006, 1, '2026-11-18T19:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-18 19:32:00'),
        (1007, 1, '2026-12-01T09:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1007, 1, '2026-12-01T09:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-01 09:33:00'),
        (1007, 2, '2026-12-28T07:44:09.170', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1007, 2, '2026-12-28T07:44:09.170', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Problemas de salud.'),
        (1008, 1, '2026-12-05T11:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1008, 1, '2026-12-05T11:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 11:01:00'),
        (1009, 1, '2026-12-07T19:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1009, 1, '2026-12-07T19:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-07 19:30:00'),
        (1010, 1, '2026-12-08T17:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1010, 1, '2026-12-08T17:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-08 17:47:00'),
        (1011, 1, '2026-11-18T09:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1011, 1, '2026-11-18T09:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-18 09:22:00'),
        (1012, 1, '2026-11-23T19:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1012, 1, '2026-11-23T19:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-23 19:07:00'),
        (1013, 1, '2026-11-27T19:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1013, 1, '2026-11-27T19:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-27 19:53:00'),
        (1014, 1, '2026-12-01T19:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1014, 1, '2026-12-01T19:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-01 19:48:00'),
        (1015, 1, '2026-12-07T19:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1015, 1, '2026-12-07T19:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-07 19:35:00'),
        (1016, 1, '2026-11-27T13:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1016, 1, '2026-11-27T13:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-27 13:54:00'),
        (1017, 1, '2026-12-02T17:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1017, 1, '2026-12-02T17:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-02 17:47:00'),
        (1017, 2, '2026-12-07T18:14:13.020', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1017, 2, '2026-12-07T18:14:13.020', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1018, 1, '2026-12-05T09:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1018, 1, '2026-12-05T09:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 09:53:00'),
        (1019, 1, '2026-12-05T12:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1019, 1, '2026-12-05T12:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 12:53:00'),
        (1020, 1, '2026-12-05T13:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1020, 1, '2026-12-05T13:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 13:59:00'),
        (1021, 1, '2026-12-08T20:14:13.020', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1021, 1, '2026-12-08T20:14:13.020', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-08 20:14:13'),
        (1022, 1, '2026-12-05T12:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1022, 1, '2026-12-05T12:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 12:26:00'),
        (1023, 1, '2026-12-07T09:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1023, 1, '2026-12-07T09:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-07 09:05:00'),
        (1024, 1, '2026-12-09T09:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1024, 1, '2026-12-09T09:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 09:21:00'),
        (1025, 1, '2026-12-09T15:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1025, 1, '2026-12-09T15:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 15:46:00'),
        (1026, 1, '2026-12-27T17:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1026, 1, '2026-12-27T17:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-27 17:15:00'),
        (1027, 1, '2027-01-13T10:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1027, 1, '2027-01-13T10:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-13 10:01:00'),
        (1027, 2, '2027-01-17T17:07:37.187', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1027, 2, '2027-01-17T17:07:37.187', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1028, 1, '2026-11-22T09:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1028, 1, '2026-11-22T09:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-22 09:17:00'),
        (1028, 2, '2026-12-08T15:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1028, 2, '2026-12-08T15:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (1029, 1, '2026-11-22T16:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1029, 1, '2026-11-22T16:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-22 16:34:00'),
        (1029, 2, '2026-12-08T15:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1029, 2, '2026-12-08T15:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (1030, 1, '2026-12-08T03:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1030, 1, '2026-12-08T03:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-08 03:00:00'),
        (1030, 2, '2026-12-08T15:00:00.000', N'coordinador', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1030, 2, '2026-12-08T15:00:00.000', N'coordinador', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cancelación de la experiencia: Enfermedad del instructor a cargo.'),
        (1031, 1, '2026-11-23T19:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1031, 1, '2026-11-23T19:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-23 19:01:00'),
        (1032, 1, '2026-11-26T18:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1032, 1, '2026-11-26T18:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-26 18:49:00'),
        (1033, 1, '2026-12-02T10:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1033, 1, '2026-12-02T10:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-02 10:26:00'),
        (1034, 1, '2026-11-24T19:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1034, 1, '2026-11-24T19:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-24 19:17:00'),
        (1035, 1, '2027-01-11T14:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1035, 1, '2027-01-11T14:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-11 14:31:00'),
        (1036, 1, '2027-01-21T17:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1036, 1, '2027-01-21T17:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-21 17:21:00'),
        (1037, 1, '2026-11-29T17:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1037, 1, '2026-11-29T17:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-29 17:53:00'),
        (1038, 1, '2026-11-30T10:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1038, 1, '2026-11-30T10:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-11-30 10:59:00'),
        (1039, 1, '2026-12-09T12:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1039, 1, '2026-12-09T12:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 12:20:00'),
        (1040, 1, '2026-12-10T15:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1040, 1, '2026-12-10T15:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 15:34:00'),
        (1041, 1, '2026-12-30T18:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1041, 1, '2026-12-30T18:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-30 18:33:00'),
        (1042, 1, '2027-01-06T14:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1042, 1, '2027-01-06T14:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-06 14:13:00'),
        (1043, 1, '2027-01-13T09:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1043, 1, '2027-01-13T09:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-13 09:52:00'),
        (1044, 1, '2026-12-02T18:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1044, 1, '2026-12-02T18:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-02 18:20:00'),
        (1045, 1, '2027-01-04T09:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1045, 1, '2027-01-04T09:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-04 09:02:00'),
        (1045, 2, '2027-01-22T07:42:51.670', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1045, 2, '2027-01-22T07:42:51.670', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'No consigo quien cuide a los chicos.'),
        (1046, 1, '2027-01-16T17:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1046, 1, '2027-01-16T17:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-16 17:54:00'),
        (1047, 1, '2027-01-24T10:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1047, 1, '2027-01-24T10:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-24 10:40:00'),
        (1048, 1, '2027-01-03T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1048, 1, '2027-01-03T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-03 15:21:00'),
        (1049, 1, '2027-01-13T11:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1049, 1, '2027-01-13T11:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-13 11:30:00'),
        (1050, 1, '2027-01-16T12:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1050, 1, '2027-01-16T12:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-16 12:26:00'),
        (1051, 1, '2027-01-20T14:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1051, 1, '2027-01-20T14:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-20 14:13:00'),
        (1052, 1, '2026-12-06T16:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1052, 1, '2026-12-06T16:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-06 16:15:00'),
        (1053, 1, '2026-12-05T16:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1053, 1, '2026-12-05T16:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 16:22:00'),
        (1054, 1, '2026-12-09T15:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1054, 1, '2026-12-09T15:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 15:35:00'),
        (1055, 1, '2026-12-10T12:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1055, 1, '2026-12-10T12:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 12:12:00'),
        (1056, 1, '2027-01-07T12:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1056, 1, '2027-01-07T12:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-07 12:10:00'),
        (1057, 1, '2027-01-14T09:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1057, 1, '2027-01-14T09:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-14 09:47:00'),
        (1058, 1, '2027-01-18T14:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1058, 1, '2027-01-18T14:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-18 14:54:00'),
        (1059, 1, '2026-12-03T13:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1059, 1, '2026-12-03T13:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-03 13:11:00'),
        (1060, 1, '2026-12-05T13:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1060, 1, '2026-12-05T13:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-05 13:06:00'),
        (1061, 1, '2026-12-06T15:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1061, 1, '2026-12-06T15:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-06 15:15:00'),
        (1062, 1, '2026-12-23T17:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1062, 1, '2026-12-23T17:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-23 17:30:00'),
        (1063, 1, '2026-12-04T09:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1063, 1, '2026-12-04T09:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-04 09:51:00'),
        (1064, 1, '2027-01-02T09:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1064, 1, '2027-01-02T09:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-02 09:16:00'),
        (1065, 1, '2027-01-24T11:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1065, 1, '2027-01-24T11:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-24 11:25:00'),
        (1066, 1, '2027-01-29T10:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1066, 1, '2027-01-29T10:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-29 10:41:00'),
        (1067, 1, '2026-12-04T18:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1067, 1, '2026-12-04T18:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-04 18:49:00'),
        (1067, 2, '2027-02-02T06:03:42.727', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1067, 2, '2027-02-02T06:03:42.727', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1068, 1, '2026-12-08T15:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1068, 1, '2026-12-08T15:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-08 15:18:00'),
        (1069, 1, '2026-12-09T17:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1069, 1, '2026-12-09T17:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-09 17:32:00'),
        (1070, 1, '2027-01-17T13:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1070, 1, '2027-01-17T13:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-17 13:20:00'),
        (1071, 1, '2026-12-22T18:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1071, 1, '2026-12-22T18:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-22 18:50:00'),
        (1072, 1, '2026-12-28T11:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1072, 1, '2026-12-28T11:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-28 11:03:00'),
        (1073, 1, '2027-01-04T16:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1073, 1, '2027-01-04T16:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-04 16:04:00'),
        (1074, 1, '2027-01-07T14:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1074, 1, '2027-01-07T14:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-07 14:15:00');
    INSERT INTO @his (kRes, Op, Fecha, Usuario, Accion, Campo, Ant, Nue) VALUES
        (1075, 1, '2027-01-30T17:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1075, 1, '2027-01-30T17:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-30 17:29:00'),
        (1076, 1, '2027-02-04T19:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1076, 1, '2027-02-04T19:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-04 19:58:00'),
        (1077, 1, '2026-12-10T13:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1077, 1, '2026-12-10T13:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 13:05:00'),
        (1078, 1, '2026-12-10T13:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1078, 1, '2026-12-10T13:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 13:39:00'),
        (1079, 1, '2026-12-10T15:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1079, 1, '2026-12-10T15:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 15:38:00'),
        (1080, 1, '2026-12-10T17:14:13.020', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1080, 1, '2026-12-10T17:14:13.020', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 17:14:13'),
        (1081, 1, '2027-02-02T17:27:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1081, 1, '2027-02-02T17:27:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-02 17:27:00'),
        (1082, 1, '2026-12-10T17:14:13.020', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1082, 1, '2026-12-10T17:14:13.020', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-10 17:14:13'),
        (1082, 2, '2027-01-22T04:07:16.513', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1082, 2, '2027-01-22T04:07:16.513', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1083, 1, '2026-12-25T09:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1083, 1, '2026-12-25T09:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-25 09:31:00'),
        (1084, 1, '2027-01-12T12:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1084, 1, '2027-01-12T12:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-12 12:38:00'),
        (1085, 1, '2027-02-03T11:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1085, 1, '2027-02-03T11:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-03 11:57:00'),
        (1086, 1, '2026-12-25T17:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1086, 1, '2026-12-25T17:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-25 17:04:00'),
        (1087, 1, '2027-01-09T17:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1087, 1, '2027-01-09T17:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-09 17:48:00'),
        (1088, 1, '2027-01-30T12:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1088, 1, '2027-01-30T12:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-30 12:31:00'),
        (1089, 1, '2026-12-20T12:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1089, 1, '2026-12-20T12:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-20 12:50:00'),
        (1090, 1, '2027-01-03T10:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1090, 1, '2027-01-03T10:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-03 10:16:00'),
        (1091, 1, '2027-01-19T15:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1091, 1, '2027-01-19T15:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-19 15:11:00'),
        (1092, 1, '2027-01-22T14:08:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1092, 1, '2027-01-22T14:08:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-22 14:08:00'),
        (1093, 1, '2027-01-23T17:08:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1093, 1, '2027-01-23T17:08:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-23 17:08:00'),
        (1094, 1, '2027-02-01T19:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1094, 1, '2027-02-01T19:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-01 19:50:00'),
        (1095, 1, '2027-02-08T14:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1095, 1, '2027-02-08T14:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-08 14:15:00'),
        (1096, 1, '2027-01-07T19:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1096, 1, '2027-01-07T19:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-07 19:02:00'),
        (1097, 1, '2027-01-23T16:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1097, 1, '2027-01-23T16:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-23 16:25:00'),
        (1098, 1, '2027-02-05T19:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1098, 1, '2027-02-05T19:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-05 19:52:00'),
        (1099, 1, '2026-12-16T15:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1099, 1, '2026-12-16T15:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-16 15:03:00'),
        (1100, 1, '2026-12-18T10:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1100, 1, '2026-12-18T10:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-18 10:49:00'),
        (1101, 1, '2027-01-13T14:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1101, 1, '2027-01-13T14:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-13 14:03:00'),
        (1102, 1, '2027-01-15T13:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1102, 1, '2027-01-15T13:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-15 13:25:00'),
        (1102, 2, '2027-02-11T23:23:24.240', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1102, 2, '2027-02-11T23:23:24.240', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1103, 1, '2027-01-18T11:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1103, 1, '2027-01-18T11:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-18 11:40:00'),
        (1104, 1, '2027-01-19T10:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1104, 1, '2027-01-19T10:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-19 10:43:00'),
        (1105, 1, '2027-01-23T16:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1105, 1, '2027-01-23T16:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-23 16:31:00'),
        (1105, 2, '2027-02-14T11:37:32.393', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1105, 2, '2027-02-14T11:37:32.393', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1106, 1, '2027-01-27T13:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1106, 1, '2027-01-27T13:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-27 13:06:00'),
        (1107, 1, '2027-01-29T11:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1107, 1, '2027-01-29T11:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-29 11:25:00'),
        (1108, 1, '2027-02-07T13:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1108, 1, '2027-02-07T13:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-07 13:26:00'),
        (1109, 1, '2027-02-09T18:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1109, 1, '2027-02-09T18:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-09 18:11:00'),
        (1110, 1, '2027-02-10T17:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1110, 1, '2027-02-10T17:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-10 17:52:00'),
        (1111, 1, '2027-02-11T13:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1111, 1, '2027-02-11T13:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-11 13:50:00'),
        (1112, 1, '2027-02-12T13:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1112, 1, '2027-02-12T13:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-12 13:49:00'),
        (1113, 1, '2026-12-23T12:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1113, 1, '2026-12-23T12:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-23 12:00:00'),
        (1114, 1, '2026-12-24T12:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1114, 1, '2026-12-24T12:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-24 12:35:00'),
        (1115, 1, '2027-01-24T14:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1115, 1, '2027-01-24T14:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-24 14:28:00'),
        (1116, 1, '2027-01-26T15:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1116, 1, '2027-01-26T15:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-26 15:29:00'),
        (1117, 1, '2027-01-28T14:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1117, 1, '2027-01-28T14:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-28 14:31:00'),
        (1117, 2, '2027-02-17T20:44:21.217', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1117, 2, '2027-02-17T20:44:21.217', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Problemas de salud.'),
        (1118, 1, '2027-02-03T13:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1118, 1, '2027-02-03T13:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-03 13:24:00'),
        (1119, 1, '2027-02-08T18:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1119, 1, '2027-02-08T18:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-08 18:47:00'),
        (1120, 1, '2027-01-04T18:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1120, 1, '2027-01-04T18:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-04 18:00:00'),
        (1121, 1, '2027-01-20T09:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1121, 1, '2027-01-20T09:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-20 09:48:00'),
        (1122, 1, '2027-01-30T19:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1122, 1, '2027-01-30T19:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-30 19:40:00'),
        (1123, 1, '2027-02-07T10:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1123, 1, '2027-02-07T10:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-07 10:38:00'),
        (1124, 1, '2027-02-07T12:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1124, 1, '2027-02-07T12:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-07 12:38:00'),
        (1125, 1, '2027-02-12T10:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1125, 1, '2027-02-12T10:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-12 10:28:00'),
        (1126, 1, '2027-02-13T12:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1126, 1, '2027-02-13T12:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-13 12:37:00'),
        (1127, 1, '2026-12-30T10:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1127, 1, '2026-12-30T10:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2026-12-30 10:38:00'),
        (1128, 1, '2027-01-19T10:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1128, 1, '2027-01-19T10:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-19 10:21:00'),
        (1129, 1, '2027-01-26T16:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1129, 1, '2027-01-26T16:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-26 16:23:00'),
        (1130, 1, '2027-02-15T12:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1130, 1, '2027-02-15T12:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-15 12:52:00'),
        (1131, 1, '2027-01-09T13:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1131, 1, '2027-01-09T13:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-09 13:36:00'),
        (1132, 1, '2027-01-31T13:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1132, 1, '2027-01-31T13:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-31 13:33:00'),
        (1133, 1, '2027-02-06T16:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1133, 1, '2027-02-06T16:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-06 16:58:00'),
        (1134, 1, '2027-02-14T14:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1134, 1, '2027-02-14T14:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-14 14:30:00'),
        (1135, 1, '2027-01-09T10:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1135, 1, '2027-01-09T10:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-09 10:03:00'),
        (1136, 1, '2027-01-09T11:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1136, 1, '2027-01-09T11:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-09 11:26:00'),
        (1137, 1, '2027-01-10T10:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1137, 1, '2027-01-10T10:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-10 10:58:00'),
        (1138, 1, '2027-01-29T19:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1138, 1, '2027-01-29T19:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-29 19:23:00'),
        (1139, 1, '2027-01-30T13:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1139, 1, '2027-01-30T13:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-30 13:22:00'),
        (1140, 1, '2027-02-01T18:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1140, 1, '2027-02-01T18:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-01 18:12:00'),
        (1141, 1, '2027-02-19T19:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1141, 1, '2027-02-19T19:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-19 19:44:00'),
        (1142, 1, '2027-01-15T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1142, 1, '2027-01-15T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-15 15:21:00'),
        (1143, 1, '2027-01-27T12:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1143, 1, '2027-01-27T12:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-27 12:36:00'),
        (1144, 1, '2027-01-31T13:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1144, 1, '2027-01-31T13:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-31 13:39:00'),
        (1144, 2, '2027-02-02T03:11:04.397', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1144, 2, '2027-02-02T03:11:04.397', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1145, 1, '2027-02-07T10:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1145, 1, '2027-02-07T10:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-07 10:26:00'),
        (1146, 1, '2027-02-11T12:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1146, 1, '2027-02-11T12:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-11 12:02:00'),
        (1147, 1, '2027-02-20T17:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1147, 1, '2027-02-20T17:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-20 17:46:00'),
        (1148, 1, '2027-01-15T17:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1148, 1, '2027-01-15T17:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-15 17:35:00'),
        (1149, 1, '2027-01-15T19:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1149, 1, '2027-01-15T19:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-15 19:09:00'),
        (1150, 1, '2027-01-20T14:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1150, 1, '2027-01-20T14:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-20 14:56:00'),
        (1151, 1, '2027-02-14T13:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1151, 1, '2027-02-14T13:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-14 13:23:00'),
        (1152, 1, '2027-02-21T12:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1152, 1, '2027-02-21T12:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-21 12:51:00'),
        (1152, 2, '2027-02-24T11:49:39.857', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1152, 2, '2027-02-24T11:49:39.857', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Problemas de salud.'),
        (1153, 1, '2027-02-25T12:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1153, 1, '2027-02-25T12:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-25 12:11:00'),
        (1154, 1, '2027-01-23T09:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1154, 1, '2027-01-23T09:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-23 09:20:00'),
        (1155, 1, '2027-02-03T09:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1155, 1, '2027-02-03T09:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-03 09:34:00'),
        (1156, 1, '2027-02-17T12:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1156, 1, '2027-02-17T12:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-17 12:39:00'),
        (1157, 1, '2027-02-20T13:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1157, 1, '2027-02-20T13:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-20 13:21:00'),
        (1158, 1, '2027-02-24T17:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1158, 1, '2027-02-24T17:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-24 17:22:00'),
        (1159, 1, '2027-01-07T19:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1159, 1, '2027-01-07T19:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-07 19:29:00'),
        (1160, 1, '2027-02-08T16:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1160, 1, '2027-02-08T16:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-08 16:53:00'),
        (1161, 1, '2027-02-26T13:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1161, 1, '2027-02-26T13:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-26 13:21:00'),
        (1162, 1, '2027-02-03T13:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1162, 1, '2027-02-03T13:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-03 13:09:00'),
        (1163, 1, '2027-02-03T17:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1163, 1, '2027-02-03T17:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-03 17:05:00'),
        (1163, 2, '2027-02-05T05:55:23.970', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1163, 2, '2027-02-05T05:55:23.970', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Problemas de salud.'),
        (1164, 1, '2027-02-12T18:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1164, 1, '2027-02-12T18:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-12 18:14:00'),
        (1165, 1, '2027-02-14T09:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1165, 1, '2027-02-14T09:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-14 09:20:00'),
        (1166, 1, '2027-03-03T18:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1166, 1, '2027-03-03T18:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-03 18:52:00'),
        (1167, 1, '2027-03-05T10:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1167, 1, '2027-03-05T10:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-05 10:07:00'),
        (1168, 1, '2027-03-05T16:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1168, 1, '2027-03-05T16:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-05 16:09:00'),
        (1168, 2, '2027-03-11T23:56:13.033', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1168, 2, '2027-03-11T23:56:13.033', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Viaje de trabajo imprevisto.'),
        (1169, 1, '2027-03-08T10:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1169, 1, '2027-03-08T10:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-08 10:36:00'),
        (1170, 1, '2027-03-11T09:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1170, 1, '2027-03-11T09:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-11 09:37:00'),
        (1171, 1, '2027-03-11T19:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1171, 1, '2027-03-11T19:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-11 19:24:00'),
        (1172, 1, '2027-01-18T12:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1172, 1, '2027-01-18T12:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-18 12:03:00'),
        (1173, 1, '2027-02-12T19:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1173, 1, '2027-02-12T19:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-12 19:00:00'),
        (1174, 1, '2027-02-15T19:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1174, 1, '2027-02-15T19:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-15 19:56:00'),
        (1175, 1, '2027-02-21T11:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1175, 1, '2027-02-21T11:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-21 11:18:00'),
        (1176, 1, '2027-02-27T14:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1176, 1, '2027-02-27T14:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-27 14:56:00'),
        (1177, 1, '2027-03-07T14:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1177, 1, '2027-03-07T14:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-07 14:39:00'),
        (1177, 2, '2027-03-15T12:31:48.707', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1177, 2, '2027-03-15T12:31:48.707', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1178, 1, '2027-03-12T16:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1178, 1, '2027-03-12T16:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-12 16:32:00'),
        (1179, 1, '2027-01-31T14:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1179, 1, '2027-01-31T14:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-31 14:28:00'),
        (1180, 1, '2027-02-26T09:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1180, 1, '2027-02-26T09:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-26 09:16:00'),
        (1181, 1, '2027-03-11T15:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1181, 1, '2027-03-11T15:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-11 15:07:00'),
        (1182, 1, '2027-03-14T11:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1182, 1, '2027-03-14T11:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-14 11:14:00'),
        (1183, 1, '2027-02-04T09:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1183, 1, '2027-02-04T09:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-04 09:12:00'),
        (1184, 1, '2027-02-06T18:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1184, 1, '2027-02-06T18:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-06 18:43:00'),
        (1185, 1, '2027-02-09T14:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1185, 1, '2027-02-09T14:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-09 14:31:00'),
        (1186, 1, '2027-02-28T10:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1186, 1, '2027-02-28T10:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-28 10:36:00'),
        (1187, 1, '2027-03-04T13:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1187, 1, '2027-03-04T13:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-04 13:32:00'),
        (1188, 1, '2027-03-15T19:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1188, 1, '2027-03-15T19:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-15 19:18:00'),
        (1189, 1, '2027-03-17T10:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1189, 1, '2027-03-17T10:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-17 10:04:00'),
        (1190, 1, '2027-02-04T19:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1190, 1, '2027-02-04T19:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-04 19:26:00'),
        (1191, 1, '2027-02-28T10:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1191, 1, '2027-02-28T10:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-28 10:42:00'),
        (1191, 2, '2027-03-11T15:14:40.677', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1191, 2, '2027-03-11T15:14:40.677', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1192, 1, '2027-03-06T09:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1192, 1, '2027-03-06T09:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-06 09:31:00'),
        (1193, 1, '2027-03-12T11:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1193, 1, '2027-03-12T11:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-12 11:07:00'),
        (1194, 1, '2027-03-16T14:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1194, 1, '2027-03-16T14:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-16 14:50:00'),
        (1194, 2, '2027-03-18T15:48:27.197', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1194, 2, '2027-03-18T15:48:27.197', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Viaje de trabajo imprevisto.'),
        (1195, 1, '2027-03-18T18:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1195, 1, '2027-03-18T18:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-18 18:48:00'),
        (1196, 1, '2027-02-07T09:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1196, 1, '2027-02-07T09:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-07 09:13:00'),
        (1197, 1, '2027-02-17T16:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1197, 1, '2027-02-17T16:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-17 16:02:00'),
        (1198, 1, '2027-02-18T13:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1198, 1, '2027-02-18T13:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-18 13:36:00'),
        (1199, 1, '2027-02-23T18:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1199, 1, '2027-02-23T18:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-23 18:34:00'),
        (1199, 2, '2027-03-19T09:17:55.020', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1199, 2, '2027-03-19T09:17:55.020', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1200, 1, '2027-03-01T12:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1200, 1, '2027-03-01T12:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-01 12:24:00'),
        (1201, 1, '2027-03-03T10:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1201, 1, '2027-03-03T10:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-03 10:00:00'),
        (1202, 1, '2027-02-08T16:27:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1202, 1, '2027-02-08T16:27:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-08 16:27:00'),
        (1203, 1, '2027-03-03T10:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1203, 1, '2027-03-03T10:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-03 10:14:00'),
        (1204, 1, '2027-03-05T11:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1204, 1, '2027-03-05T11:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-05 11:40:00'),
        (1205, 1, '2027-03-08T11:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1205, 1, '2027-03-08T11:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-08 11:59:00'),
        (1206, 1, '2027-02-10T11:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1206, 1, '2027-02-10T11:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-10 11:28:00'),
        (1207, 1, '2027-02-15T15:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1207, 1, '2027-02-15T15:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-15 15:40:00'),
        (1207, 2, '2027-03-21T03:14:51.750', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1207, 2, '2027-03-21T03:14:51.750', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1208, 1, '2027-02-20T10:08:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1208, 1, '2027-02-20T10:08:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-20 10:08:00'),
        (1209, 1, '2027-02-22T17:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1209, 1, '2027-02-22T17:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-22 17:40:00'),
        (1210, 1, '2027-02-27T11:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1210, 1, '2027-02-27T11:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-27 11:21:00'),
        (1211, 1, '2027-03-04T19:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1211, 1, '2027-03-04T19:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-04 19:09:00'),
        (1211, 2, '2027-03-14T11:51:16.323', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1211, 2, '2027-03-14T11:51:16.323', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Problemas de salud.'),
        (1212, 1, '2027-02-13T11:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1212, 1, '2027-02-13T11:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-13 11:43:00'),
        (1213, 1, '2027-03-11T18:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1213, 1, '2027-03-11T18:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-11 18:05:00'),
        (1214, 1, '2027-03-18T16:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1214, 1, '2027-03-18T16:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-18 16:18:00'),
        (1215, 1, '2027-03-20T10:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1215, 1, '2027-03-20T10:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-20 10:59:00'),
        (1215, 2, '2027-03-23T19:44:34.850', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1215, 2, '2027-03-23T19:44:34.850', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1216, 1, '2027-03-05T17:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1216, 1, '2027-03-05T17:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-05 17:53:00'),
        (1217, 1, '2027-03-07T15:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1217, 1, '2027-03-07T15:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-07 15:01:00'),
        (1218, 1, '2027-03-20T18:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1218, 1, '2027-03-20T18:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-20 18:50:00'),
        (1219, 1, '2027-03-25T12:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1219, 1, '2027-03-25T12:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-25 12:36:00'),
        (1220, 1, '2027-02-22T18:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1220, 1, '2027-02-22T18:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-22 18:06:00'),
        (1221, 1, '2027-02-14T15:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1221, 1, '2027-02-14T15:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-14 15:32:00'),
        (1222, 1, '2027-03-05T18:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1222, 1, '2027-03-05T18:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-05 18:11:00'),
        (1223, 1, '2027-03-12T17:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1223, 1, '2027-03-12T17:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-12 17:16:00'),
        (1224, 1, '2027-01-29T15:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1224, 1, '2027-01-29T15:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-29 15:54:00'),
        (1225, 1, '2027-02-21T19:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1225, 1, '2027-02-21T19:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-21 19:18:00'),
        (1226, 1, '2027-02-23T10:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1226, 1, '2027-02-23T10:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-23 10:59:00'),
        (1227, 1, '2027-03-03T12:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1227, 1, '2027-03-03T12:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-03 12:56:00'),
        (1228, 1, '2027-03-05T15:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1228, 1, '2027-03-05T15:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-05 15:59:00'),
        (1229, 1, '2027-03-07T12:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1229, 1, '2027-03-07T12:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-07 12:38:00'),
        (1230, 1, '2027-03-10T15:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1230, 1, '2027-03-10T15:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-10 15:10:00'),
        (1231, 1, '2027-03-10T15:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1231, 1, '2027-03-10T15:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-10 15:12:00'),
        (1232, 1, '2027-03-17T09:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1232, 1, '2027-03-17T09:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-17 09:17:00'),
        (1233, 1, '2027-03-21T16:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1233, 1, '2027-03-21T16:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-21 16:33:00'),
        (1234, 1, '2027-03-23T16:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1234, 1, '2027-03-23T16:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-23 16:00:00'),
        (1235, 1, '2027-02-15T12:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1235, 1, '2027-02-15T12:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-15 12:52:00'),
        (1236, 1, '2027-02-17T14:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1236, 1, '2027-02-17T14:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-17 14:21:00'),
        (1237, 1, '2027-03-01T10:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1237, 1, '2027-03-01T10:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-01 10:16:00'),
        (1238, 1, '2027-03-01T17:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1238, 1, '2027-03-01T17:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-01 17:55:00'),
        (1239, 1, '2027-03-06T15:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1239, 1, '2027-03-06T15:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-06 15:55:00'),
        (1240, 1, '2027-03-11T19:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1240, 1, '2027-03-11T19:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-11 19:16:00'),
        (1241, 1, '2027-03-28T11:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1241, 1, '2027-03-28T11:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-28 11:45:00'),
        (1242, 1, '2027-03-29T17:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1242, 1, '2027-03-29T17:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-29 17:48:00'),
        (1243, 1, '2027-01-31T11:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1243, 1, '2027-01-31T11:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-01-31 11:57:00'),
        (1244, 1, '2027-03-05T17:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1244, 1, '2027-03-05T17:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-05 17:10:00'),
        (1245, 1, '2027-03-14T17:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1245, 1, '2027-03-14T17:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-14 17:37:00'),
        (1245, 2, '2027-04-01T02:31:25.613', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1245, 2, '2027-04-01T02:31:25.613', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1246, 1, '2027-03-15T15:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1246, 1, '2027-03-15T15:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-15 15:24:00'),
        (1247, 1, '2027-03-19T14:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1247, 1, '2027-03-19T14:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-19 14:00:00'),
        (1248, 1, '2027-03-19T15:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1248, 1, '2027-03-19T15:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-19 15:40:00'),
        (1249, 1, '2027-03-21T18:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1249, 1, '2027-03-21T18:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-21 18:44:00'),
        (1250, 1, '2027-03-06T18:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1250, 1, '2027-03-06T18:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-06 18:18:00'),
        (1251, 1, '2027-02-22T18:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1251, 1, '2027-02-22T18:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-22 18:56:00'),
        (1252, 1, '2027-03-04T14:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1252, 1, '2027-03-04T14:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-04 14:59:00'),
        (1252, 2, '2027-03-14T08:23:12.410', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1252, 2, '2027-03-14T08:23:12.410', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1253, 1, '2027-03-05T15:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1253, 1, '2027-03-05T15:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-05 15:17:00'),
        (1254, 1, '2027-03-08T16:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1254, 1, '2027-03-08T16:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-08 16:45:00'),
        (1255, 1, '2027-03-20T17:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1255, 1, '2027-03-20T17:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-20 17:21:00'),
        (1256, 1, '2027-04-02T12:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1256, 1, '2027-04-02T12:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-02 12:10:00'),
        (1257, 1, '2027-02-08T12:08:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1257, 1, '2027-02-08T12:08:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-08 12:08:00'),
        (1257, 2, '2027-04-08T18:48:23.887', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1257, 2, '2027-04-08T18:48:23.887', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1258, 1, '2027-02-25T14:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1258, 1, '2027-02-25T14:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-25 14:09:00'),
        (1259, 1, '2027-03-21T11:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1259, 1, '2027-03-21T11:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-21 11:33:00'),
        (1260, 1, '2027-03-31T10:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1260, 1, '2027-03-31T10:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-31 10:46:00'),
        (1261, 1, '2027-04-02T11:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1261, 1, '2027-04-02T11:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-02 11:31:00'),
        (1261, 2, '2027-04-09T06:52:04.103', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1261, 2, '2027-04-09T06:52:04.103', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1262, 1, '2027-02-25T19:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1262, 1, '2027-02-25T19:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-25 19:14:00'),
        (1263, 1, '2027-03-06T16:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1263, 1, '2027-03-06T16:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-06 16:22:00'),
        (1264, 1, '2027-03-24T18:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1264, 1, '2027-03-24T18:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-24 18:43:00'),
        (1265, 1, '2027-04-07T19:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1265, 1, '2027-04-07T19:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-07 19:17:00'),
        (1266, 1, '2027-02-12T14:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1266, 1, '2027-02-12T14:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-12 14:07:00'),
        (1267, 1, '2027-03-07T09:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1267, 1, '2027-03-07T09:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-07 09:53:00'),
        (1268, 1, '2027-03-22T12:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1268, 1, '2027-03-22T12:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-22 12:01:00'),
        (1269, 1, '2027-03-27T13:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1269, 1, '2027-03-27T13:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-27 13:29:00'),
        (1270, 1, '2027-03-31T18:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1270, 1, '2027-03-31T18:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-31 18:57:00'),
        (1271, 1, '2027-04-08T09:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1271, 1, '2027-04-08T09:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-08 09:51:00'),
        (1272, 1, '2027-03-03T14:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1272, 1, '2027-03-03T14:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-03 14:51:00'),
        (1273, 1, '2027-03-16T16:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1273, 1, '2027-03-16T16:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-16 16:13:00'),
        (1274, 1, '2027-04-12T11:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1274, 1, '2027-04-12T11:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-12 11:22:00'),
        (1275, 1, '2027-04-13T11:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1275, 1, '2027-04-13T11:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-13 11:36:00'),
        (1276, 1, '2027-04-13T18:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1276, 1, '2027-04-13T18:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-13 18:30:00'),
        (1277, 1, '2027-03-12T18:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1277, 1, '2027-03-12T18:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-12 18:10:00'),
        (1278, 1, '2027-03-14T18:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1278, 1, '2027-03-14T18:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-14 18:44:00'),
        (1279, 1, '2027-03-22T19:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1279, 1, '2027-03-22T19:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-22 19:43:00'),
        (1280, 1, '2027-03-25T11:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1280, 1, '2027-03-25T11:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-25 11:39:00'),
        (1280, 2, '2027-04-16T10:28:06.600', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1280, 2, '2027-04-16T10:28:06.600', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1281, 1, '2027-03-30T14:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1281, 1, '2027-03-30T14:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-30 14:15:00'),
        (1282, 1, '2027-04-01T14:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1282, 1, '2027-04-01T14:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-01 14:52:00'),
        (1283, 1, '2027-04-07T10:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1283, 1, '2027-04-07T10:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-07 10:54:00'),
        (1284, 1, '2027-02-24T18:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1284, 1, '2027-02-24T18:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-24 18:29:00'),
        (1285, 1, '2027-02-25T13:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1285, 1, '2027-02-25T13:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-25 13:06:00'),
        (1286, 1, '2027-02-27T17:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1286, 1, '2027-02-27T17:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-02-27 17:37:00'),
        (1287, 1, '2027-04-15T15:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1287, 1, '2027-04-15T15:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-15 15:41:00'),
        (1288, 1, '2027-04-09T11:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1288, 1, '2027-04-09T11:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-09 11:06:00'),
        (1289, 1, '2027-04-12T13:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1289, 1, '2027-04-12T13:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-12 13:29:00'),
        (1290, 1, '2027-03-11T13:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1290, 1, '2027-03-11T13:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-11 13:22:00'),
        (1291, 1, '2027-03-19T10:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1291, 1, '2027-03-19T10:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-19 10:11:00'),
        (1292, 1, '2027-03-22T12:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1292, 1, '2027-03-22T12:44:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-22 12:44:00'),
        (1293, 1, '2027-04-01T15:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1293, 1, '2027-04-01T15:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-01 15:01:00'),
        (1294, 1, '2027-04-03T14:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1294, 1, '2027-04-03T14:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-03 14:52:00'),
        (1295, 1, '2027-04-04T10:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1295, 1, '2027-04-04T10:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-04 10:04:00'),
        (1296, 1, '2027-04-13T16:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1296, 1, '2027-04-13T16:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-13 16:53:00'),
        (1297, 1, '2027-04-16T13:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1297, 1, '2027-04-16T13:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-16 13:55:00'),
        (1298, 1, '2027-04-17T10:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1298, 1, '2027-04-17T10:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-17 10:53:00'),
        (1299, 1, '2027-04-17T12:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1299, 1, '2027-04-17T12:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-17 12:06:00'),
        (1300, 1, '2027-03-15T10:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1300, 1, '2027-03-15T10:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-15 10:33:00'),
        (1301, 1, '2027-03-29T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1301, 1, '2027-03-29T15:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-29 15:21:00'),
        (1302, 1, '2027-04-18T15:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1302, 1, '2027-04-18T15:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-18 15:22:00'),
        (1303, 1, '2027-04-20T10:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1303, 1, '2027-04-20T10:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-20 10:45:00'),
        (1304, 1, '2027-03-11T14:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1304, 1, '2027-03-11T14:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-11 14:46:00');
    INSERT INTO @his (kRes, Op, Fecha, Usuario, Accion, Campo, Ant, Nue) VALUES
        (1305, 1, '2027-03-25T19:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1305, 1, '2027-03-25T19:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-25 19:22:00'),
        (1306, 1, '2027-04-20T14:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1306, 1, '2027-04-20T14:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-20 14:40:00'),
        (1307, 1, '2027-03-14T13:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1307, 1, '2027-03-14T13:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-14 13:37:00'),
        (1308, 1, '2027-03-23T14:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1308, 1, '2027-03-23T14:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-23 14:58:00'),
        (1309, 1, '2027-03-31T19:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1309, 1, '2027-03-31T19:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-31 19:11:00'),
        (1309, 2, '2027-04-25T16:33:39.323', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1309, 2, '2027-04-25T16:33:39.323', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1310, 1, '2027-04-13T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1310, 1, '2027-04-13T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-13 10:25:00'),
        (1311, 1, '2027-04-17T17:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1311, 1, '2027-04-17T17:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-17 17:58:00'),
        (1311, 2, '2027-04-18T01:07:51.807', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1311, 2, '2027-04-18T01:07:51.807', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1312, 1, '2027-04-20T10:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1312, 1, '2027-04-20T10:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-20 10:59:00'),
        (1313, 1, '2027-03-16T09:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1313, 1, '2027-03-16T09:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-16 09:55:00'),
        (1314, 1, '2027-03-25T13:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1314, 1, '2027-03-25T13:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-25 13:46:00'),
        (1315, 1, '2027-03-31T11:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1315, 1, '2027-03-31T11:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-31 11:42:00'),
        (1316, 1, '2027-03-31T13:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1316, 1, '2027-03-31T13:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-31 13:26:00'),
        (1317, 1, '2027-04-04T10:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1317, 1, '2027-04-04T10:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-04 10:16:00'),
        (1318, 1, '2027-04-06T19:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1318, 1, '2027-04-06T19:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-06 19:21:00'),
        (1319, 1, '2027-04-07T13:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1319, 1, '2027-04-07T13:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-07 13:06:00'),
        (1320, 1, '2027-04-22T15:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1320, 1, '2027-04-22T15:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-22 15:13:00'),
        (1321, 1, '2027-04-23T16:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1321, 1, '2027-04-23T16:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-23 16:34:00'),
        (1322, 1, '2027-03-31T10:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1322, 1, '2027-03-31T10:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-31 10:29:00'),
        (1323, 1, '2027-04-10T09:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1323, 1, '2027-04-10T09:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-10 09:05:00'),
        (1324, 1, '2027-04-10T19:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1324, 1, '2027-04-10T19:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-10 19:45:00'),
        (1325, 1, '2027-04-11T14:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1325, 1, '2027-04-11T14:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-11 14:47:00'),
        (1325, 2, '2027-04-25T00:30:46.300', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1325, 2, '2027-04-25T00:30:46.300', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1326, 1, '2027-04-19T18:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1326, 1, '2027-04-19T18:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-19 18:16:00'),
        (1327, 1, '2027-04-23T15:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1327, 1, '2027-04-23T15:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-23 15:48:00'),
        (1328, 1, '2027-03-10T12:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1328, 1, '2027-03-10T12:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-10 12:22:00'),
        (1329, 1, '2027-03-16T15:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1329, 1, '2027-03-16T15:15:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-16 15:15:00'),
        (1330, 1, '2027-03-24T12:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1330, 1, '2027-03-24T12:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-24 12:10:00'),
        (1330, 2, '2027-04-30T12:05:39.287', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1330, 2, '2027-04-30T12:05:39.287', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'No consigo quien cuide a los chicos.'),
        (1331, 1, '2027-03-27T19:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1331, 1, '2027-03-27T19:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-27 19:12:00'),
        (1332, 1, '2027-03-31T16:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1332, 1, '2027-03-31T16:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-31 16:22:00'),
        (1333, 1, '2027-04-02T13:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1333, 1, '2027-04-02T13:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-02 13:38:00'),
        (1334, 1, '2027-04-04T09:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1334, 1, '2027-04-04T09:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-04 09:42:00'),
        (1335, 1, '2027-04-05T19:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1335, 1, '2027-04-05T19:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-05 19:14:00'),
        (1336, 1, '2027-04-07T12:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1336, 1, '2027-04-07T12:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-07 12:06:00'),
        (1337, 1, '2027-04-07T19:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1337, 1, '2027-04-07T19:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-07 19:48:00'),
        (1338, 1, '2027-04-10T09:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1338, 1, '2027-04-10T09:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-10 09:30:00'),
        (1339, 1, '2027-04-14T11:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1339, 1, '2027-04-14T11:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-14 11:48:00'),
        (1340, 1, '2027-04-19T17:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1340, 1, '2027-04-19T17:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-19 17:02:00'),
        (1341, 1, '2027-04-19T19:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1341, 1, '2027-04-19T19:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-19 19:46:00'),
        (1342, 1, '2027-04-27T11:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1342, 1, '2027-04-27T11:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-27 11:28:00'),
        (1343, 1, '2027-04-02T13:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1343, 1, '2027-04-02T13:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-02 13:47:00'),
        (1344, 1, '2027-04-04T18:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1344, 1, '2027-04-04T18:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-04 18:05:00'),
        (1345, 1, '2027-04-09T18:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1345, 1, '2027-04-09T18:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-09 18:46:00'),
        (1346, 1, '2027-04-22T18:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1346, 1, '2027-04-22T18:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-22 18:20:00'),
        (1346, 2, '2027-04-25T09:11:42.927', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1346, 2, '2027-04-25T09:11:42.927', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Viaje de trabajo imprevisto.'),
        (1347, 1, '2027-04-27T16:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1347, 1, '2027-04-27T16:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-27 16:09:00'),
        (1348, 1, '2027-04-28T09:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1348, 1, '2027-04-28T09:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-28 09:50:00'),
        (1349, 1, '2027-03-20T10:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1349, 1, '2027-03-20T10:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-20 10:11:00'),
        (1350, 1, '2027-03-22T14:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1350, 1, '2027-03-22T14:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-22 14:09:00'),
        (1351, 1, '2027-04-25T11:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1351, 1, '2027-04-25T11:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-25 11:38:00'),
        (1352, 1, '2027-04-29T09:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1352, 1, '2027-04-29T09:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-29 09:31:00'),
        (1352, 2, '2027-05-02T00:14:19.727', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1352, 2, '2027-05-02T00:14:19.727', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Viaje de trabajo imprevisto.'),
        (1353, 1, '2027-04-29T16:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1353, 1, '2027-04-29T16:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-29 16:37:00'),
        (1354, 1, '2027-03-13T10:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1354, 1, '2027-03-13T10:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-13 10:57:00'),
        (1355, 1, '2027-03-19T09:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1355, 1, '2027-03-19T09:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-19 09:03:00'),
        (1356, 1, '2027-03-21T10:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1356, 1, '2027-03-21T10:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-21 10:01:00'),
        (1357, 1, '2027-03-26T16:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1357, 1, '2027-03-26T16:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-26 16:06:00'),
        (1358, 1, '2027-03-31T09:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1358, 1, '2027-03-31T09:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-31 09:02:00'),
        (1359, 1, '2027-04-18T13:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1359, 1, '2027-04-18T13:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-18 13:16:00'),
        (1360, 1, '2027-04-19T13:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1360, 1, '2027-04-19T13:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-19 13:14:00'),
        (1361, 1, '2027-04-26T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1361, 1, '2027-04-26T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-26 10:25:00'),
        (1362, 1, '2027-04-28T12:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1362, 1, '2027-04-28T12:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-28 12:53:00'),
        (1363, 1, '2027-04-30T13:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1363, 1, '2027-04-30T13:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-30 13:34:00'),
        (1364, 1, '2027-04-30T16:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1364, 1, '2027-04-30T16:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-30 16:18:00'),
        (1365, 1, '2027-03-18T15:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1365, 1, '2027-03-18T15:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-18 15:01:00'),
        (1366, 1, '2027-03-29T13:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1366, 1, '2027-03-29T13:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-29 13:22:00'),
        (1367, 1, '2027-04-06T12:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1367, 1, '2027-04-06T12:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-06 12:07:00'),
        (1368, 1, '2027-04-22T10:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1368, 1, '2027-04-22T10:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-22 10:47:00'),
        (1369, 1, '2027-03-21T18:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1369, 1, '2027-03-21T18:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-21 18:12:00'),
        (1370, 1, '2027-04-11T09:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1370, 1, '2027-04-11T09:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-11 09:06:00'),
        (1371, 1, '2027-04-12T13:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1371, 1, '2027-04-12T13:14:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-12 13:14:00'),
        (1372, 1, '2027-04-16T10:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1372, 1, '2027-04-16T10:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-16 10:38:00'),
        (1373, 1, '2027-04-21T15:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1373, 1, '2027-04-21T15:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-21 15:41:00'),
        (1373, 2, '2027-05-03T15:37:06.033', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1373, 2, '2027-05-03T15:37:06.033', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Problemas de salud.'),
        (1374, 1, '2027-04-25T14:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1374, 1, '2027-04-25T14:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-25 14:50:00'),
        (1375, 1, '2027-04-04T17:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1375, 1, '2027-04-04T17:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-04 17:10:00'),
        (1376, 1, '2027-04-15T11:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1376, 1, '2027-04-15T11:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-15 11:57:00'),
        (1377, 1, '2027-04-24T17:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1377, 1, '2027-04-24T17:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-24 17:50:00'),
        (1378, 1, '2027-05-09T15:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1378, 1, '2027-05-09T15:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-09 15:57:00'),
        (1379, 1, '2027-05-10T15:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1379, 1, '2027-05-10T15:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-10 15:16:00'),
        (1380, 1, '2027-05-12T16:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1380, 1, '2027-05-12T16:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-12 16:18:00'),
        (1381, 1, '2027-04-08T15:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1381, 1, '2027-04-08T15:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-08 15:34:00'),
        (1382, 1, '2027-04-17T13:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1382, 1, '2027-04-17T13:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-17 13:31:00'),
        (1383, 1, '2027-04-22T18:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1383, 1, '2027-04-22T18:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-22 18:30:00'),
        (1384, 1, '2027-04-25T11:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1384, 1, '2027-04-25T11:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-25 11:56:00'),
        (1385, 1, '2027-04-26T11:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1385, 1, '2027-04-26T11:36:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-26 11:36:00'),
        (1386, 1, '2027-04-28T13:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1386, 1, '2027-04-28T13:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-28 13:18:00'),
        (1387, 1, '2027-05-05T09:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1387, 1, '2027-05-05T09:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-05 09:02:00'),
        (1387, 2, '2027-05-15T11:53:54.377', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1387, 2, '2027-05-15T11:53:54.377', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1388, 1, '2027-04-10T11:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1388, 1, '2027-04-10T11:28:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-10 11:28:00'),
        (1389, 1, '2027-04-14T16:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1389, 1, '2027-04-14T16:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-14 16:57:00'),
        (1390, 1, '2027-05-08T16:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1390, 1, '2027-05-08T16:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-08 16:55:00'),
        (1391, 1, '2027-05-17T11:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1391, 1, '2027-05-17T11:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-17 11:12:00'),
        (1392, 1, '2027-04-24T15:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1392, 1, '2027-04-24T15:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-24 15:40:00'),
        (1393, 1, '2027-04-27T11:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1393, 1, '2027-04-27T11:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-27 11:30:00'),
        (1394, 1, '2027-05-01T12:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1394, 1, '2027-05-01T12:57:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-01 12:57:00'),
        (1394, 2, '2027-05-18T00:49:20.400', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1394, 2, '2027-05-18T00:49:20.400', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1395, 1, '2027-05-04T12:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1395, 1, '2027-05-04T12:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-04 12:13:00'),
        (1396, 1, '2027-05-10T12:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1396, 1, '2027-05-10T12:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-10 12:11:00'),
        (1397, 1, '2027-05-15T09:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1397, 1, '2027-05-15T09:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-15 09:49:00'),
        (1397, 2, '2027-05-17T21:53:23.037', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1397, 2, '2027-05-17T21:53:23.037', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1398, 1, '2027-05-19T10:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1398, 1, '2027-05-19T10:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-19 10:34:00'),
        (1399, 1, '2027-05-05T11:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1399, 1, '2027-05-05T11:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-05 11:46:00'),
        (1400, 1, '2027-04-10T19:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1400, 1, '2027-04-10T19:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-10 19:40:00'),
        (1401, 1, '2027-04-11T11:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1401, 1, '2027-04-11T11:01:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-11 11:01:00'),
        (1402, 1, '2027-04-25T16:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1402, 1, '2027-04-25T16:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-25 16:22:00'),
        (1403, 1, '2027-04-28T13:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1403, 1, '2027-04-28T13:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-28 13:13:00'),
        (1404, 1, '2027-04-30T11:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1404, 1, '2027-04-30T11:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-30 11:21:00'),
        (1405, 1, '2027-05-17T14:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1405, 1, '2027-05-17T14:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-17 14:03:00'),
        (1406, 1, '2027-04-21T11:19:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1406, 1, '2027-04-21T11:19:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-21 11:19:00'),
        (1407, 1, '2027-04-29T09:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1407, 1, '2027-04-29T09:48:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-29 09:48:00'),
        (1408, 1, '2027-05-02T11:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1408, 1, '2027-05-02T11:26:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-02 11:26:00'),
        (1409, 1, '2027-05-06T12:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1409, 1, '2027-05-06T12:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-06 12:43:00'),
        (1409, 2, '2027-05-22T04:43:58.697', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1409, 2, '2027-05-22T04:43:58.697', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1410, 1, '2027-05-07T19:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1410, 1, '2027-05-07T19:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-07 19:39:00'),
        (1411, 1, '2027-05-21T14:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1411, 1, '2027-05-21T14:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-21 14:11:00'),
        (1412, 1, '2027-04-19T18:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1412, 1, '2027-04-19T18:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-19 18:25:00'),
        (1413, 1, '2027-05-12T19:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1413, 1, '2027-05-12T19:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-12 19:29:00'),
        (1414, 1, '2027-04-18T09:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1414, 1, '2027-04-18T09:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-18 09:25:00'),
        (1415, 1, '2027-04-26T13:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1415, 1, '2027-04-26T13:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-26 13:13:00'),
        (1415, 2, '2027-05-08T06:37:50.897', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1415, 2, '2027-05-08T06:37:50.897', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1416, 1, '2027-05-05T17:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1416, 1, '2027-05-05T17:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-05 17:23:00'),
        (1417, 1, '2027-05-11T11:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1417, 1, '2027-05-11T11:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-11 11:37:00'),
        (1418, 1, '2027-05-17T11:27:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1418, 1, '2027-05-17T11:27:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-17 11:27:00'),
        (1419, 1, '2027-05-20T16:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1419, 1, '2027-05-20T16:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-20 16:49:00'),
        (1420, 1, '2027-03-28T12:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1420, 1, '2027-03-28T12:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-03-28 12:18:00'),
        (1421, 1, '2027-04-01T10:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1421, 1, '2027-04-01T10:33:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-01 10:33:00'),
        (1422, 1, '2027-04-19T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1422, 1, '2027-04-19T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-19 10:25:00'),
        (1423, 1, '2027-05-06T18:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1423, 1, '2027-05-06T18:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-06 18:56:00'),
        (1423, 2, '2027-05-14T07:26:33.447', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1423, 2, '2027-05-14T07:26:33.447', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1424, 1, '2027-05-14T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1424, 1, '2027-05-14T10:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-14 10:25:00'),
        (1425, 1, '2027-04-16T16:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1425, 1, '2027-04-16T16:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-16 16:41:00'),
        (1426, 1, '2027-04-20T10:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1426, 1, '2027-04-20T10:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-20 10:40:00'),
        (1427, 1, '2027-04-22T15:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1427, 1, '2027-04-22T15:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-22 15:25:00'),
        (1428, 1, '2027-05-03T17:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1428, 1, '2027-05-03T17:55:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-03 17:55:00'),
        (1429, 1, '2027-05-04T13:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1429, 1, '2027-05-04T13:43:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-04 13:43:00'),
        (1430, 1, '2027-05-10T19:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1430, 1, '2027-05-10T19:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-10 19:02:00'),
        (1431, 1, '2027-05-14T18:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1431, 1, '2027-05-14T18:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-14 18:25:00'),
        (1432, 1, '2027-05-19T12:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1432, 1, '2027-05-19T12:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-19 12:22:00'),
        (1433, 1, '2027-05-28T13:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1433, 1, '2027-05-28T13:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-28 13:52:00'),
        (1434, 1, '2027-04-21T14:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1434, 1, '2027-04-21T14:13:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-21 14:13:00'),
        (1435, 1, '2027-05-02T12:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1435, 1, '2027-05-02T12:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-02 12:07:00'),
        (1436, 1, '2027-04-24T17:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1436, 1, '2027-04-24T17:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-24 17:32:00'),
        (1437, 1, '2027-05-25T11:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1437, 1, '2027-05-25T11:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-25 11:47:00'),
        (1438, 1, '2027-04-19T12:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1438, 1, '2027-04-19T12:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-19 12:04:00'),
        (1438, 2, '2027-05-18T11:04:29.683', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1438, 2, '2027-05-18T11:04:29.683', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1439, 1, '2027-05-08T17:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1439, 1, '2027-05-08T17:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-08 17:53:00'),
        (1440, 1, '2027-05-09T18:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1440, 1, '2027-05-09T18:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-09 18:20:00'),
        (1441, 1, '2027-05-18T16:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1441, 1, '2027-05-18T16:31:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-18 16:31:00'),
        (1442, 1, '2027-05-27T13:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1442, 1, '2027-05-27T13:39:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-27 13:39:00'),
        (1443, 1, '2027-04-22T14:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1443, 1, '2027-04-22T14:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-22 14:53:00'),
        (1444, 1, '2027-05-11T19:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1444, 1, '2027-05-11T19:51:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-11 19:51:00'),
        (1445, 1, '2027-05-19T14:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1445, 1, '2027-05-19T14:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-19 14:47:00'),
        (1446, 1, '2027-05-25T15:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1446, 1, '2027-05-25T15:05:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-25 15:05:00'),
        (1447, 1, '2027-05-26T10:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1447, 1, '2027-05-26T10:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-26 10:18:00'),
        (1448, 1, '2027-04-12T18:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1448, 1, '2027-04-12T18:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-12 18:40:00'),
        (1449, 1, '2027-05-09T13:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1449, 1, '2027-05-09T13:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-09 13:56:00'),
        (1450, 1, '2027-05-10T13:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1450, 1, '2027-05-10T13:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-10 13:12:00'),
        (1451, 1, '2027-05-26T09:27:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1451, 1, '2027-05-26T09:27:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-26 09:27:00'),
        (1452, 1, '2027-05-26T19:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1452, 1, '2027-05-26T19:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-26 19:09:00'),
        (1453, 1, '2027-05-29T18:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1453, 1, '2027-05-29T18:58:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-29 18:58:00'),
        (1454, 1, '2027-05-30T17:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1454, 1, '2027-05-30T17:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-30 17:45:00'),
        (1455, 1, '2027-05-05T10:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1455, 1, '2027-05-05T10:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-05 10:56:00'),
        (1456, 1, '2027-05-20T14:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1456, 1, '2027-05-20T14:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-20 14:37:00'),
        (1457, 1, '2027-05-26T17:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1457, 1, '2027-05-26T17:38:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-26 17:38:00'),
        (1458, 1, '2027-04-15T11:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1458, 1, '2027-04-15T11:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-15 11:45:00'),
        (1459, 1, '2027-05-02T19:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1459, 1, '2027-05-02T19:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-02 19:07:00'),
        (1460, 1, '2027-05-13T10:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1460, 1, '2027-05-13T10:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-13 10:41:00'),
        (1461, 1, '2027-05-17T11:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1461, 1, '2027-05-17T11:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-17 11:47:00'),
        (1462, 1, '2027-05-24T13:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1462, 1, '2027-05-24T13:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-24 13:22:00'),
        (1463, 1, '2027-06-01T19:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1463, 1, '2027-06-01T19:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-01 19:56:00'),
        (1464, 1, '2027-06-06T14:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1464, 1, '2027-06-06T14:47:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-06 14:47:00'),
        (1464, 2, '2027-06-10T01:33:28.857', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1464, 2, '2027-06-10T01:33:28.857', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1465, 1, '2027-05-08T14:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1465, 1, '2027-05-08T14:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-08 14:22:00'),
        (1466, 1, '2027-05-23T17:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1466, 1, '2027-05-23T17:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-23 17:30:00'),
        (1467, 1, '2027-05-23T19:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1467, 1, '2027-05-23T19:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-23 19:52:00'),
        (1468, 1, '2027-05-29T19:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1468, 1, '2027-05-29T19:24:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-29 19:24:00'),
        (1469, 1, '2027-04-16T12:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1469, 1, '2027-04-16T12:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-16 12:16:00'),
        (1470, 1, '2027-04-27T12:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1470, 1, '2027-04-27T12:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-27 12:52:00'),
        (1471, 1, '2027-05-04T11:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1471, 1, '2027-05-04T11:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-04 11:22:00'),
        (1472, 1, '2027-05-16T18:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1472, 1, '2027-05-16T18:06:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-16 18:06:00'),
        (1473, 1, '2027-05-23T17:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1473, 1, '2027-05-23T17:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-23 17:21:00'),
        (1474, 1, '2027-05-31T09:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1474, 1, '2027-05-31T09:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-31 09:02:00'),
        (1474, 2, '2027-06-04T10:06:24.390', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1474, 2, '2027-06-04T10:06:24.390', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Problemas de salud.'),
        (1475, 1, '2027-06-01T19:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1475, 1, '2027-06-01T19:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-01 19:46:00'),
        (1476, 1, '2027-05-15T18:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1476, 1, '2027-05-15T18:11:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-15 18:11:00'),
        (1477, 1, '2027-05-17T12:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1477, 1, '2027-05-17T12:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-17 12:54:00'),
        (1477, 2, '2027-06-04T09:47:10.100', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1477, 2, '2027-06-04T09:47:10.100', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Cambio de planes familiares.'),
        (1478, 1, '2027-05-20T13:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1478, 1, '2027-05-20T13:49:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-20 13:49:00'),
        (1479, 1, '2027-05-25T17:19:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1479, 1, '2027-05-25T17:19:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-25 17:19:00'),
        (1480, 1, '2027-06-08T17:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1480, 1, '2027-06-08T17:32:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-08 17:32:00'),
        (1481, 1, '2027-06-10T13:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1481, 1, '2027-06-10T13:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-10 13:45:00'),
        (1482, 1, '2027-05-08T15:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1482, 1, '2027-05-08T15:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-08 15:42:00'),
        (1483, 1, '2027-05-18T13:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1483, 1, '2027-05-18T13:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-18 13:45:00'),
        (1484, 1, '2027-05-21T13:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1484, 1, '2027-05-21T13:10:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-21 13:10:00'),
        (1485, 1, '2027-05-28T14:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1485, 1, '2027-05-28T14:12:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-28 14:12:00'),
        (1486, 1, '2027-06-06T14:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1486, 1, '2027-06-06T14:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-06 14:46:00'),
        (1487, 1, '2027-05-08T17:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1487, 1, '2027-05-08T17:34:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-08 17:34:00'),
        (1487, 2, '2027-06-12T16:44:27.527', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1487, 2, '2027-06-12T16:44:27.527', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Me equivoqué de fecha al reservar.'),
        (1488, 1, '2027-05-17T09:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1488, 1, '2027-05-17T09:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-17 09:20:00'),
        (1489, 1, '2027-05-28T10:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1489, 1, '2027-05-28T10:45:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-28 10:45:00'),
        (1490, 1, '2027-06-03T14:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1490, 1, '2027-06-03T14:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-03 14:17:00'),
        (1491, 1, '2027-04-27T10:19:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1491, 1, '2027-04-27T10:19:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-27 10:19:00'),
        (1492, 1, '2027-05-13T14:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1492, 1, '2027-05-13T14:25:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-13 14:25:00'),
        (1493, 1, '2027-05-19T18:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1493, 1, '2027-05-19T18:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-19 18:29:00'),
        (1493, 2, '2027-05-26T20:10:02.220', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1493, 2, '2027-05-26T20:10:02.220', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Viaje de trabajo imprevisto.'),
        (1494, 1, '2027-05-31T17:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1494, 1, '2027-05-31T17:20:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-31 17:20:00'),
        (1495, 1, '2027-06-02T16:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1495, 1, '2027-06-02T16:02:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-02 16:02:00'),
        (1496, 1, '2027-06-04T14:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1496, 1, '2027-06-04T14:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-04 14:56:00'),
        (1497, 1, '2027-06-09T09:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1497, 1, '2027-06-09T09:03:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-09 09:03:00'),
        (1498, 1, '2027-06-12T09:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1498, 1, '2027-06-12T09:37:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-12 09:37:00'),
        (1499, 1, '2027-05-19T13:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1499, 1, '2027-05-19T13:59:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-19 13:59:00'),
        (1500, 1, '2027-05-24T12:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1500, 1, '2027-05-24T12:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-24 12:52:00'),
        (1501, 1, '2027-06-01T19:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1501, 1, '2027-06-01T19:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-01 19:29:00'),
        (1502, 1, '2027-06-10T18:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1502, 1, '2027-06-10T18:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-10 18:00:00'),
        (1503, 1, '2027-04-26T13:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1503, 1, '2027-04-26T13:18:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-04-26 13:18:00'),
        (1504, 1, '2027-05-18T10:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1504, 1, '2027-05-18T10:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-18 10:35:00'),
        (1505, 1, '2027-05-30T14:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1505, 1, '2027-05-30T14:53:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-30 14:53:00'),
        (1506, 1, '2027-05-30T19:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1506, 1, '2027-05-30T19:41:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-30 19:41:00'),
        (1507, 1, '2027-06-10T19:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1507, 1, '2027-06-10T19:16:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-10 19:16:00'),
        (1508, 1, '2027-06-10T19:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1508, 1, '2027-06-10T19:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-10 19:29:00'),
        (1509, 1, '2027-06-11T19:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1509, 1, '2027-06-11T19:46:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-11 19:46:00'),
        (1510, 1, '2027-06-23T10:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1510, 1, '2027-06-23T10:56:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-23 10:56:00'),
        (1510, 2, '2027-06-25T03:10:21.367', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1510, 2, '2027-06-25T03:10:21.367', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1511, 1, '2027-06-25T13:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1511, 1, '2027-06-25T13:17:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-25 13:17:00'),
        (1512, 1, '2027-05-07T11:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1512, 1, '2027-05-07T11:29:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-07 11:29:00'),
        (1513, 1, '2027-05-15T09:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1513, 1, '2027-05-15T09:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-15 09:22:00'),
        (1514, 1, '2027-05-24T14:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1514, 1, '2027-05-24T14:42:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-24 14:42:00'),
        (1515, 1, '2027-06-01T13:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1515, 1, '2027-06-01T13:52:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-01 13:52:00'),
        (1515, 2, '2027-06-26T05:55:39.593', N'agente', N'CANCELAR', N'Estado', N'Confirmada', N'Cancelada'),
        (1515, 2, '2027-06-26T05:55:39.593', N'agente', N'CANCELAR', N'MotivoCancelacion', NULL, N'Superposición con otro compromiso.'),
        (1516, 1, '2027-06-13T18:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1516, 1, '2027-06-13T18:35:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-13 18:35:00'),
        (1517, 1, '2027-06-17T18:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1517, 1, '2027-06-17T18:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-17 18:00:00'),
        (1518, 1, '2027-06-18T15:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1518, 1, '2027-06-18T15:04:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-18 15:04:00'),
        (1519, 1, '2027-06-20T13:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1519, 1, '2027-06-20T13:40:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-20 13:40:00'),
        (1520, 1, '2027-06-22T09:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1520, 1, '2027-06-22T09:23:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-22 09:23:00'),
        (1521, 1, '2027-06-22T15:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1521, 1, '2027-06-22T15:30:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-22 15:30:00'),
        (1522, 1, '2027-06-22T19:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1522, 1, '2027-06-22T19:22:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-22 19:22:00'),
        (1523, 1, '2027-06-23T11:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1523, 1, '2027-06-23T11:00:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-23 11:00:00'),
        (1524, 1, '2027-06-23T18:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1524, 1, '2027-06-23T18:07:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-23 18:07:00'),
        (1525, 1, '2027-05-15T17:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1525, 1, '2027-05-15T17:50:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-15 17:50:00'),
        (1526, 1, '2027-05-29T18:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1526, 1, '2027-05-29T18:21:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-05-29 18:21:00'),
        (1527, 1, '2027-06-04T12:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1527, 1, '2027-06-04T12:54:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-04 12:54:00'),
        (1528, 1, '2027-06-25T10:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'Estado', NULL, N'Confirmada'),
        (1528, 1, '2027-06-25T10:09:00.000', N'agente', N'CREAR_CONFIRMAR', N'FechaReserva', NULL, N'2027-06-25 10:09:00');
    INSERT INTO @cal (kRes, Puntaje, Comentario, Fecha) VALUES
        (886, 3, N'Lindo, pero empezó tarde.', '2026-12-03T11:00:00.000'),
        (888, 3, N'Correcto, nada especial.', '2026-12-03T10:00:00.000'),
        (891, 5, N'Superó lo que esperaba.', '2026-12-05T03:00:00.000'),
        (893, 5, N'Muy bien organizado.', '2026-12-04T19:00:00.000'),
        (896, 5, N'Hermosa experiencia.', '2026-12-04T03:00:00.000'),
        (897, 4, N'Hermosa experiencia.', '2026-12-04T20:00:00.000'),
        (899, 4, N'Excelente, volvería.', '2026-12-05T17:30:00.000'),
        (901, 5, N'Lo recomiendo.', '2026-12-05T04:30:00.000'),
        (902, 5, N'Muy buena atención.', '2026-12-05T22:30:00.000'),
        (907, 4, N'Muy bien organizado.', '2026-12-06T11:00:00.000'),
        (910, 5, N'Muy buena atención.', '2026-12-05T06:00:00.000'),
        (914, 4, N'Muy buena atención.', '2026-12-10T03:00:00.000'),
        (915, 1, N'Mala atención.', '2026-12-08T19:00:00.000'),
        (916, 3, N'Correcto, nada especial.', '2026-12-09T01:00:00.000'),
        (917, 4, N'Superó lo que esperaba.', '2026-12-10T17:54:13.020'),
        (920, 4, N'Hermosa experiencia.', '2026-12-10T15:30:00.000'),
        (922, 4, N'Superó lo que esperaba.', '2026-12-10T17:54:13.020'),
        (923, 5, N'Superó lo que esperaba.', '2026-12-10T12:30:00.000'),
        (924, 4, N'Superó lo que esperaba.', '2026-12-10T17:54:13.020'),
        (925, 4, N'Lo recomiendo.', '2026-12-10T17:54:13.020'),
        (926, 3, N'Correcto, nada especial.', '2026-12-10T17:00:00.000'),
        (927, 5, N'Lo recomiendo.', '2026-12-10T17:54:13.020'),
        (928, 3, N'Correcto, nada especial.', '2026-12-10T14:00:00.000'),
        (930, 4, N'Muy bien organizado.', '2026-12-10T17:54:13.020'),
        (933, 5, N'Superó lo que esperaba.', '2026-12-10T10:00:00.000'),
        (935, 5, N'Muy buena atención.', '2026-12-10T00:00:00.000');
    INSERT INTO @esp (kExp, kCli, Pos, Ingreso, Estado, Oferta, Motivo) VALUES
        (622, 564, 1, '2026-12-05T14:31:00.000', 1, '2026-12-10T12:14:13.020', NULL),
        (622, 544, 2, '2026-12-05T19:52:00.000', 0, NULL, NULL),
        (622, 567, 3, '2026-12-06T11:34:00.000', 0, NULL, NULL),
        (622, 536, 4, '2026-12-06T13:45:00.000', 0, NULL, NULL),
        (622, 562, 5, '2026-12-06T14:49:00.000', 0, NULL, NULL),
        (625, 545, 1, '2026-12-05T14:59:00.000', 3, '2026-12-07T18:14:13.020', N'Vencida'),
        (625, 537, 2, '2026-12-05T14:59:00.000', 2, '2026-12-08T18:14:13.020', NULL),
        (625, 562, 3, '2026-12-06T10:50:00.000', 0, NULL, NULL),
        (625, 535, 4, '2026-12-06T11:42:00.000', 0, NULL, NULL),
        (625, 565, 5, '2026-12-06T13:25:00.000', 0, NULL, NULL),
        (625, 536, 6, '2026-12-06T15:43:00.000', 0, NULL, NULL),
        (635, 534, 1, '2026-12-26T13:23:00.000', 0, NULL, NULL),
        (635, 543, 2, '2027-01-08T11:18:00.000', 0, NULL, NULL),
        (643, 537, 1, '2027-02-09T19:24:00.000', 0, NULL, NULL),
        (643, 541, 2, '2027-02-11T17:47:00.000', 0, NULL, NULL),
        (666, 543, 1, '2027-03-13T13:10:00.000', 0, NULL, NULL),
        (666, 547, 2, '2027-03-16T12:23:00.000', 0, NULL, NULL),
        (666, 539, 3, '2027-03-26T11:05:00.000', 0, NULL, NULL),
        (667, 537, 1, '2027-03-24T17:29:00.000', 0, NULL, NULL),
        (667, 561, 2, '2027-03-25T10:35:00.000', 0, NULL, NULL),
        (667, 571, 3, '2027-03-27T12:00:00.000', 0, NULL, NULL),
        (683, 565, 1, '2027-04-24T12:49:00.000', 0, NULL, NULL),
        (683, 554, 2, '2027-04-25T10:59:00.000', 0, NULL, NULL),
        (683, 561, 3, '2027-04-28T15:51:00.000', 0, NULL, NULL),
        (704, 547, 1, '2027-05-30T11:01:00.000', 0, NULL, NULL),
        (707, 535, 1, '2027-06-01T09:07:00.000', 0, NULL, NULL),
        (707, 541, 2, '2027-06-03T13:54:00.000', 0, NULL, NULL),
        (707, 564, 3, '2027-06-03T19:49:00.000', 0, NULL, NULL),
        (715, 569, 1, '2027-06-13T09:14:00.000', 0, NULL, NULL),
        (715, 536, 2, '2027-06-13T15:28:00.000', 0, NULL, NULL),
        (716, 546, 1, '2027-06-14T10:17:00.000', 0, NULL, NULL),
        (716, 570, 2, '2027-06-17T17:07:00.000', 0, NULL, NULL),
        (716, 558, 3, '2027-06-19T15:17:00.000', 0, NULL, NULL),
        (718, 537, 1, '2027-06-24T13:33:00.000', 0, NULL, NULL),
        (718, 536, 2, '2027-06-25T13:25:00.000', 0, NULL, NULL);

    -- Fechas: corrimiento de @d días; la oferta vigente (y lo que pasó en ese mismo instante) a 6 h antes de instalar.
    UPDATE @cli SET FechaAlta = DATEADD(DAY, @d, FechaAlta);
    UPDATE @sus SET FechaInicio = DATEADD(DAY, @d, FechaInicio), FechaVto = DATEADD(DAY, @d, FechaVto);
    UPDATE @con SET FechaPago = DATEADD(DAY, @d, FechaPago), FechaComp = DATEADD(DAY, @d, FechaComp), FechaAlta = DATEADD(DAY, @d, FechaAlta);
    UPDATE @exp SET Fecha = DATEADD(DAY, @d, Fecha);
    UPDATE @res SET FechaReserva = DATEADD(DAY, @d, FechaReserva),
                    FechaCanc = CASE WHEN FechaCanc = @ofOrig THEN @ofNueva ELSE DATEADD(DAY, @d, FechaCanc) END;
    UPDATE @his SET Fecha = CASE WHEN Fecha = @ofOrig THEN @ofNueva ELSE DATEADD(DAY, @d, Fecha) END;
    UPDATE @cal SET Fecha = DATEADD(DAY, @d, Fecha);
    UPDATE @esp SET Ingreso = DATEADD(DAY, @d, Ingreso),
                    Oferta = CASE WHEN Oferta = @ofOrig THEN @ofNueva ELSE DATEADD(DAY, @d, Oferta) END;

    -- Catálogos que tienen que existir (los crea el instalador): si falta alguno, se aborta sin cambios.
    IF EXISTS (SELECT 1 FROM @exp x WHERE NOT EXISTS (SELECT 1 FROM Categoria c WHERE c.Nombre = x.Cat)
                                       OR NOT EXISTS (SELECT 1 FROM Ciudad ci WHERE ci.Nombre = x.Ciudad)
                                       OR NOT EXISTS (SELECT 1 FROM Organizador o WHERE o.Nombre = x.Org))
       OR EXISTS (SELECT 1 FROM @sus s WHERE NOT EXISTS (SELECT 1 FROM PlanSuscripcion p WHERE p.Nombre = s.PlanN))
       OR @emp IS NULL OR @uAgente IS NULL OR @uAdmin IS NULL
        THROW 50029, 'Faltan catálogos o usuarios base (categoría/ciudad/organizador/plan/agente/admin).', 1;

    BEGIN TRANSACTION;

    DECLARE @mCli TABLE (k INT PRIMARY KEY, Id INT);
    DECLARE @mSus TABLE (k INT PRIMARY KEY, Id INT);
    DECLARE @mExp TABLE (k INT PRIMARY KEY, Id INT);
    DECLARE @mRes TABLE (k INT PRIMARY KEY, Id INT);

    MERGE Cliente AS t USING (SELECT c.*, ci.IdCiudad FROM @cli c JOIN Ciudad ci ON ci.Nombre = c.Ciudad) AS s ON 1 = 0
    WHEN NOT MATCHED THEN INSERT (Nombre, Apellido, DNI, Email, IdCiudad, FechaAlta, FechaNacimiento, Activo)
        VALUES (s.Nombre, s.Apellido, s.DNI, s.Email, s.IdCiudad, s.FechaAlta, s.FechaNac, 1)
    OUTPUT s.k, inserted.IdCliente INTO @mCli;

    MERGE Suscripcion AS t USING (SELECT s.*, m.Id AS IdCli, p.IdPlan FROM @sus s JOIN @mCli m ON m.k = s.kCli
                                  JOIN PlanSuscripcion p ON p.Nombre = s.PlanN) AS s ON 1 = 0
    WHEN NOT MATCHED THEN INSERT (IdCliente, IdPlan, FechaInicio, FechaVencimiento, Estado, ReservasConsumidasMes, PeriodoConsumo)
        VALUES (s.IdCli, s.IdPlan, s.FechaInicio, s.FechaVto, s.Estado, 0,
                CASE WHEN s.Estado = 0 THEN DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1)
                     ELSE DATEFROMPARTS(YEAR(s.FechaInicio), MONTH(s.FechaInicio), 1) END)
    OUTPUT s.k, inserted.IdSuscripcion INTO @mSus;

    INSERT INTO Contratacion (IdCliente, IdPlan, Importe, Estado, IntentosPago, MedioPago, FechaPago, FechaComprobante, IdSuscripcion,
                              FechaAlta, Cuotas, RecargoPorcentaje, ImporteTotal, Tipo, IdSuscripcionRenovada)
    SELECT mc.Id, p.IdPlan, c.Importe, c.Estado, c.Intentos, c.Medio, c.FechaPago, c.FechaComp,
           ms.Id, c.FechaAlta, c.Cuotas, c.Recargo, c.Total, c.Tipo, mr.Id
    FROM @con c JOIN @mCli mc ON mc.k = c.kCli JOIN PlanSuscripcion p ON p.Nombre = c.PlanN
    LEFT JOIN @mSus ms ON ms.k = c.kSus LEFT JOIN @mSus mr ON mr.k = c.kSusRen
    ORDER BY c.n;
    UPDATE ct SET NumeroComprobante = 'CMP-' + RIGHT('000000' + CAST(ct.IdContratacion AS VARCHAR(10)), 6) + '-' + FORMAT(ct.FechaPago, 'yyyyMMddHHmmss')
    FROM Contratacion ct JOIN @mCli mc ON mc.Id = ct.IdCliente
    WHERE ct.FechaPago IS NOT NULL AND ct.NumeroComprobante IS NULL;

    MERGE Experiencia AS t USING (SELECT x.*, ca.IdCategoria, ci.IdCiudad, o.IdOrganizador FROM @exp x
                                  JOIN Categoria ca ON ca.Nombre = x.Cat JOIN Ciudad ci ON ci.Nombre = x.Ciudad
                                  JOIN Organizador o ON o.Nombre = x.Org) AS s ON 1 = 0
    WHEN NOT MATCHED THEN INSERT (Nombre, Descripcion, IdCategoria, IdCiudad, Ubicacion, Fecha, HoraInicio, DuracionMinutos, IdOrganizador,
                                  CupoMaximo, CupoDisponible, EdadMinima, Premium, Estado)
        VALUES (s.Nombre, s.Descripcion, s.IdCategoria, s.IdCiudad,
                s.Ubicacion, s.Fecha, s.Hora, s.Dur, s.IdOrganizador,
                s.CupoMax, s.CupoDisp, s.EdadMin, s.Premium, s.Estado)
    OUTPUT s.k, inserted.IdExperiencia INTO @mExp;

    MERGE Reserva AS t USING (SELECT r.*, mc.Id AS IdCli, me.Id AS IdExp, ms.Id AS IdSus FROM @res r
                              JOIN @mCli mc ON mc.k = r.kCli JOIN @mExp me ON me.k = r.kExp LEFT JOIN @mSus ms ON ms.k = r.kSus) AS s ON 1 = 0
    WHEN NOT MATCHED THEN INSERT (IdCliente, IdExperiencia, IdEmpleado, Estado, FechaReserva, CantidadInvitados, FechaCancelacion,
                                  MotivoCancelacion, IdSuscripcion, CancelacionATiempo)
        VALUES (s.IdCli, s.IdExp, @emp, s.Estado, s.FechaReserva, s.Inv, s.FechaCanc, s.Motivo, s.IdSus, s.ATiempo)
    OUTPUT s.k, inserted.IdReserva INTO @mRes;

    INSERT INTO ReservaHistorial (IdReserva, IdOperacion, Fecha, IdUsuario, NombreUsuario, Accion, Campo, ValorAnterior, ValorNuevo)
    SELECT mr.Id, h.Op, h.Fecha, CASE WHEN h.Usuario = N'coordinador' THEN ISNULL(@uCoord, @uAgente) ELSE @uAgente END,
           h.Usuario, h.Accion, h.Campo, h.Ant, h.Nue
    FROM @his h JOIN @mRes mr ON mr.k = h.kRes ORDER BY h.n;

    INSERT INTO Calificacion (IdReserva, IdCliente, IdExperiencia, Puntaje, Comentario, Fecha)
    SELECT mr.Id, r.IdCliente, r.IdExperiencia, k.Puntaje, k.Comentario, k.Fecha
    FROM @cal k JOIN @mRes mr ON mr.k = k.kRes JOIN Reserva r ON r.IdReserva = mr.Id ORDER BY k.n;

    INSERT INTO ListaEspera (IdExperiencia, IdCliente, Posicion, FechaIngreso, Estado, FechaOferta, MotivoRetiro)
    SELECT me.Id, mc.Id, e.Pos, e.Ingreso, e.Estado, e.Oferta, e.Motivo
    FROM @esp e JOIN @mExp me ON me.k = e.kExp JOIN @mCli mc ON mc.k = e.kCli ORDER BY e.n;

    -- Consumo del mes en curso de las suscripciones activas (reservas hechas hasta hoy que no devolvieron el plan).
    UPDATE s SET ReservasConsumidasMes = (
        SELECT COUNT(*) FROM Reserva r WHERE r.IdSuscripcion = s.IdSuscripcion
          AND r.FechaReserva <= GETDATE() AND r.FechaReserva >= DATEFROMPARTS(YEAR(GETDATE()), MONTH(GETDATE()), 1)
          AND NOT (r.Estado = 2 AND r.CancelacionATiempo = 1))
    FROM Suscripcion s JOIN @mSus m ON m.Id = s.IdSuscripcion WHERE s.Estado = 0;

    -- DVH: las filas nuevas quedan sin DVH; marcador de re-sellado autorizado (lo consume la app al arrancar).
    INSERT INTO DVVertical (NombreTabla, DVV, FechaCalculo)
    SELECT v.T, 1, GETDATE() FROM (VALUES ('__Reseal:Cliente'), ('__Reseal:Experiencia'), ('__Reseal:Reserva')) v(T)
    WHERE NOT EXISTS (SELECT 1 FROM DVVertical d WHERE d.NombreTabla = v.T);

    DECLARE @nE INT = (SELECT COUNT(*) FROM @mExp), @nC INT = (SELECT COUNT(*) FROM @mCli), @nR INT = (SELECT COUNT(*) FROM @mRes);
    INSERT INTO BitacoraNegocio (Fecha, Tipo, IdUsuario, Descripcion)
    VALUES (GETDATE(), N'CargaDatosDemo', @uAdmin, CONCAT(N'Carga de datos de demostración (volumen de ', @nE,
            N' experiencias, ', @nC, N' clientes y ', @nR, N' reservas) desde el instalador.'));

    COMMIT TRANSACTION;
    PRINT CONCAT('Datos de demo 2027 cargados: ', @nE, ' experiencias, ', @nR, ' reservas (fechas corridas ', @d, ' día/s).');
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    PRINT 'ATENCION: no se cargaron los datos de demo 2027 (la instalación sigue igual). Error: ' + ERROR_MESSAGE();
END CATCH;
END
GO

-- ============================================================================
-- MODULO: 30_Fusionar_Patentes_Duplicadas.sql (anexado al instalador consolidado)
-- ============================================================================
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

-- ============================================================================
-- MODULO: 31_Limpiar_Datos_Demo.sql (anexado al instalador consolidado)
-- ============================================================================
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

-- ============================================================================
-- MODULO: 32_Eliminar_Columnas_Legacy.sql (anexado al instalador consolidado)
-- ============================================================================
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

-- ============================================================================
-- MODULO: 33_Exportar_Clientes_XML.sql (anexado al instalador consolidado)
-- ============================================================================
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

-- ============================================================================
-- MODULO: 34_Historial_Experiencia.sql (anexado al instalador consolidado)
-- ============================================================================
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

-- ===================================================================
-- MODULO: 35_PN03_Transiciones_Plan_Gerente.sql (anexado al instalador consolidado)
-- ===================================================================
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

-- ===================================================================
-- MODULO: 36_Alta_Clientes_Agente.sql (anexado al instalador consolidado)
-- ===================================================================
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

PRINT '=== Instalacion consolidada completa (hasta el modulo 36). ===';
GO
