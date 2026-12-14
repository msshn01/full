# Acil durum bildirimleri

Mevcut `safety_checks` tablosunu kullanır; şema değişikliği gerekmez.
LoRa merkez kartının `gateway.c` içindeki HTTP gönderimiyle uyumludur.

- `POST /api/safety-checks`: `X-Device-Id` zorunlu (en fazla 64 karakter).
  Gövde: `{"status":"NEED_HELP","lat":39.75,"lng":39.49,"needs":["ENKAZ"]}`.
  Durum `SAFE` veya `NEED_HELP`; konum isteğe bağlı, iki koordinat birlikte verilir.
  `needs` verilmezse boş liste olur; `SAFE` kaydında ihtiyaçlar temizlenir.
- `GET /api/safety-checks?status=NEED_HELP&limit=100&offset=0`: panel anahtarı
  (`X-Admin-Key`) gerekir. Her cihazın **son bildirimi** alınır, ardından durum
  filtresi uygulanır. En yeni önce sıralanır. `limit` 1–500, varsayılan 100.
  Kayıtlar `id`, `deviceId`, `status`, `lat`, `lng`, `needs`, `createdAt` alanlarını içerir.
  Ayrıca `categories` dizisi acil duruma özel sınıfları döndürür (aşağıdaki tablo).
- `GET /api/safety-checks/summary`: aynı panel anahtarı gerekir. Son cihaz durumlarından
  `safe`, `needHelp`, `needs` ve konumu bilinen `helpPoints` üretilir.
  Mahalle bilgisi tabloda olmadığı için `regions` boş döner.

Panel → Kriz yönetimi → Acil durum mesajları: son 100 cihaz bildirimi,
durum filtreleri, ihtiyaçlar, koordinatlar ve zaman gösterilir; 15 saniyede bir yenilenir.
Bağlantı hatasında önceki liste korunur ve güncel olmayabileceği belirtilir.
Bu liste örnek kayıt üretmez. `mesh-` önekli cihazlar LoRa ağı olarak etiketlenir.

LoRa HTTP gövdesi şu anda sadece durum, konum ve ihtiyaçları taşır.
USB `GW` çıktısındaki ad/not/kat/kişi sayısı bu uçtan gönderilmez.
Tekrarlanan gönderimler geçmişe yeni satır ekler, fakat liste ve sayaçlarda
aynı cihaz tek kez sayılır. Sıralama sunucuya ulaşma zamanına göredir.

Test: `cd server` ardından `./mvnw.cmd -Dtest=SafetyCheckHttpTest test` (JDK 17+).

## Acil durum sınıfları

Acil durum akışı `/api/safety-checks` ve `safety_checks` tablosunda kalır.
Günlük ihbarlar `/api/reports` ve `reports` tablosunda ayrı yönetilir.
LoRa ihtiyaçları hazır kodlarla geldiği için sınıflandırma doğrudan bu kodlardan
üretilir; ihbar triyaj modeline veya LLM'e gönderilmez.

| Sınıf | Ad | İhtiyaç kodları |
|---|---|---|
| RESCUE | Kurtarma | ENKAZ, MAHSUR |
| HEALTH | Sağlık | YARALI, YANIMDA_YARALI, ILAC, ILAC_SAGLIK |
| HAZARD | Yangın / Gaz / Çökme tehlikesi | YANGIN, GAZ, GAZ_KACAGI, COKME |
| FOOD_WATER | Su / Gıda | SU, GIDA, SU_GIDA |
| SHELTER | Barınma | BARINMA |
| OTHER_HELP | Diğer yardım | BEBEK, ENGELLI, COCUK, YASLI, tanınmayan veya boş ihtiyaç |

Bir bildirim birden fazla sınıf taşıyabilir. İhtiyaç ayrıntıları `needs` içinde korunur.
`SAFE` bir ihtiyaç sınıfı değildir: durum alanıdır ve `categories` boş döner.
Panelde durum ve sınıf ayrı ayrı filtrelenebilir; filtreler son 100 cihaz kaydına uygulanır.
