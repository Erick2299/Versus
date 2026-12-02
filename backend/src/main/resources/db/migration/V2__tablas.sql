-- =====================================================================
-- VERSUS · Tablas (PostgreSQL)
-- ---------------------------------------------------------------------
-- Modelo relacional del documento técnico (2.2). Usa los tipos ENUM
-- creados en V1__esquema_inicial.sql.
-- =====================================================================


-- ---------------------------------------------------------------------
-- usuarios
-- Participantes, organizadores y administradores (el rol los distingue).
-- ---------------------------------------------------------------------
CREATE TABLE usuarios (
    id                 BIGSERIAL    PRIMARY KEY,
    nombre             VARCHAR(80)  NOT NULL,
    email              VARCHAR(120) NOT NULL UNIQUE,
    password_hash      VARCHAR(255),                         -- NULL si solo entra con Google
    google_id          VARCHAR(60)  UNIQUE,                  -- NULL si no usa Google
    fecha_nacimiento   DATE         NOT NULL,
    ciudad             VARCHAR(80)  NOT NULL,
    descripcion        VARCHAR(300),
    foto_url           VARCHAR(255),
    idioma             VARCHAR(2)   NOT NULL DEFAULT 'es',
    rol                rol_usuario  NOT NULL DEFAULT 'PARTICIPANTE',
    stripe_account_id  VARCHAR(60),                          -- cuenta de Stripe Connect (organizador)
    cobros_activos     BOOLEAN      NOT NULL DEFAULT FALSE,  -- Stripe ya la ha verificado
    bloqueado          BOOLEAN      NOT NULL DEFAULT FALSE,
    motivo_bloqueo     VARCHAR(255),
    creado_en          TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Idiomas de la app: castellano, catalán e inglés (requisito 45)
    CONSTRAINT ck_usuarios_idioma CHECK (idioma IN ('es', 'ca', 'en')),
    -- Tiene que poder entrar de alguna forma: con contraseña o con Google
    CONSTRAINT ck_usuarios_acceso CHECK (password_hash IS NOT NULL OR google_id IS NOT NULL)
);


-- ---------------------------------------------------------------------
-- tokens_recuperacion
-- Enlaces de "he olvidado mi contraseña" (requisito 39.2).
-- ---------------------------------------------------------------------
CREATE TABLE tokens_recuperacion (
    id          BIGSERIAL    PRIMARY KEY,
    usuario_id  BIGINT       NOT NULL REFERENCES usuarios (id) ON DELETE CASCADE,
    token_hash  VARCHAR(255) NOT NULL UNIQUE,
    expira_en   TIMESTAMP    NOT NULL,
    usado       BOOLEAN      NOT NULL DEFAULT FALSE
);



-- ---------------------------------------------------------------------
-- categorias y juegos
-- "Catan" es un juego de la categoría "Juegos de mesa".
-- ---------------------------------------------------------------------
CREATE TABLE categorias (
    id      BIGSERIAL   PRIMARY KEY,
    nombre  VARCHAR(60) NOT NULL UNIQUE
);

CREATE TABLE juegos (
    id            BIGSERIAL   PRIMARY KEY,
    categoria_id  BIGINT      NOT NULL REFERENCES categorias (id),
    nombre        VARCHAR(80) NOT NULL,

    -- No puede haber dos "Catan" en la misma categoría
    CONSTRAINT uq_juegos_categoria_nombre UNIQUE (categoria_id, nombre)
);


-- ---------------------------------------------------------------------
-- torneos
-- ---------------------------------------------------------------------
CREATE TABLE torneos (
    id                  BIGSERIAL     PRIMARY KEY,
    organizador_id      BIGINT        NOT NULL REFERENCES usuarios (id),
    juego_id            BIGINT        NOT NULL REFERENCES juegos (id),
    nombre              VARCHAR(120)  NOT NULL,
    descripcion         TEXT          NOT NULL,
    normas              TEXT          NOT NULL,
    fecha_hora          TIMESTAMP     NOT NULL,
    direccion           VARCHAR(200)  NOT NULL,
    ciudad              VARCHAR(80)   NOT NULL,
    provincia           VARCHAR(60)   NOT NULL,
    plazas_max          INT           NOT NULL,
    plazas_ocupadas     INT           NOT NULL DEFAULT 0,
    precio_cent         INT           NOT NULL DEFAULT 0,    -- 0 = gratis
    premios             TEXT,
    estado              estado_torneo NOT NULL DEFAULT 'PUBLICADO',
    revisado            BOOLEAN       NOT NULL DEFAULT FALSE, -- moderación del administrador
    motivo_cancelacion  TEXT,
    creado_en           TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_torneos_plazas_max CHECK (plazas_max >= 2),
    -- Nunca más inscritos que plazas (requisito 35.3)
    CONSTRAINT ck_torneos_plazas_ocupadas CHECK (plazas_ocupadas BETWEEN 0 AND plazas_max),
    CONSTRAINT ck_torneos_precio CHECK (precio_cent >= 0)
);



