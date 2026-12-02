-- =====================================================================
-- VERSUS · Esquema inicial de la base de datos (PostgreSQL)
-- ---------------------------------------------------------------------
-- Sale del "Modelo relacional (PostgreSQL)" del documento técnico (2.2).
-- Lo ejecuta Flyway automáticamente la primera vez que arranca la API.
-- NO se edita una vez subido a main: si hay que cambiar algo, se crea
-- un archivo nuevo V3__..., V4__... (así todos tenemos la misma BD).
--
-- Decisiones (documento técnico 2.2):
--   · Importes en céntimos (INT): 10 € = 1000. Sin errores de redondeo.
--   · Estados con tipos ENUM: la BD solo acepta valores válidos.
--   · Solo se guardan hashes de contraseñas y tokens, nunca el texto.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Tipos ENUM
--    Un ENUM es una lista cerrada de valores. Si alguien intenta guardar
--    un torneo en estado 'PAGADO', PostgreSQL da error.
-- ---------------------------------------------------------------------
CREATE TYPE rol_usuario        AS ENUM ('PARTICIPANTE', 'ORGANIZADOR', 'ADMIN');
CREATE TYPE estado_torneo      AS ENUM ('PUBLICADO', 'COMPLETO', 'CANCELADO', 'FINALIZADO', 'OCULTO');
CREATE TYPE estado_inscripcion AS ENUM ('PENDIENTE_PAGO', 'CONFIRMADA', 'CANCELADA', 'ELIMINADA');
CREATE TYPE tipo_pago          AS ENUM ('INSCRIPCION', 'SUSCRIPCION');
CREATE TYPE estado_pago        AS ENUM ('PENDIENTE', 'PAGADO', 'FALLIDO', 'REEMBOLSADO');
CREATE TYPE estado_suscripcion AS ENUM ('ACTIVA', 'CANCELADA', 'IMPAGADA', 'VENCIDA');
CREATE TYPE motivo_reembolso   AS ENUM ('CANCELA_PARTICIPANTE', 'CANCELA_TORNEO', 'ELIMINADO');