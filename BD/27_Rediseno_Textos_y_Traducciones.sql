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
          AND COLUMNPROPERTY(OBJECT_ID(QUOTENAME(c.TABLE_SCHEMA) + '.' + QUOTENAME(c.TABLE_NAME)), c.COLUMN_NAME, 'IsComputed') = 0;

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
