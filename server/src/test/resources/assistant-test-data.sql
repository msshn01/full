CREATE TABLE reports (
    id BIGINT PRIMARY KEY, type VARCHAR(16), category VARCHAR(32), description TEXT, photo_url TEXT,
    lat DOUBLE PRECISION, lng DOUBLE PRECISION, neighborhood VARCHAR(100), urgency INTEGER, department VARCHAR(100),
    status VARCHAR(16), support_count INTEGER, device_id VARCHAR(64), created_at TIMESTAMP WITH TIME ZONE
);
INSERT INTO reports VALUES
 (1, 'ARIZA', 'AYDINLATMA', 'Lamba yanmıyor', NULL, 39.75, 39.49, 'Fatih Mahallesi', 2, 'Elektrik', 'RECEIVED', 3, 'cihaz-1', TIMESTAMP WITH TIME ZONE '2026-12-14 09:00:00+03:00'),
 (2, 'IHBAR', 'ALTYAPI_YOL', 'Çukur var', NULL, 39.75, 39.49, 'Fatih Mahallesi', 3, 'Fen İşleri', 'RESOLVED', 0, 'cihaz-2', TIMESTAMP WITH TIME ZONE '2026-12-14 08:00:00+03:00'),
 (3, 'IHBAR', 'COP_CEVRE', 'Çöp toplanmadı', NULL, 39.74, 39.48, 'Cumhuriyet Mahallesi', 2, 'Temizlik', 'IN_PROGRESS', 1, 'cihaz-3', TIMESTAMP WITH TIME ZONE '2026-12-14 07:00:00+03:00');

CREATE TABLE assembly_points (id BIGINT PRIMARY KEY, name VARCHAR(150), neighborhood VARCHAR(100), lat DOUBLE PRECISION, lng DOUBLE PRECISION, capacity INTEGER);
INSERT INTO assembly_points VALUES
 (1, 'Uzak Alan', 'X', 39.80, 39.60, 500),
 (2, 'Yakın Alan', 'Y', 39.7500, 39.4900, 1000),
 (3, 'Orta Alan', 'Z', 39.7600, 39.5000, NULL),
 (4, 'Çok Uzak Alan', 'W', 40.00, 40.00, 100);

CREATE TABLE announcements (id BIGINT PRIMARY KEY, title VARCHAR(200), body TEXT, level VARCHAR(16), created_at TIMESTAMP WITH TIME ZONE);
INSERT INTO announcements VALUES
 (1, 'Eski duyuru', 'Metin', 'INFO', TIMESTAMP WITH TIME ZONE '2026-12-10 10:00:00+03:00'),
 (2, 'Yeni duyuru', 'Metin', 'WARNING', TIMESTAMP WITH TIME ZONE '2026-12-14 10:00:00+03:00');
