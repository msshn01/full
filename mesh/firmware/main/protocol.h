#pragma once
/* =====================================================================================
 *  ACİL DURUM LoRa MESH — PROTOKOL TANIMI
 * =====================================================================================
 *
 *  Bu dosya hem kart yazılımının hem de TELEFON UYGULAMASININ referansıdır.
 *  Arayüzü yazan kişi sadece şu bölümlere bakması yeterli:
 *     §8  Durumlar            §9  Hazır mesaj kodları / ihtiyaç maskesi
 *     §10 TC kodu ve kapatma sırrı (telefon hesaplar)
 *     §11 Bluetooth yayınları   §12 Bluetooth satır komutları
 *  Kalan bölümler kartlar arası LoRa paketlerini anlatır (telefon bunları hiç görmez).
 *
 * -------------------------------------------------------------------------------------
 *  §1  GENEL RESİM
 * -------------------------------------------------------------------------------------
 *
 *   Telefon ──Bluetooth (BLE)──▶ Kart ──LoRa 433 MHz──▶ Kart ──▶ ... ──▶ Merkez kartı
 *                                                                     │
 *                                         Wi-Fi (yerel ağ) / USB seri ▼
 *                                                          Laptop: Spring sunucusu, AFAD paneli
 *
 *   - Tüm kartlarda AYNI yazılım var. Kartın görevi (rolü) kurulumda telefondan seçilir:
 *       BINA       : her binada sabit kart. Telefonlardan mesaj alır, saklar, aktarır.
 *       KURTARICI  : ekipte / araçta, hareketli. Yakındaki bina kartlarından kayıtları toplar.
 *       TOPLANMA   : toplanma alanında. Orada görülen kişiyi "GÜVENDE" işaretler.
 *       MERKEZ     : koordinasyon çadırında (ağ geçidi). Kayıtları sunucuya iletir.
 *   - Kart "postacı"dır: zarfı (başlığı) okur, kişiye ait içeriği sadece taşır.
 *   - İnternet hiçbir aşamada şart değil.
 *
 * -------------------------------------------------------------------------------------
 *  §2  KİMLİKLER
 * -------------------------------------------------------------------------------------
 *
 *   KİŞİ  : 4 bayt, metinde 8 hex hane (ör. 4AC93586). Uygulama ilk kurulumda RASTGELE
 *           üretir ve saklar. 00000000 kullanılmaz. Telefon numarası / TC KULLANILMAZ.
 *   KART  : 6 bayt = kartın MAC adresi, metinde 12 hex hane (ör. 24DCC3A1B2C4).
 *   MESAJ : 2 bayt sıra numarası, metinde 4 hex (ör. 01A7). Kartın kendi sayacı.
 *
 *   Mesajlaşmada adres SADECE kişi kimliğidir. Kart kimliği + kart konumu bir "ipucu"dur:
 *   "bu kişiyi en son şu kartta gördüm". Kişi yer değiştirirse ipucu kendiliğinden düzelir
 *   (bkz. §7 TAŞINDIM ve ONAY).
 *
 * -------------------------------------------------------------------------------------
 *  §3  KONUM
 * -------------------------------------------------------------------------------------
 *
 *   Pakette: enlem ve boylam, derece × 100000, int32 (≈1 m hassasiyet). 0,0 = "bilinmiyor".
 *   Metinde (Bluetooth): "39.74713,39.49048"  (virgülle ayrılmış, boşluk yok). Bilinmiyorsa "-".
 */

#include <stdint.h>

#define CARD_ID_LEN      6     // kart kimliği (MAC) bayt sayısı
#define NAME_MAX         12    // kişi adı, en fazla bayt (UTF-8: Türkçe harf 2 bayt sayılır)
#define CHAT_TEXT_MAX    48    // sohbet mesajı metni, en fazla bayt
#define SOS_TEXT_MAX     48    // yardım mesajına eklenen kısa not, en fazla bayt
#define CARD_NAME_MAX    23    // kartın görünen adı (ör. ACIL-FATIH-12)

