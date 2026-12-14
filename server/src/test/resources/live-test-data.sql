-- Canlı Gemini testi için H2 (PostgreSQL modu) verisi. Gerçek şema: db/schema.sql
CREATE TABLE city_state (id INTEGER PRIMARY KEY, mode VARCHAR(16) NOT NULL, message TEXT, updated_at TIMESTAMP WITH TIME ZONE NOT NULL);
INSERT INTO city_state VALUES (1, 'NORMAL', NULL, CURRENT_TIMESTAMP);

CREATE TABLE devices (device_id VARCHAR(64) PRIMARY KEY, fcm_token TEXT, updated_at TIMESTAMP WITH TIME ZONE NOT NULL);

CREATE TABLE reports (
    id BIGINT PRIMARY KEY, type VARCHAR(16), category VARCHAR(32), description TEXT, photo_url TEXT,
    lat DOUBLE PRECISION, lng DOUBLE PRECISION, neighborhood VARCHAR(100), urgency INTEGER, department VARCHAR(100),
    status VARCHAR(16), support_count INTEGER, device_id VARCHAR(64), created_at TIMESTAMP WITH TIME ZONE
);
INSERT INTO reports VALUES
 (1, 'ARIZA', 'AYDINLATMA', 'Sokak lambası 3 gündür yanmıyor, akşamları çok karanlık.', NULL, 39.751, 39.492, 'Fatih Mahallesi', 2, 'Elektrik İşleri', 'RECEIVED', 3, 'seed', CURRENT_TIMESTAMP),
 (2, 'IHBAR', 'ALTYAPI_YOL', 'Ana caddede derin bir çukur var, araçlar zarar görüyor.', NULL, 39.748, 39.496, 'Fatih Mahallesi', 3, 'Fen İşleri', 'IN_PROGRESS', 5, 'seed', CURRENT_TIMESTAMP),
 (3, 'IHBAR', 'KAR_BUZLANMA', 'Okul önündeki yokuş buz tuttu, öğrenciler düşüyor.', NULL, 39.753, 39.487, 'Cumhuriyet Mahallesi', 4, 'Fen İşleri', 'RECEIVED', 7, 'seed', CURRENT_TIMESTAMP),
 (4, 'IHBAR', 'COP_CEVRE', 'Konteynerler iki gündür boşaltılmadı.', NULL, 39.7455, 39.490, 'Fatih Mahallesi', 2, 'Temizlik İşleri', 'RESOLVED', 1, 'seed', CURRENT_TIMESTAMP);

CREATE TABLE assembly_points (id BIGINT PRIMARY KEY, name VARCHAR(150), neighborhood VARCHAR(100), lat DOUBLE PRECISION, lng DOUBLE PRECISION, capacity INTEGER);
INSERT INTO assembly_points VALUES
 (1, 'Fatih Parkı Toplanma Alanı', 'Fatih Mahallesi', 39.7500, 39.4900, 2000),
 (2, 'Stadyum Önü Toplanma Alanı', 'Cumhuriyet Mahallesi', 39.7465, 39.5010, 1500),
 (3, 'Okul Bahçesi Toplanma Alanı', 'Kazım Karabekir Mahallesi', 39.7550, 39.4800, 1000);

CREATE TABLE announcements (id BIGINT PRIMARY KEY, title VARCHAR(200), body TEXT, level VARCHAR(16), created_at TIMESTAMP WITH TIME ZONE);
INSERT INTO announcements VALUES
 (1, 'Planlı su kesintisi', 'Yarın 10:00-14:00 arasında Fatih Mahallesi''nde bakım nedeniyle su kesintisi yapılacaktır.', 'WARNING', CURRENT_TIMESTAMP);
