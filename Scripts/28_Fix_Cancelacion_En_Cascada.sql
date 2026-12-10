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