-- ---------------------------------------------------------------------
-- inscripciones
-- Une a un participante con un torneo, con datos propios.
-- ---------------------------------------------------------------------
CREATE TABLE inscripciones (
    id                BIGSERIAL          PRIMARY KEY,
    torneo_id         BIGINT             NOT NULL REFERENCES torneos (id),
    participante_id   BIGINT             NOT NULL REFERENCES usuarios (id),
    estado            estado_inscripcion NOT NULL DEFAULT 'PENDIENTE_PAGO',
    normas_aceptadas  BOOLEAN            NOT NULL,
    motivo_baja       VARCHAR(255),
    creada_en         TIMESTAMP          NOT NULL DEFAULT CURRENT_TIMESTAMP,

    -- Nadie se inscribe dos veces en el mismo torneo (requisito 7.2)
    CONSTRAINT uq_inscripciones_torneo_participante UNIQUE (torneo_id, participante_id),
    -- Para inscribirse hay que aceptar las normas
    CONSTRAINT ck_inscripciones_normas CHECK (normas_aceptadas = TRUE)
);


-- ---------------------------------------------------------------------
-- suscripciones
-- Suscripción mensual del organizador (9,99 €/mes).
-- ---------------------------------------------------------------------
CREATE TABLE suscripciones (
    id                      BIGSERIAL          PRIMARY KEY,
    usuario_id              BIGINT             NOT NULL REFERENCES usuarios (id),
    estado                  estado_suscripcion NOT NULL DEFAULT 'ACTIVA',
    stripe_subscription_id  VARCHAR(60)        NOT NULL UNIQUE,
    inicio                  TIMESTAMP          NOT NULL DEFAULT CURRENT_TIMESTAMP,
    proxima_renovacion      TIMESTAMP          NOT NULL,
    cancelar_al_final       BOOLEAN            NOT NULL DEFAULT FALSE
);


-- ---------------------------------------------------------------------
-- pagos
-- Un pago es de una inscripción O de una suscripción, nunca de las dos.
-- ---------------------------------------------------------------------
CREATE TABLE pagos (
    id              BIGSERIAL   PRIMARY KEY,
    inscripcion_id  BIGINT      REFERENCES inscripciones (id),
    suscripcion_id  BIGINT      REFERENCES suscripciones (id),
    tipo            tipo_pago   NOT NULL,
    importe_cent    INT         NOT NULL,
    estado          estado_pago NOT NULL DEFAULT 'PENDIENTE',
    stripe_id       VARCHAR(80) NOT NULL UNIQUE,
    creado_en       TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_pagos_importe CHECK (importe_cent > 0),
    -- Si es de tipo INSCRIPCION, solo lleva inscripcion_id; si es SUSCRIPCION, solo suscripcion_id
    CONSTRAINT ck_pagos_origen CHECK (
        (tipo = 'INSCRIPCION' AND inscripcion_id IS NOT NULL AND suscripcion_id IS NULL) OR
        (tipo = 'SUSCRIPCION' AND suscripcion_id IS NOT NULL AND inscripcion_id IS NULL)
    )
);


-- ---------------------------------------------------------------------
-- reembolsos
-- Forma parte del pago (composición): si se borra el pago, se borra.
-- ---------------------------------------------------------------------
CREATE TABLE reembolsos (
    id                BIGSERIAL        PRIMARY KEY,
    pago_id           BIGINT           NOT NULL REFERENCES pagos (id) ON DELETE CASCADE,
    importe_cent      INT              NOT NULL,
    motivo            motivo_reembolso NOT NULL,
    estado            estado_pago      NOT NULL DEFAULT 'PENDIENTE',
    stripe_refund_id  VARCHAR(80)      UNIQUE,                  -- lo da Stripe al crear el reembolso
    creado_en         TIMESTAMP        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT ck_reembolsos_importe CHECK (importe_cent > 0)
);