typedef struct __attribute__((packed)) {
    int32_t lat;               // enlem  × 100000
    int32_t lon;               // boylam × 100000
} geo_t;

/* -------------------------------------------------------------------------------------
 *  §4  LoRa PAKET BAŞLIĞI (47 bayt, little-endian, her pakette aynı)
 * -------------------------------------------------------------------------------------
 *
 *   Bayt  Alan          Açıklama
 *   0     type          paket türü (§5)
 *   1     flags         bayraklar (§6)
 *   2-3   msg_id        mesaj numarası (kaynak kartın sayacı)
 *   4-7   src_person    gönderen kişi (SOS/DURUM'da: durumu söz konusu olan kişi)
 *   8-11  dst_person    alıcı kişi (0 = belirli bir kişiye değil)
 *   12-17 src_card      paketi OLUŞTURAN kart
 *   18-25 src_loc       o kartın konumu
 *   26-31 hint_card     hedef kart (ipucu). 0 = belirli bir kart değil (ör. SOS merkeze gider)
 *   32-39 target        hedef konum: paket bu noktaya doğru "yönlü dalga" ile ilerler
 *   40    hops          kaç kez aktarıldı
 *   41    max_hops      en fazla kaç kez aktarılabilir
 *   42-43 last_dist     son aktaran kartın hedefe uzaklığı (10 m birimi)
 *   44-45 relay_tag     son aktaran kartın kısa kimliği (MAC'in son 2 baytı)
 *   46    body_len      gövde uzunluğu
 *   47-   body          türe göre gövde (§5)
 */
typedef struct __attribute__((packed)) {
    uint8_t  type;
    uint8_t  flags;
    uint16_t msg_id;
    uint32_t src_person;
    uint32_t dst_person;
    uint8_t  src_card[CARD_ID_LEN];
    geo_t    src_loc;
    uint8_t  hint_card[CARD_ID_LEN];
    geo_t    target;
    uint8_t  hops;
    uint8_t  max_hops;
    uint16_t last_dist;
    uint16_t relay_tag;
    uint8_t  body_len;
} pkt_header_t;

_Static_assert(sizeof(pkt_header_t) == 47, "baslik 47 bayt olmali");

#define PKT_MAX_BODY   160     // gövde en fazla (başlık + gövde ≤ 207 bayt, LoRa sınırı 255)

typedef struct __attribute__((packed)) {
    pkt_header_t h;
    uint8_t      body[PKT_MAX_BODY];
} packet_t;

/* -------------------------------------------------------------------------------------
 *  §5  PAKET TÜRLERİ VE GÖVDELERİ
 * -------------------------------------------------------------------------------------
 *
 *   Tür               Gövde            Ne işe yarar
 *   1  MESAJ          chat_body_t      kişiden kişiye sohbet
 *   2  ONAY           reply_body_t     mesaj alıcının telefonuna ulaştı (✓✓) / SOS merkeze ulaştı
 *   3  SAKLANDI       reply_body_t     alıcının kartına ulaştı, kişi bağlı değil, kartta bekliyor
 *   4  TASINDIM       (boş)            "bu kişi artık bende" — yeni kart eski karta söyler
 *   5  SOS            rec_body_t       yardım çağrısı: merkeze yönlü + çevreye 2 atlama yayılır
 *   6  DURUM          durum_body_t     kişinin durumu değişti (ekip yolda, güvende, ...)
 *   7  MOD            mod_body_t       yönetici: ağı ACİL / NORMAL moda al (imzalı, tüm ağa)
 *   8  TASINDIM_ONAY  (boş)            eski kart TAŞINDIM'ı aldı
 *   9  KAYIT          rec_body_t       kayıt eşitleme: bina kartı → yakındaki kurtarıcı kartı
 *   10 KURTARICI      (boş)            kurtarıcı kartının "ben buradayım" sinyali (1 atlama)
 */
