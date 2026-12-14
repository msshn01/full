#pragma once
/* =====================================================================================
 *  app.h — kart yazılımının iç modülleri arasındaki ortak tanımlar
 *
 *  Modüller:
 *    main.c       açılış, ayarlar (NVS), ana döngü, BOOT butonu
 *    util.c       kimlik / konum / metin yardımcıları
 *    sha256.c     SHA-256 ve HMAC (TC kodu, kapatma sırrı, yönetici imzası)
 *    lora.c       SX1278 radyo sürücüsü
 *    mesh.c       LoRa ağı: tekrar ayıklama, öncelikli kuyruk, yönlü dalga, sohbet,
 *                 yönlendirme notları, bekleyen mesajlar, tekrar denemeler, kanal doluluğu
 *    emergency.c  acil durum: kişi kayıtları, SOS, DURUM, ACİL/NORMAL mod, jetonlar,
 *                 yoklama (yakında görülenler), kurtarıcı eşitlemesi
 *    phone.c      Bluetooth: telefon bağlantıları, satır komutları, yoklama taraması
 *    display.c    OLED ekran
 *    gateway.c    MERKEZ kartı: USB seri JSON + Wi-Fi ile Spring sunucusuna gönderim
 *
 *  Eşzamanlılık: NimBLE kendi görevinde çalışır ve sadece kuyruğa yazar. Diğer her şey
 *  ana döngüde, tek görevde çalışır → tablolar için kilit gerekmez.
 * ===================================================================================== */

#include <stdbool.h>
#include <stdint.h>
#include <stddef.h>
#include <stdio.h>
#include <string.h>
#include <stdarg.h>
#include <inttypes.h>
#include "esp_log.h"
#include "config.h"
#include "protocol.h"

#define TC_NONE 0xFFFFFFu        // TC kodu verilmedi

// ---------------------------------------------------------------- util.c
extern uint8_t  g_my_card[CARD_ID_LEN];   // bu kartın kimliği (MAC)
extern uint16_t g_my_tag;                 // MAC'in son 2 baytı (relay_tag)

int64_t  now_ms(void);
uint32_t now_s(void);
uint32_t rand32(void);

bool     card_eq(const uint8_t *a, const uint8_t *b);
void     card_cpy(uint8_t *dst, const uint8_t *src);
bool     card_zero(const uint8_t *a);
uint16_t card_tag(const uint8_t *card);
void     card_to_hex(const uint8_t *card, char out[13]);
bool     hex_to_bytes(const char *s, uint8_t *out, int n);

bool     parse_person(const char *s, uint32_t *out);
void     person_to_hex(uint32_t p, char out[9]);

bool     geo_valid(const geo_t *g);
bool     parse_geo(const char *s, geo_t *out);      // "39.74713,39.49048" veya "-"
void     geo_to_str(const geo_t *g, char *out, int n);
void     geo_part_str(int32_t v, char *out, int n); // tek koordinat: "39.74713"
float    geo_dist_m(const geo_t *a, const geo_t *b);

uint32_t tc_get(const uint8_t b[3]);
void     tc_put(uint8_t b[3], uint32_t tc);
bool     parse_tc(const char *s, uint32_t *out);    // "482915" veya "-"
void     tc_to_str(uint32_t tc, char out[8]);

void     utf8_trim(char *s, size_t max_bytes);       // UTF-8 karakter ortasından kesmeden kısalt
void     sanitize_name(char *s);                     // boşluk, '|' ve kontrol karakteri → '_'
void     sanitize_text(char *s);                     // kontrol karakterleri → ' '
char    *next_tok(char **p);                         // boşlukla ayrılmış sıradaki kelime

const char *status_name(uint8_t st);
int         status_from_name(const char *s);
const char *role_name(uint8_t role);
int         role_from_name(const char *s);
const char *type_name(uint8_t type);
const char *need_name(int bit);

// ---------------------------------------------------------------- sha256.c
void mesh_sha256(const void *data, size_t len, uint8_t out[32]);
void mesh_hmac_sha256(const uint8_t *key, size_t key_len, const void *msg, size_t msg_len, uint8_t out[32]);

// ---------------------------------------------------------------- main.c (ayarlar)
typedef struct {
    uint8_t  role;                       // ROLE_*
    uint8_t  mode;                       // MODE_NORMAL / MODE_ACIL (yeniden başlasa da korunur)
    char     name[CARD_NAME_MAX + 1];    // görünen ad
    geo_t    loc;                        // kartın sabit konumu
    geo_t    merkez;                     // koordinasyon merkezi
    char     pin[13];                    // yetkili PIN'i
    uint32_t mode_seq;                   // son kabul edilen MOD komutunun sayacı
    uint8_t  ignore_card[CARD_ID_LEN];   // masa testi: bu karttan doğrudan gelenleri duyma
    char     wifi_ssid[33];
    char     wifi_pass[65];
    char     server[96];                 // ör. http://192.168.1.20:8080
} settings_t;

extern settings_t g_cfg;
void         settings_save(void);
const geo_t *merkez_loc(void);           // MERKEZ kartının kendisi ise kendi konumu
void         admin_mac(const void *msg, size_t len, uint8_t out[8]);

