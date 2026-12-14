-- Demo verisi. Her açılışta çalışır; tekrar çalıştırılınca kopya üretmez.
-- !!! Toplanma alanı adları ve koordinatları ÖRNEKTİR, DOĞRULANMALI !!!
--     Gerçek liste: e-Devlet "AFAD Acil Toplanma Alanı Sorgulama" / Erzincan Belediyesi.
--     Erzincan merkez yaklaşık: 39.75 K, 39.49 D

INSERT INTO city_state (id, mode, message, updated_at)
VALUES (1, 'NORMAL', NULL, now())
ON CONFLICT (id) DO NOTHING;

INSERT INTO assembly_points (name, neighborhood, lat, lng, capacity) VALUES
    ('ÖRNEK Toplanma Alanı 1 (doğrula)', 'Merkez', 39.7500, 39.4900, 2000),
    ('ÖRNEK Toplanma Alanı 2 (doğrula)', 'Merkez', 39.7465, 39.5010, 1500),
    ('ÖRNEK Toplanma Alanı 3 (doğrula)', 'Merkez', 39.7550, 39.4800, 1000),
    ('ÖRNEK Toplanma Alanı 4 (doğrula)', 'Merkez', 39.7420, 39.4850, 1200),
    ('ÖRNEK Toplanma Alanı 5 (doğrula)', 'Merkez', 39.7580, 39.5050, 800)
ON CONFLICT (name) DO NOTHING;

-- Örnek ihbarlar: sadece tablo boşsa eklenir
INSERT INTO reports (type, category, description, lat, lng, neighborhood, urgency, department, status, classification_source, device_id)
SELECT v.* FROM (VALUES
    ('ARIZA',  'AYDINLATMA',      'Sokak lambası 3 gündür yanmıyor, akşamları çok karanlık.', 39.7510, 39.4920, 'Merkez', 2, 'Elektrik İşleri',        'RECEIVED',    'RULES', 'seed'),
    ('IHBAR',  'ALTYAPI_YOL',     'Ana caddede derin bir çukur var, araçlar zarar görüyor.',   39.7480, 39.4960, 'Merkez', 3, 'Fen İşleri',             'IN_PROGRESS', 'RULES', 'seed'),
    ('IHBAR',  'KAR_BUZLANMA',    'Okul önündeki yokuş buz tuttu, öğrenciler düşüyor.',        39.7530, 39.4870, 'Merkez', 4, 'Fen İşleri',             'RECEIVED',    'RULES', 'seed'),
    ('IHBAR',  'COP_CEVRE',       'Konteynerler iki gündür boşaltılmadı.',                     39.7455, 39.4900, 'Merkez', 2, 'Temizlik İşleri',        'RESOLVED',    'RULES', 'seed'),
    ('ARIZA',  'SU_KANALIZASYON', 'Su borusu patlamış, yola su akıyor.',                       39.7560, 39.4990, 'Merkez', 4, 'Su ve Kanalizasyon',     'RECEIVED',    'RULES', 'seed'),
    ('YARDIM', 'SOSYAL_YARDIM',   'Yaşlı komşumuz karda markete gidemiyor, yardım lazım.',     39.7495, 39.4835, 'Merkez', 3, 'Sosyal Yardım İşleri',   'RECEIVED',    'RULES', 'seed')
) AS v(type, category, description, lat, lng, neighborhood, urgency, department, status, classification_source, device_id)
WHERE NOT EXISTS (SELECT 1 FROM reports);

INSERT INTO announcements (title, body, level)
SELECT 'Planlı su kesintisi', 'Yarın 10:00-14:00 arasında Merkez bölgesinde bakım nedeniyle su kesintisi yapılacaktır.', 'WARNING'
WHERE NOT EXISTS (SELECT 1 FROM announcements);