enum {
    PKT_MESAJ         = 1,
    PKT_ONAY          = 2,
    PKT_SAKLANDI      = 3,
    PKT_TASINDIM      = 4,
    PKT_SOS           = 5,
    PKT_DURUM         = 6,
    PKT_MOD           = 7,
    PKT_TASINDIM_ONAY = 8,
    PKT_KAYIT         = 9,
    PKT_KURTARICI     = 10,
};

// MESAJ gövdesi: [hazir][name_len][ad ...][metin ...]   (metin uzunluğu = body_len - 2 - name_len)
typedef struct __attribute__((packed)) {
    uint8_t hazir;             // hazır mesaj kodu (§9), 0 = yok
    uint8_t name_len;          // gönderenin adı (bayt)
} chat_body_t;

// ONAY / SAKLANDI gövdesi: [acked_type][orig_hops][name_len][ad ...]
typedef struct __attribute__((packed)) {
    uint8_t acked_type;        // neye cevap: PKT_MESAJ veya PKT_SOS
    uint8_t orig_hops;         // asıl paket kaç atlamada ulaştı
    uint8_t name_len;          // cevaplayanın adı (alıcı kişi / merkez kartı)
} reply_body_t;

// SOS / KAYIT gövdesi: sabit 41 bayt + [ad ...][not ...]
typedef struct __attribute__((packed)) {
    uint8_t  status;           // durum (§8): YARDIM veya OLASI_MAHSUR
    uint8_t  version;          // sürüm: her güncellemede +1. Büyük olan kazanır.
    uint8_t  tc[3];            // TC kodu (§10), 24 bit LE. 0xFFFFFF = verilmedi
    uint8_t  close_hash[4];    // kapatma sırrının özeti (§10). 0 = yok
    uint8_t  origin_card[CARD_ID_LEN];  // SOS'un ilk girdiği bina kartı
    geo_t    origin_loc;       // o binanın sabit konumu (her zaman var)
    geo_t    gps;              // telefonun GPS konumu (0,0 = yok)
    uint8_t  gps_acc;          // GPS doğruluğu, 10 m birimi (0 = bilinmiyor)
    uint16_t needs;            // ihtiyaç bit maskesi (§9)
    uint8_t  people;           // kaç kişi (0 = belirtilmedi)
    int8_t   floor;            // kat (-128 = belirtilmedi)
    uint32_t phone_time;       // telefonun saati, unix saniye (kartın gerçek saati yok)
    uint8_t  name_len;         // ardından ad, sonra kısa not
} rec_body_t;

_Static_assert(sizeof(rec_body_t) == 41, "rec_body 41 bayt olmali");

// DURUM gövdesi (18 bayt). Başlıktaki src_person = durumu değişen kişi
// (0 ise kişi kimliği bilinmiyor demektir, tc alanıyla eşleştirilir).
typedef struct __attribute__((packed)) {
    uint8_t  status;           // yeni durum (§8)
    uint8_t  version;          // yeni sürüm
    uint8_t  tc[3];            // TC kodu (bilinmiyorsa 0xFFFFFF)
    uint8_t  by_role;          // kim değiştirdi (BY_*)
    uint32_t by_person;        // değiştiren kişi (0 = kart kendisi)
    uint8_t  proof[8];         // kanıt: BY_KISI → kapatma sırrı, BY_YETKILI/TOPLANMA → imza
} durum_body_t;

// MOD gövdesi (21 bayt). İmza: kartların ortak yönetici anahtarı ile (PIN'den türetilir).
typedef struct __attribute__((packed)) {
    uint8_t  mode;             // MODE_NORMAL / MODE_ACIL
    geo_t    merkez;           // koordinasyon merkezinin konumu (SOS'lar buraya yönlenir)
    uint32_t seq;              // artan sayaç: eski komut tekrar yayılarak kullanılamaz
    uint8_t  mac[8];           // HMAC-SHA256(anahtar, ilk 13 bayt) ilk 8 baytı
} mod_body_t;