// ---------------------------------------------------------------- lora.c
bool lora_init(void);
int  lora_send(const uint8_t *data, int len);    // döner: havada kalma süresi (ms)
void lora_start_receive(void);
int  lora_receive(uint8_t *data, int max_len, int *rssi, float *snr);  // 0 yok, -1 bozuk
bool lora_channel_busy(void);

// ---------------------------------------------------------------- phone.c
typedef struct {
    bool     used;
    uint16_t conn;                       // BLE bağlantı numarası
    bool     notify;                     // telefon TX bildirimlerini açtı mı
    bool     hello;                      // HELLO geldi mi
    bool     admin;                      // YETKILI girişi yaptı mı
    bool     rescuer;                    // KURTARICI: yeni kayıtlar anında gelsin
    uint32_t person;
    char     name[NAME_MAX + 1];
    char     line[LINE_MAX];
    int      line_len;
    int64_t  last_rx_ms;                 // son veri ne zaman geldi (satır sonu yoksa bekleme süresi)
} phone_t;

void     phone_init(void);
void     phone_poll(void);
bool     phone_send(phone_t *ph, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
void     phone_send_all(bool rescuers_only, const char *fmt, ...) __attribute__((format(printf, 2, 3)));
phone_t *phone_by_person(uint32_t person);
int      phone_count(void);
void     phone_adv_refresh(void);

// ---------------------------------------------------------------- mesh.c
enum { PEND_CHAT = 1, PEND_TASINDIM, PEND_SOS, PEND_DURUM };

void     mesh_init(void);
void     mesh_on_lora(const uint8_t *data, int len, int rssi);
void     mesh_tick(void);
uint16_t mesh_new_msg_id(void);
uint16_t mesh_last_msg_id(void);         // en son oluşturulan paketin numarası
void     mesh_header_init(pkt_header_t *h, uint8_t type, uint32_t src_person, uint32_t dst_person,
                          const uint8_t *hint_card, const geo_t *target, uint8_t max_hops);
bool     mesh_send(const packet_t *p, int delay_ms);
bool     mesh_send_tracked(const packet_t *p, uint8_t kind, uint32_t person);
bool     mesh_pending_done(uint8_t kind, uint16_t msg_id, uint32_t person);
void     mesh_build_reply(packet_t *out, const packet_t *orig, uint8_t type, uint8_t acked_type,
                          const char *name);
float    mesh_duty_percent(void);
int      mesh_queue_len(void);
int      mesh_inbox_count(void);
uint32_t mesh_rx_count(void);
uint32_t mesh_tx_count(void);

void chat_on_hello(phone_t *ph, const uint8_t *prev_card, const geo_t *prev_loc);
void chat_send_from_phone(phone_t *ph, uint32_t dst, const uint8_t *hint_card,
                          const geo_t *hint_loc, uint8_t hazir, const char *text);

// ---------------------------------------------------------------- emergency.c
typedef struct {
    bool     used;
    // used ile person arasındaki dolgu baytında: yapının boyutu değişmez, kalıcı bellekteki eski kayıtlar okunmaya devam eder
    uint8_t  safe_version;               // bu kartın kabul ettiği en son GÜVENDE'nin sürümü (0 = hiç)
    uint32_t person;                     // 0 = kişi kimliği bilinmiyor (sadece TC kodu var)
    uint8_t  status;
    uint8_t  version;
    uint8_t  by_role;                    // son değişikliği kim yaptı
    uint8_t  hops;                       // bu karta kaç atlamada geldi
    uint32_t tc;
    uint8_t  close_hash[4];
    uint8_t  origin_card[CARD_ID_LEN];
    geo_t    origin_loc;
    geo_t    gps;
    uint8_t  gps_acc;
    uint16_t needs;
    uint8_t  people;
    int8_t   floor;
    uint32_t phone_time;
    bool     has_sos;                    // SOS bilgisi (ad, konum, ihtiyaç) var mı
    bool     otomatik;
    bool     merkez_acked;               // merkez SOS'u aldı (kaynak kartta)
    char     name[NAME_MAX + 1];
    char     text[SOS_TEXT_MAX + 1];
    uint32_t updated_s;                  // bu kartın saatine göre son güncelleme
    uint32_t last_sync_s;                // kurtarıcıya en son ne zaman verildi
    uint32_t order;                      // geliş sırası (kuyruk)
} record_t;

void emergency_init(void);
void emergency_tick(void);
bool emergency_is_acil(void);
void emergency_set_mode(uint8_t mode, const char *why);
void emergency_note_acil_flag(void);
void emergency_boot_button(void);
bool emergency_on_packet(const packet_t *p, int rssi);   // true: aktarılmasın
bool emergency_on_reply(const packet_t *p);              // SOS'un merkez ONAY'ı
void emergency_on_beacon(uint32_t person, int rssi, uint8_t status, uint8_t battery, uint8_t flags);
void emergency_on_hello(phone_t *ph);
int  emergency_chat_check(phone_t *ph, bool has_text);   // 0: gönderilebilir
bool emergency_cmd(phone_t *ph, const char *cmd, char *args);
int  emergency_record_count(void);
int  emergency_active_count(void);
int  emergency_presence_count(void);

// ---------------------------------------------------------------- display.c
void display_init(void);
void display_event(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
void display_refresh(void);
void display_fatal(const char *l1, const char *l2);

// ---------------------------------------------------------------- gateway.c
void gateway_init(void);
void gateway_report(const record_t *r, const char *event);
