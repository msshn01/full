-- ŞehirAsistan veritabanı şeması (PostgreSQL / Supabase)
-- Her açılışta çalışır: tüm ifadeler tekrar çalıştırılabilir olmalı (IF NOT EXISTS).
-- Şemayı değiştirmeden önce ekibe haber ver (bkz. CLAUDE.md).

-- RAG için pgvector (Spring AI vector_store tablosunu kendisi yönetir)
CREATE EXTENSION IF NOT EXISTS vector;

-- Şehrin modu: tek satır (id = 1)
CREATE TABLE IF NOT EXISTS city_state (
    id          INTEGER PRIMARY KEY,
    mode        VARCHAR(16) NOT NULL DEFAULT 'NORMAL',   -- NORMAL | CRISIS
    message     TEXT,
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- İhbar / arıza / yardım / acil talepler (İzzet + Musa)
CREATE TABLE IF NOT EXISTS reports (
    id                      BIGSERIAL PRIMARY KEY,
    type                    VARCHAR(16)  NOT NULL,                     -- IHBAR | ARIZA | YARDIM | ACIL
    category                VARCHAR(32)  NOT NULL,                     -- bkz. CLAUDE.md kategori listesi
    description             TEXT,
    photo_url               TEXT,
    lat                     DOUBLE PRECISION NOT NULL,
    lng                     DOUBLE PRECISION NOT NULL,
    neighborhood            VARCHAR(100),
    urgency                 INTEGER      NOT NULL DEFAULT 3 CHECK (urgency BETWEEN 1 AND 5),
    department              VARCHAR(100),
    status                  VARCHAR(16)  NOT NULL DEFAULT 'RECEIVED', -- RECEIVED | IN_PROGRESS | RESOLVED
    support_count           INTEGER      NOT NULL DEFAULT 0,
    confidence              REAL,                                      -- triyaj güveni (0-1)
    classification_source   VARCHAR(16),                               -- MODEL | LLM | RULES | USER
    device_id               VARCHAR(64),
    created_at              TIMESTAMPTZ  NOT NULL DEFAULT now(),
    updated_at              TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_reports_status_urgency ON reports (status, urgency DESC);
CREATE INDEX IF NOT EXISTS idx_reports_device ON reports (device_id);

-- Kriz modunda "Güvendeyim / Yardım lazım" (Musa)
CREATE TABLE IF NOT EXISTS safety_checks (
    id          BIGSERIAL PRIMARY KEY,
    device_id   VARCHAR(64) NOT NULL,
    status      VARCHAR(16) NOT NULL,                  -- SAFE | NEED_HELP
    lat         DOUBLE PRECISION,
    lng         DOUBLE PRECISION,
    needs       TEXT[] NOT NULL DEFAULT '{}',          -- ENKAZ, YARALI, SU_GIDA, BARINMA, ILAC_SAGLIK ...
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_safety_checks_device ON safety_checks (device_id, created_at DESC);

-- Acil toplanma alanları (Musa)
CREATE TABLE IF NOT EXISTS assembly_points (
    id            BIGSERIAL PRIMARY KEY,
    name          VARCHAR(150) NOT NULL UNIQUE,
    neighborhood  VARCHAR(100),
    lat           DOUBLE PRECISION NOT NULL,
    lng           DOUBLE PRECISION NOT NULL,
    capacity      INTEGER
);

-- Duyurular (panel yayınlar, uygulama gösterir)
CREATE TABLE IF NOT EXISTS announcements (
    id          BIGSERIAL PRIMARY KEY,
    title       VARCHAR(200) NOT NULL,
    body        TEXT NOT NULL,
    level       VARCHAR(16) NOT NULL DEFAULT 'INFO',   -- INFO | WARNING | EMERGENCY
    image_url   TEXT,                                  -- isteğe bağlı fotoğraf (/api/announcements/images/...)
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
-- Daha önce oluşturulmuş veritabanları için
ALTER TABLE announcements ADD COLUMN IF NOT EXISTS image_url TEXT;

-- Push bildirim için cihazlar
CREATE TABLE IF NOT EXISTS devices (
    device_id   VARCHAR(64) PRIMARY KEY,
    fcm_token   TEXT,
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Panelden elle işaretlenen yol durumları (Temel: dijital ikiz). Vatandaş haritasında da görünür.
CREATE TABLE IF NOT EXISTS road_marks (
    id          BIGSERIAL PRIMARY KEY,
    road_id     VARCHAR(32) NOT NULL,       -- resources/twin/roads.geojson kimliği (OSM way, ör. w123)
    road_name   VARCHAR(200),
    kind        VARCHAR(16) NOT NULL,       -- CLOSED | ICE | SNOW
    note        TEXT,                       -- vatandaşlar da görür
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    expires_at  TIMESTAMPTZ,                -- boşsa elle kaldırılana kadar geçerli
    cleared_at  TIMESTAMPTZ                 -- elle kaldırıldığı an
);
CREATE INDEX IF NOT EXISTS idx_road_marks_road ON road_marks (road_id, created_at DESC);