/* -------------------------------------------------------------------------------------
 *  §6  BAYRAKLAR (flags)
 * -------------------------------------------------------------------------------------
 */
#define FLAG_YONLENDIRILDI  0x01   // eski kart, yönlendirme notuna bakıp yeni karta gönderdi
#define FLAG_ARAMA          0x02   // sınırlı arama: hedef çevresinde (SOS'ta kaynak çevresinde) yayıl
#define FLAG_ACIL           0x04   // gönderen kart ACİL modda (bu bayrağı gören kart da ACİL'e geçer)
#define FLAG_OTOMATIK       0x08   // SOS'u kişi değil sistem oluşturdu (olası mahsur)
#define FLAG_TEK_ATLAMA     0x10   // hiç aktarılmaz (kurtarıcı eşitlemesi)
#define FLAG_DENEME_SHIFT   6      // bit 6-7: tekrar deneme sayısı (aynı paketin tekrarı ayırt edilsin)
#define FLAG_DENEME_MASK    0xC0

/* -------------------------------------------------------------------------------------
 *  §7  YÖNLENDİRME KURALLARI (kısa özet; ayrıntısı mesh.c'de)
 * -------------------------------------------------------------------------------------
 *
 *   Tekrar ayıklama : (kaynak kart, msg_id, tür, bayraklar, hedef kart) daha önce görüldüyse atılır.
 *   Yönlü dalga     : kart, hedefe uzaklığı son aktarandan en az PROGRESS_M daha azsa aktarır.
 *                     Şehir çapında "herkese yay" (flooding) YOK. Tek istisna: MOD komutu.
 *   Yakın çevre     : SOS / DURUM / KAYIT ilk LOCAL_SPREAD_HOPS atlamada yönden bağımsız yayılır,
 *                     böylece yakındaki kurtarıcı kartları merkezi beklemeden duyar.
 *   Sınırlı arama   : son tekrar denemesinde ARAMA bayrağı: hedef çevresindeki her kart aktarır.
 *   Kişi taşındı    : telefon yeni karta HELLO'da eski kartını söyler → yeni kart eski karta
 *                     TAŞINDIM yollar → eski kart "kişi → yeni kart" notunu saklar, sonra gelen
 *                     mesajları YONLENDIRILDI bayrağıyla yeni karta iletir.
 *   Tembel güncelleme: ONAY, teslim eden kartın kimliğini ve konumunu taşır; gönderenin telefonu
 *                     ipucunu buna göre günceller. Ayrıca duyuru yapılmaz.
 *   Öncelik         : SOS/DURUM/MOD > ONAY/TAŞINDIM > sohbet. ACİL modda kanal dolarsa önce
 *                     sohbet atılır, SOS asla atılmaz.
 *
 * -------------------------------------------------------------------------------------
 *  §8  DURUMLAR (kişinin durumu)
 * -------------------------------------------------------------------------------------
 *
 *   Değer  Metin          Anlamı                                      Kurtarıcı grubu
 *   0      BILINMIYOR     hiç bilgi yok                                bilinmiyor
 *   1      CEVAPSIZ       telefon "güvende misin?" sorusuna cevap      bilinmiyor
 *                         vermedi
 *   2      YARDIM         kişi yardım istedi (SOS)                     TEHLİKEDE
 *   3      OLASI_MAHSUR   10 dk cevapsız + hareketsiz → otomatik SOS   TEHLİKEDE
 *   4      EKIP_YOLDA     bir kurtarıcı "Aldım" dedi                   TEHLİKEDE
 *   5      GUVENDE        kişi / yetkili / toplanma alanı onayladı     güvende
 *   6      IZLENIYOR      güvendeydi ama tekrar riskli yerde görüldü   TEHLİKEDE
 *
 *   "Güvende" kaydı SİLİNMEZ, sadece işaretlenir. Yardım kaydını sadece GÖNDEREN (kapatma
 *   sırrıyla) veya YETKİLİ (PIN ile giriş yapmış telefon) / TOPLANMA kartı kapatabilir.
 */
