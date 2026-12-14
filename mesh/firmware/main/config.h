#pragma once
/* =====================================================================================
 *  config.h — derleme zamanı ayarları
 *  Sahada değişen ayarlar (rol, ad, konum, PIN, Wi-Fi) burada DEĞİL: telefondan
 *  "KUR ..." komutlarıyla verilir ve kartın kalıcı belleğine (NVS) kaydedilir.
 * ===================================================================================== */

// ---------- Donanım: LILYGO T3 V1.6.1 ----------
#define LORA_PIN_SCK        5
#define LORA_PIN_MISO       19
#define LORA_PIN_MOSI       27
#define LORA_PIN_CS         18
#define LORA_PIN_RST        23
#define OLED_PIN_SDA        21
#define OLED_PIN_SCL        22
#define OLED_I2C_ADDR       0x3C
#define LED_GPIO            25      // kart üstündeki LED: her yayında yanıp söner
#define BOOT_BUTTON_GPIO    0       // BOOT butonu: 2 sn basılı tut → ağı ACİL moda al
#define BOOT_LONG_PRESS_MS  2000

// ---------- Radyo (üç kartta da aynı olmalı) ----------
#define LORA_FRF            0x6C6000   // 433,5 MHz
#define LORA_SF             8          // yayılma faktörü (bitirme projesinde ölçülen en iyi ayar)
#define LORA_PA_CONFIG      0x88       // PA_BOOST, ~10 dBm (masa testi için yeterli)

// ---------- Ağ ----------
#define RANGE_M             800     // kartlar arası tahmini menzil (SF8, şehir içi)
#define PROGRESS_M          (RANGE_M / 10)   // yönlü dalga: hedefe en az bu kadar yaklaştıran aktarır
#define MAX_HOPS_DEFAULT    40      // bir paket en fazla kaç kez aktarılır
#define LOCAL_SPREAD_HOPS   2       // SOS/DURUM ilk 2 atlamada yönden bağımsız yayılır
#define SEARCH_RADIUS_CHAT_M 3000   // sohbet: son denemede ipucu çevresinde 3 km arama
#define SEARCH_RADIUS_SOS_M  2000   // SOS: merkeze ulaşamazsa kaynak çevresinde 2 km arama
#define RELAY_JITTER_MIN_MS 100     // aktarmadan önce rastgele bekleme (çarpışma olmasın)
#define RELAY_JITTER_MAX_MS 500
#define LBT_BACKOFF_MIN_MS  50      // kanal doluysa geri çekilme
#define LBT_BACKOFF_MAX_MS  250

// ---------- Tablo boyutları ----------
#define MAX_PHONES          4       // aynı anda bağlı telefon (sdkconfig'te de 4)
#define SEEN_SIZE           64      // "gördüklerim" tablosu
#define TXQ_SIZE            16      // gönderim kuyruğu
#define INBOX_SIZE          16      // bağlı olmayan kişiye gelen, bekleyen mesajlar
#define NOTES_SIZE          32      // yönlendirme notları (kişi → yeni kart)
#define PENDING_SIZE        16      // cevap beklenen paketler (tekrar deneme)
#define MAX_RECORDS         200     // kişi kayıtları (SOS / durum)
#define PRESENCE_SIZE       64      // yakında görülen telefonlar
#define TOKEN_TABLE_SIZE    32      // ACİL modda kişi başı mesaj hakkı tablosu
#define LINE_MAX            256     // bir Bluetooth satırı en fazla
#define LINE_IDLE_MS        150     // '\n' gelmese de veri bu kadar durunca satırı çalıştır
#define PIN_MAX_FAILS       5       // art arda bu kadar yanlış PIN'den sonra...
#define PIN_LOCK_S          300     // ...kart bu kadar saniye YETKILI denemelerine kapanır

// ---------- Zamanlamalar (saniye) ----------
#define CHAT_RETRY_1_S      20      // sohbet: 1. tekrar
#define CHAT_RETRY_2_S      61      // sohbet: 2. tekrar (sınırlı arama ile)
#define CHAT_TIMEOUT_S      151     // sohbet: TIMEOUT (2. tekrardan 90 sn sonra)
#define TASINDIM_RETRY_S    20      // TAŞINDIM: onay gelmezse 20 sn arayla 2 tekrar
#define SOS_RETRY_FIRST_S   90      // SOS: merkez onayı gelene kadar 90, 180, 360, ... sn
#define SOS_RETRY_MAX_S     900     //      en fazla 15 dk arayla, vazgeçmeden
#define SOS_SEARCH_AFTER    2       // SOS: bu kadar tekrardan sonra sınırlı arama da yap
#define DURUM_RETRY_S       20      // DURUM: bir kez tekrar
#define RESCUER_BEACON_S    60      // kurtarıcı kartı ACİL modda bu aralıkla "buradayım" der
#define SYNC_COOLDOWN_S     300     // bina kartı aynı kaydı kurtarıcıya en fazla 5 dk'da bir verir
#define SYNC_MAX_PER_BEACON 3       // bir kurtarıcı sinyaline en fazla 3 kayıt
#define PERSIST_INTERVAL_S  30      // kayıtlar kalıcı belleğe en fazla bu sıklıkla yazılır
#define ACIL_FLAG_IGNORE_S  60      // NORMAL'e dönüldükten sonra eski ACİL bayraklarını yok say

// ---------- ACİL modda mesaj hakkı (jeton) ----------
#define TOKENS_MAX          5       // kişi başı en fazla 5 serbest mesaj
#define TOKEN_REFILL_S      300     // 5 dk'da 1 jeton dolar
#define TOKEN_REFILL_SLOW_S 600     // kanal %5'ten doluysa 10 dk'da 1
#define DUTY_SLOW_PCT       5.0f    // ACİL: bunun üstünde sohbet paketleri aktarılmaz, jeton yavaşlar
#define DUTY_CANNED_ONLY_PCT 8.0f   // ACİL: bunun üstünde serbest metin yok, sadece hazır mesaj
#define DUTY_LIMIT_PCT      10.0f   // yasal sınır (433 MHz, saatte %10): üstünde sadece SOS/DURUM/MOD

// ---------- Güvenlik ----------
// Yetkili PIN'inin fabrika değeri. Sahada ilk iş "KUR PIN" ile değiştirilmeli ve tüm
// kartlarda aynı olmalı (MOD ve yetkili DURUM imzaları bununla doğrulanır).
#define DEFAULT_ADMIN_PIN   "2026"