enum {
    ST_BILINMIYOR   = 0,
    ST_CEVAPSIZ     = 1,
    ST_YARDIM       = 2,
    ST_OLASI_MAHSUR = 3,
    ST_EKIP_YOLDA   = 4,
    ST_GUVENDE      = 5,
    ST_IZLENIYOR    = 6,
    ST_COUNT
};

// Kartın rolü
enum { ROLE_BINA = 0, ROLE_KURTARICI = 1, ROLE_TOPLANMA = 2, ROLE_MERKEZ = 3, ROLE_COUNT };

// Ağın modu
enum { MODE_NORMAL = 0, MODE_ACIL = 1 };

// Durumu kim değiştirdi (DURUM paketi, by_role)
enum { BY_KISI = 1, BY_KURTARICI = 2, BY_YETKILI = 3, BY_TOPLANMA = 4, BY_KART = 5 };

/* -------------------------------------------------------------------------------------
 *  §9  HAZIR MESAJ KODLARI ve İHTİYAÇ MASKESİ
 * -------------------------------------------------------------------------------------
 *
 *   Sohbette: SEND komutundaki HAZIR_KOD. Metin boş + hazır kod = JETON HARCAMAZ
 *   (ACİL modda kanal çok dolunca sadece bunlar gider).
 *   Metni kartlar değil telefonlar gösterir; kod → Türkçe metin eşlemesi uygulamadadır.
 */
enum {
    // Durum
    HZ_IYIYIM            = 1,   // "İyiyim"
    HZ_TOPLANMADAYIM     = 2,   // "Toplanma alanındayım"
    HZ_ENKAZ_ALTINDAYIM  = 3,   // "Enkaz altındayım"
    HZ_YARALIYIM         = 4,   // "Yaralıyım"
    HZ_MAHSUR            = 5,   // "Mahsur kaldım (bina ayakta, çıkamıyorum)"
    HZ_YANIMDA_YARALI    = 6,   // "Yanımda yaralı var"
    // İhtiyaç
    HZ_SU                = 10,  // "Su lazım"
    HZ_ILAC              = 11,  // "İlaç lazım"
    HZ_BARINMA           = 12,  // "Barınma / battaniye lazım"
    HZ_GIDA              = 13,  // "Gıda lazım"
    HZ_BEBEK             = 14,  // "Bebek maması / bez lazım"
    // Tehlike
    HZ_GAZ               = 20,  // "Gaz kokusu var"
    HZ_YANGIN            = 21,  // "Yangın var"
    HZ_COKME             = 22,  // "Bina çökmek üzere"
    // Özel durum
    HZ_ENGELLI           = 30,  // "Engelli / yatalak birey var"
    HZ_COCUK             = 31,  // "Çocuk yalnız"
    HZ_YASLI             = 32,  // "Yaşlı yalnız"
};

/*   SOS'ta ihtiyaçlar tek tek kod yerine 16 bitlik maske olarak gider (IHTIYAC_HEX, ör. 0011):
 */
#define NEED_ENKAZ      (1u << 0)
#define NEED_YARALI     (1u << 1)
#define NEED_MAHSUR     (1u << 2)
#define NEED_YANIMDA_YARALI (1u << 3)
#define NEED_SU         (1u << 4)
#define NEED_ILAC       (1u << 5)
#define NEED_BARINMA    (1u << 6)
#define NEED_GIDA       (1u << 7)
#define NEED_BEBEK      (1u << 8)
#define NEED_GAZ        (1u << 9)
#define NEED_YANGIN     (1u << 10)
#define NEED_COKME      (1u << 11)
#define NEED_ENGELLI    (1u << 12)
#define NEED_COCUK      (1u << 13)
#define NEED_YASLI      (1u << 14)
#define NEED_COUNT      15

/* -------------------------------------------------------------------------------------
 *  §10  TC KODU ve KAPATMA SIRRI (bunları TELEFON hesaplar, kart sadece taşır/karşılaştırır)
 * -------------------------------------------------------------------------------------
 *
 *   TC KODU: TC numarası telefondan HİÇ çıkmaz. Ağda 6 haneli kod gezer:
 *       h   = SHA-256( TC'nin 11 haneli ASCII metni )        ör. "10000000146"
 *       kod = (h[0]<<24 | h[1]<<16 | h[2]<<8 | h[3]) mod 1000000
 *     Aynı kodu Türkiye'de ~60 farklı TC verir → koddan TC bulunamaz, ama aynı binadaki
 *     birkaç düzine kişi arasında çakışma neredeyse imkânsız. Toplanma alanındaki görevli ve
 *     yakınını arayan kişi de aynı hesabı yapar.
 *
 *   KAPATMA SIRRI: yardım kaydını sadece gönderen kapatabilsin diye.
 *       sir   = 8 rastgele bayt (SOS'tan önce telefon üretir ve saklar)
 *       ozet  = SHA-256(sir) ilk 4 bayt  → SOS komutunda 8 hex hane olarak gönderilir
 *     Kişi kurtarılınca "GUVENDE <sir 16 hex>" gönderir; kartlar SHA-256(sir) ile özeti
 *     karşılaştırır. Sır bir kez kullanılır; yeni SOS için yeni sır üretilir.
 *
 * -------------------------------------------------------------------------------------
 *  §11  BLUETOOTH (BLE) YAYINLARI
 * -------------------------------------------------------------------------------------
 *
 *   Kartın yayını (reklam), telefon tararken görür:
 *     - Ad (scan response): kartın adı, ör. "ACIL-FATIH-12", "KURTARMA-01", "TOPLANMA-PARK-1"
 *     - Üretici verisi (manufacturer data), 13 bayt:
 *         FF FF  'A' 'M'  01  <rol>  <mod>  <kart kimliği 6 bayt>
 *       mod = 1 (ACİL) görülürse telefon "Güvende misin?" bildirimini kendisi gösterir ve
 *       aşağıdaki "buradayım" yayınını başlatır.
 *
 *   Telefonun "buradayım" yayını (yoklama cevabı, BAĞLANTI GEREKMEZ), sadece ACİL modda:
 *     - Üretici verisi, 12 bayt:  (Flutter'da manufacturerId = 0xFFFF, data = 'A' 'M' 02 ...)
 *         FF FF  'A' 'M'  02  <kişi 4 bayt LE>  <durum §8>  <pil %>  <bayraklar>
 *       bayraklar: bit0 = hareket ediyor, bit1 = kurtarıcı telefonu (listede gösterilmez)
 *     - Telefon "Güvende misin?" sorusuna 10 dk cevap alamaz ve hareketsizse durumu
 *       OLASI_MAHSUR yapar. Bunu duyan kart kişi adına OTOMATİK SOS oluşturur.
 *     - Toplanma alanı kartı bu yayını duyunca kişiyi GÜVENDE işaretler.
 */
#define ADV_MAGIC0          'A'
#define ADV_MAGIC1          'M'
#define ADV_KIND_CARD       1
#define ADV_KIND_PHONE      2
#define PHONE_FLAG_HAREKET   0x01
#define PHONE_FLAG_KURTARICI 0x02

/* -------------------------------------------------------------------------------------
 *  §12  BLUETOOTH SATIR KOMUTLARI (telefon ↔ kart)
 * -------------------------------------------------------------------------------------
 *
 *   Servis: Nordic UART Service (NUS)
 *     Servis  6E400001-B5A3-F393-E0A9-E50E24DCCA9E
 *     RX      6E400002-...  telefon YAZAR  (write / write without response)
 *     TX      6E400003-...  telefon BİLDİRİM alır (notify)
 *   Bağlanınca MTU 247 iste. Her komut bir satırdır ve '\n' ile biter. UTF-8.
 *   '\n' yazılmazsa kart, veri 150 ms durunca satırı yine çalıştırır (nRF Connect / LightBlue için).
 *   Uygulama yine de '\n' göndersin: art arda hızlı komutlar ancak böyle ayrılır.
 *   Kartın cevabı birden fazla bildirime bölünebilir: '\n' gelene kadar birleştir.
 *   Bir karta aynı anda en fazla 4 telefon bağlanır; ACİL modda bağlan → gönder → ayrıl.
 *   Alanlar boşlukla ayrılır; ad içinde boşluk olmaz (uygulama '_' koyar). "-" = boş.
 *
 *   ── TELEFON → KART ──────────────────────────────────────────────────────────────────
 *   HELLO <KISI> <ad> [<ONCEKI_KART|-> [<ONCEKI_KONUM|->]]
 *        Bağlanınca ilk iş. Önceki kart bu karttan farklıysa kart, eskisine TAŞINDIM yollar.
 *   SEND <KISI> <IPUCU_KART> <IPUCU_KONUM> <HAZIR_KOD> [metin]
 *        Sohbet. IPUCU = alıcının bildiğin son kartı ve konumu (paylaşılan QR'dan / son ACK'ten).
 *        HAZIR_KOD 0 = yok. Metin en fazla 48 bayt.
 *   SOS <YARDIM|OLASI_MAHSUR> <TC_KOD|-> <KAPATMA_OZETI|-> <GPS|-> <DOGRULUK_M> <IHTIYAC_HEX>
 *       <KISI_SAYISI> <KAT|-> <ZAMAN_UNIX|-> [not]
 *        Yardım çağrısı. Tekrar gönderilirse sürüm artar (güncelleme). Ör:
 *        SOS YARDIM 482915 9F3A11C2 39.74713,39.49048 30 0011 2 3 1765720000 sol daire
 *   GUVENDE [KAPATMA_SIRRI]      Kurtarıldım / güvendeyim. Yardım kaydı varsa sır şart.
 *   ALDIM <KISI>                 Kurtarıcı: "bu kişiye gidiyorum" → EKIP_YOLDA. Herkes kurtarıcı olabilir.
 *   LISTE                        Karttaki kayıtlar (önce tehlikede, sonra bilinmiyor, sonra güvende).
 *   YAKIN                        Bu kartın yakınında görülen telefonlar (yoklama sonucu).
 *   ARA <TC_KOD>                 Yakınını ara: sadece durum döner, KONUM ASLA dönmez.
 *   KURTARICI                    Bu bağlantıya yeni SOS / durum değişiklikleri anında gelsin.
 *                                Kurtarıcı uygulaması bunu HELLO'dan ÖNCE göndersin: toplanma kartı
 *                                HELLO diyen herkesi "güvende" işaretler, kurtarıcıları işaretlemez.
 *   JETON                        Kalan mesaj hakkı (ACİL modda).
 *   BILGI                        Kart bilgisi.
 *   YETKILI <PIN>                Yetkili girişi (belediye / AFAD). Art arda 5 yanlış PIN'de kart
 *                                5 dk kilitlenir ve bağlantıyı koparır. Aşağıdakiler girişi ister:
 *     KAPAT <KISI>               Yardım kaydını kapat (GÜVENDE).
 *     GORULDU <TC_KOD>           Toplanma alanında gözle görüldü (telefonu olmayan / binada kalan).
 *     MOD <ACIL|NORMAL>          Ağın modunu değiştir (imzalı, tüm ağa yayılır).
 *     KUR ROL <BINA|KURTARICI|TOPLANMA|MERKEZ>
 *     KUR AD <ad>                Kartın görünen adı (ör. ACIL-FATIH-12).
 *     KUR KONUM <lat,lon>        Kartın sabit konumu. YÖNLÜ DALGA İÇİN ŞART.
 *     KUR MERKEZ <lat,lon|->     Koordinasyon merkezinin konumu (MOD komutuyla da yayılır).
 *     KUR PIN <yeni_pin>         Tüm kartlarda aynı olmalı (imzalar bununla doğrulanır).
 *     KUR WIFI <ssid> <sifre>    Sadece MERKEZ kartı: yerel ağ (internet gerekmez).
 *     KUR SUNUCU <http://ip:port|->   Sadece MERKEZ kartı: Spring sunucusu.
 *     KUR DEMO <KART|->          Masa testi: bu karttan DOĞRUDAN gelen paketleri duymazdan gel.
 *
 *   ── KART → TELEFON ──────────────────────────────────────────────────────────────────
 *   INFO <KART> <AD> <ROL> <MOD> <KONUM> <MERKEZ> <TEL_SAYISI> <KAYIT_SAYISI> <HAVA_YUZDE>
 *   ID <KART> <KONUM> <KISI> <ROL> <MOD>      HELLO kabul edildi (KART+KONUM = senin yeni ipucun)
 *   SENT <MSGID> <KISI>                       mesaj karta ulaştı, yayılıyor              (✓)
 *   ACK <MSGID> <KISI> <KART> <KONUM> <ATLAMA> <ad>
 *                                             alıcının telefonuna ulaştı (✓✓). KART+KONUM =
 *                                             alıcının GÜNCEL ipucu, uygulama kaydetmeli.
 *   STORED <MSGID> <KISI> <KART> <KONUM> <ATLAMA>
 *                                             alıcının kartına ulaştı, kişi bağlanınca iletilecek
 *   TIMEOUT <MSGID> <KISI>                    cevap gelmedi
 *   MSG <MSGID> <KIMDEN> <KART> <KONUM> <ATLAMA> <HAZIR_KOD> <ad>|<metin>
 *                                             sana mesaj. KART+KONUM = gönderenin ipucu (cevap için)
 *   JETON <KALAN> <SONRAKI_SN>                ACİL modda kalan mesaj hakkı
 *   SOS_OK <MSGID> <SURUM>                    SOS karta ulaştı, merkeze yayılıyor
 *   MERKEZ_ALDI <KISI>                        SOS koordinasyon merkezine ulaştı
 *   DURUM_DEGISTI <KISI> <DURUM> <KIM>        kişinin durumu değişti (KIM: 1 kişi, 2 kurtarıcı,
 *                                             3 yetkili, 4 toplanma alanı, 5 kart)
 *   REC <KISI> <DURUM> <SURUM> <TC_KOD|-> <BINA_KART> <BINA_KONUM> <GPS|-> <DOGRULUK_M>
 *       <IHTIYAC_HEX> <KISI_SAYISI> <KAT|-> <DK_ONCE> <ATLAMA> <OTOMATIK> <ad|->|<not>
 *                                             bir kayıt (LISTE cevabı / KURTARICI bildirimi)
 *   LISTE_SON <ADET>
 *   GORULEN <KISI> <DURUM> <RSSI_ORT> <RSSI_EN_IYI> <ILK_DK> <SON_DK> <SAYI> <PIL> <HAREKET>
 *   YAKIN_SON <ADET>
 *   SONUC <TC_KOD> <IYI|YARDIM_BEKLIYOR|EKIP_YOLDA|HABER_YOK> <DK_ONCE|->
 *   MOD <NORMAL|ACIL>                         ağın modu değişti
 *   OK <KOMUT>
 *   ERR <aciklama>
 */
