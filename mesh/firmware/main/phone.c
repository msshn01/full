/* phone.c — telefonlarla Bluetooth (BLE) iletişimi
 *
 *  1. Bağlantılı: Nordic UART Service üzerinden düz metin satırları (protocol.h §12).
 *     Aynı anda en fazla MAX_PHONES telefon.
 *  2. Bağlantısız: kartın yayını (rol + mod), telefonların "buradayım" yayınlarını
 *     dinleme (yoklama, protocol.h §11).
 *
 *  NimBLE kendi görevinde çalışır; oradan gelen her olay kuyruğa yazılır, ana döngü
 *  phone_poll() ile sırayla işler. Böylece tablolar tek görevden kullanılır.
 */
#include "app.h"
#include <stdlib.h>
#include "freertos/FreeRTOS.h"
#include "freertos/queue.h"
#include "freertos/task.h"
#include "nimble/nimble_port.h"
#include "nimble/nimble_port_freertos.h"
#include "host/ble_hs.h"
#include "host/util/util.h"
#include "services/gap/ble_svc_gap.h"
#include "services/gatt/ble_svc_gatt.h"

static const char *TAG = "tel";

#define BLE_CHUNK_MAX 244            // MTU 247 - 3

static phone_t s_phones[MAX_PHONES];

// PIN tahminine karşı: kart genelinde art arda yanlış deneme sayısı ve kilit
static int      s_pin_fails;
static uint32_t s_pin_lock_until_s;

// ===================================================================== NimBLE görevi → ana döngü kuyruğu

enum { EV_CONNECT, EV_DISCONNECT, EV_SUBSCRIBE, EV_DATA, EV_BEACON };

typedef struct {
    uint8_t  kind;
    uint8_t  notify;
    uint16_t conn;
    uint16_t len;
    int8_t   rssi;
    uint8_t  status, battery, flags;
    uint32_t person;
    char     data[BLE_CHUNK_MAX];
} ble_event_t;

static QueueHandle_t   s_queue;
static uint16_t        s_tx_handle;
static uint8_t         s_own_addr_type;
static volatile int    s_conn_count;
static volatile bool   s_synced;

// NUS UUID'leri (bayt sırası ters yazılır)
static const ble_uuid128_t NUS_SVC_UUID = BLE_UUID128_INIT(
    0x9E, 0xCA, 0xDC, 0x24, 0x0E, 0xE5, 0xA9, 0xE0, 0x93, 0xF3, 0xA3, 0xB5, 0x01, 0x00, 0x40, 0x6E);
static const ble_uuid128_t NUS_RX_UUID = BLE_UUID128_INIT(
    0x9E, 0xCA, 0xDC, 0x24, 0x0E, 0xE5, 0xA9, 0xE0, 0x93, 0xF3, 0xA3, 0xB5, 0x02, 0x00, 0x40, 0x6E);
static const ble_uuid128_t NUS_TX_UUID = BLE_UUID128_INIT(
    0x9E, 0xCA, 0xDC, 0x24, 0x0E, 0xE5, 0xA9, 0xE0, 0x93, 0xF3, 0xA3, 0xB5, 0x03, 0x00, 0x40, 0x6E);

static void ble_advertise(void);
static void ble_scan_start(void);

static void push_simple(uint8_t kind, uint16_t conn, uint8_t notify)
{
    ble_event_t ev = { .kind = kind, .conn = conn, .notify = notify };
    xQueueSend(s_queue, &ev, 0);
}

// Telefon RX'e yazdı
static int nus_access(uint16_t conn_handle, uint16_t attr_handle, struct ble_gatt_access_ctxt *ctxt, void *arg)
{
    if (ctxt->op != BLE_GATT_ACCESS_OP_WRITE_CHR) return BLE_ATT_ERR_UNLIKELY;
    ble_event_t ev = { .kind = EV_DATA, .conn = conn_handle };
    uint16_t len = 0;
    if (ble_hs_mbuf_to_flat(ctxt->om, ev.data, sizeof(ev.data), &len) != 0) return BLE_ATT_ERR_UNLIKELY;
    ev.len = len;
    xQueueSend(s_queue, &ev, 0);
    return 0;
}

static const struct ble_gatt_svc_def s_gatt_svcs[] = {
    {
        .type = BLE_GATT_SVC_TYPE_PRIMARY,
        .uuid = &NUS_SVC_UUID.u,
        .characteristics = (struct ble_gatt_chr_def[]) {
            {
                .uuid = &NUS_RX_UUID.u,                 // telefon → kart
                .access_cb = nus_access,
                .flags = BLE_GATT_CHR_F_WRITE | BLE_GATT_CHR_F_WRITE_NO_RSP,
            },
            {
                .uuid = &NUS_TX_UUID.u,                 // kart → telefon
                .access_cb = nus_access,
                .flags = BLE_GATT_CHR_F_NOTIFY,
                .val_handle = &s_tx_handle,
            },
            { 0 },
        },
    },
    { 0 },
};

// Yakındaki bir cihazın yayını: bizim telefon "buradayım" yayını mı?
static void on_discovery(const struct ble_gap_disc_desc *d)
{
    struct ble_hs_adv_fields f;
    if (ble_hs_adv_parse_fields(&f, d->data, d->length_data) != 0) return;
    const uint8_t *m = f.mfg_data;
    if (m == NULL || f.mfg_data_len < 12) return;
    if (m[0] != 0xFF || m[1] != 0xFF || m[2] != ADV_MAGIC0 || m[3] != ADV_MAGIC1 || m[4] != ADV_KIND_PHONE) return;
    ble_event_t ev = { .kind = EV_BEACON };
    ev.person = (uint32_t)m[5] | (uint32_t)m[6] << 8 | (uint32_t)m[7] << 16 | (uint32_t)m[8] << 24;
    ev.status = m[9];
    ev.battery = m[10];
    ev.flags = m[11];
    ev.rssi = d->rssi;
    xQueueSend(s_queue, &ev, 0);
}

static int gap_event(struct ble_gap_event *event, void *arg)
{
    switch (event->type) {
    case BLE_GAP_EVENT_CONNECT:
        if (event->connect.status == 0) {
            s_conn_count++;
            push_simple(EV_CONNECT, event->connect.conn_handle, 0);
        }
        ble_advertise();                                  // yer varsa diğerleri de bağlanabilsin
        break;
    case BLE_GAP_EVENT_DISCONNECT:
        if (s_conn_count > 0) s_conn_count--;
        push_simple(EV_DISCONNECT, event->disconnect.conn.conn_handle, 0);
        ble_advertise();
        break;
    case BLE_GAP_EVENT_SUBSCRIBE:
        if (event->subscribe.attr_handle == s_tx_handle) {
            push_simple(EV_SUBSCRIBE, event->subscribe.conn_handle, event->subscribe.cur_notify);
        }
        break;
    case BLE_GAP_EVENT_ADV_COMPLETE:
        ble_advertise();
        break;
    case BLE_GAP_EVENT_DISC:
        on_discovery(&event->disc);
        break;
    case BLE_GAP_EVENT_DISC_COMPLETE:
        ble_scan_start();
        break;
    case BLE_GAP_EVENT_MTU:
        ESP_LOGI(TAG, "MTU %d (baglanti %d)", event->mtu.value, event->mtu.conn_handle);
        break;
    default:
        break;
    }
    return 0;
}

// Kartın yayını: üretici verisi (rol, mod, kart kimliği) + tarama cevabında ad
static void ble_advertise(void)
{
    if (!s_synced || s_conn_count >= MAX_PHONES) return;
    ble_gap_adv_stop();

    static uint8_t mfg[13];
    mfg[0] = 0xFF;
    mfg[1] = 0xFF;
    mfg[2] = ADV_MAGIC0;
    mfg[3] = ADV_MAGIC1;
    mfg[4] = ADV_KIND_CARD;
    mfg[5] = g_cfg.role;
    mfg[6] = g_cfg.mode;
    memcpy(&mfg[7], g_my_card, CARD_ID_LEN);

    struct ble_hs_adv_fields f = {0};
    f.flags = BLE_HS_ADV_F_DISC_GEN | BLE_HS_ADV_F_BREDR_UNSUP;
    f.mfg_data = mfg;
    f.mfg_data_len = sizeof(mfg);
    if (ble_gap_adv_set_fields(&f) != 0) ESP_LOGW(TAG, "Yayin verisi ayarlanamadi");

    struct ble_hs_adv_fields rsp = {0};
    rsp.name = (const uint8_t *)g_cfg.name;
    rsp.name_len = (uint8_t)strlen(g_cfg.name);
    rsp.name_is_complete = 1;
    if (ble_gap_adv_rsp_set_fields(&rsp) != 0) ESP_LOGW(TAG, "Tarama cevabi ayarlanamadi");

    struct ble_gap_adv_params params = {0};
    params.conn_mode = BLE_GAP_CONN_MODE_UND;
    params.disc_mode = BLE_GAP_DISC_MODE_GEN;
    ble_gap_adv_start(s_own_addr_type, NULL, BLE_HS_FOREVER, &params, gap_event, NULL);
}

// Telefonların "buradayım" yayınlarını dinle (pasif tarama, bağlantıları bozmasın diye %50 pencere)
static void ble_scan_start(void)
{
    if (!s_synced) return;
    struct ble_gap_disc_params dp = {0};
    dp.passive = 1;
    dp.filter_duplicates = 0;            // aynı telefonu tekrar tekrar duymak istiyoruz (RSSI, son görülme)
    dp.itvl = 0x0060;                    // 60 ms
    dp.window = 0x0030;                  // 30 ms
    int rc = ble_gap_disc(s_own_addr_type, BLE_HS_FOREVER, &dp, gap_event, NULL);
    if (rc != 0 && rc != BLE_HS_EALREADY) ESP_LOGW(TAG, "Tarama baslatilamadi: %d", rc);
}

static void on_sync(void)
{
    ble_hs_util_ensure_addr(0);
    ble_hs_id_infer_auto(0, &s_own_addr_type);
    s_synced = true;
    ble_advertise();
    ble_scan_start();
    ESP_LOGI(TAG, "Bluetooth hazir: %s", g_cfg.name);
}

static void host_task(void *param)
{
    nimble_port_run();
    nimble_port_freertos_deinit();
}

void phone_init(void)
{
    s_queue = xQueueCreate(24, sizeof(ble_event_t));
    if (nimble_port_init() != ESP_OK) {
        ESP_LOGE(TAG, "NimBLE baslatilamadi");
        return;
    }
    ble_hs_cfg.sync_cb = on_sync;
    ble_svc_gap_init();
    ble_svc_gatt_init();
    ble_gatts_count_cfg(s_gatt_svcs);
    ble_gatts_add_svcs(s_gatt_svcs);
    ble_svc_gap_device_name_set(g_cfg.name);
    nimble_port_freertos_init(host_task);
}

void phone_adv_refresh(void)
{
    ble_svc_gap_device_name_set(g_cfg.name);
    ble_advertise();
}

// ===================================================================== telefona yazma

static bool notify_chunk(uint16_t conn, const char *data, int len)
{
    for (int attempt = 0; attempt < 5; attempt++) {
        struct os_mbuf *om = ble_hs_mbuf_from_flat(data, (uint16_t)len);
        if (om == NULL) {
            vTaskDelay(pdMS_TO_TICKS(20));            // tampon boşalsın
            continue;
        }
        int rc = ble_gatts_notify_custom(conn, s_tx_handle, om);
        if (rc == 0) return true;
        if (rc != BLE_HS_ENOMEM) return false;
        vTaskDelay(pdMS_TO_TICKS(20));
    }
    return false;
}

static bool send_raw(const phone_t *ph, const char *line, int len)
{
    if (ph == NULL || !ph->used || !ph->notify) return false;
    int mtu = ble_att_mtu(ph->conn);
    int chunk = mtu > 3 ? mtu - 3 : 20;
    if (chunk > BLE_CHUNK_MAX) chunk = BLE_CHUNK_MAX;
    for (int off = 0; off < len; off += chunk) {
        int n = len - off < chunk ? len - off : chunk;
        if (!notify_chunk(ph->conn, line + off, n)) return false;
    }
    return true;
}

static bool vsend(phone_t *ph, const char *fmt, va_list ap)
{
    char buf[400];
    int n = vsnprintf(buf, sizeof(buf) - 1, fmt, ap);
    if (n < 0) return false;
    if (n > (int)sizeof(buf) - 2) n = sizeof(buf) - 2;
    ESP_LOGI(TAG, ">[%d] %.*s", ph ? ph->conn : -1, n, buf);
    buf[n++] = '\n';
    buf[n] = '\0';
    return send_raw(ph, buf, n);
}

bool phone_send(phone_t *ph, const char *fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    bool ok = vsend(ph, fmt, ap);
    va_end(ap);
    return ok;
}

void phone_send_all(bool rescuers_only, const char *fmt, ...)
{
    for (int i = 0; i < MAX_PHONES; i++) {
        phone_t *ph = &s_phones[i];
        if (!ph->used || !ph->notify || (rescuers_only && !ph->rescuer)) continue;
        va_list ap;
        va_start(ap, fmt);
        vsend(ph, fmt, ap);
        va_end(ap);
    }
}

phone_t *phone_by_person(uint32_t person)
{
    if (person == 0) return NULL;
    for (int i = 0; i < MAX_PHONES; i++) {
        if (s_phones[i].used && s_phones[i].hello && s_phones[i].person == person) return &s_phones[i];
    }
    return NULL;
}

int phone_count(void)
{
    int n = 0;
    for (int i = 0; i < MAX_PHONES; i++) n += s_phones[i].used;
    return n;
}

static phone_t *phone_by_conn(uint16_t conn)
{
    for (int i = 0; i < MAX_PHONES; i++) {
        if (s_phones[i].used && s_phones[i].conn == conn) return &s_phones[i];
    }
    return NULL;
}

// ===================================================================== komutlar

static void send_info(phone_t *ph)
{
    char card[13], loc[24], mer[24];
    card_to_hex(g_my_card, card);
    geo_to_str(&g_cfg.loc, loc, sizeof(loc));
    geo_to_str(merkez_loc(), mer, sizeof(mer));
    int duty10 = (int)(mesh_duty_percent() * 10.0f);
    phone_send(ph, "INFO %s %s %s %s %s %s %d %d %d.%d", card, g_cfg.name, role_name(g_cfg.role),
               emergency_is_acil() ? "ACIL" : "NORMAL", loc, mer, phone_count(),
               emergency_record_count(), duty10 / 10, duty10 % 10);
}

static void cmd_hello(phone_t *ph, char *args)
{
    char *s_person = next_tok(&args), *s_name = next_tok(&args);
    char *s_prev = next_tok(&args), *s_prev_loc = next_tok(&args);
    uint32_t person;
    if (!parse_person(s_person, &person) || !s_name) {
        phone_send(ph, "ERR HELLO <KISI_8HEX> <ad> [<ONCEKI_KART|-> [<ONCEKI_KONUM|->]]");
        return;
    }
    // bir kişi = bir telefon: aynı kişi başka bağlantıdaysa eskisini kapat
    for (int i = 0; i < MAX_PHONES; i++) {
        phone_t *o = &s_phones[i];
        if (o != ph && o->used && o->hello && o->person == person) {
            ESP_LOGI(TAG, "Ayni kisi yeniden baglandi, eski baglanti kapatiliyor");
            ble_gap_terminate(o->conn, BLE_ERR_REM_USER_CONN_TERM);
            o->hello = false;
        }
    }
    ph->person = person;
    snprintf(ph->name, sizeof(ph->name), "%s", s_name);
    utf8_trim(ph->name, NAME_MAX);
    sanitize_name(ph->name);
    ph->hello = true;

    uint8_t prev[CARD_ID_LEN] = {0};
    geo_t prev_loc = {0, 0};
    bool has_prev = s_prev && strcmp(s_prev, "-") != 0 && hex_to_bytes(s_prev, prev, CARD_ID_LEN);
    if (has_prev && s_prev_loc) parse_geo(s_prev_loc, &prev_loc);

    char card[13], loc[24], who[9];
    card_to_hex(g_my_card, card);
    geo_to_str(&g_cfg.loc, loc, sizeof(loc));
    person_to_hex(person, who);
    phone_send(ph, "ID %s %s %s %s %s", card, loc, who, role_name(g_cfg.role),
               emergency_is_acil() ? "ACIL" : "NORMAL");
    display_event("Merhaba %s", ph->name);

    chat_on_hello(ph, has_prev ? prev : NULL, &prev_loc);
    emergency_on_hello(ph);
}

static void cmd_send(phone_t *ph, char *args)
{
    if (!ph->hello) { phone_send(ph, "ERR once HELLO"); return; }
    char *s_to = next_tok(&args), *s_card = next_tok(&args), *s_loc = next_tok(&args), *s_hazir = next_tok(&args);
    uint32_t to;
    uint8_t card[CARD_ID_LEN] = {0};
    geo_t loc;
    if (!parse_person(s_to, &to) || !s_card || !s_loc || !s_hazir) {
        phone_send(ph, "ERR SEND <KISI> <IPUCU_KART> <IPUCU_KONUM> <HAZIR_KOD> [metin]");
        return;
    }
    if (strcmp(s_card, "-") != 0 && !hex_to_bytes(s_card, card, CARD_ID_LEN)) {
        phone_send(ph, "ERR ipucu karti 12 hex hane");
        return;
    }
    if (!parse_geo(s_loc, &loc)) { phone_send(ph, "ERR konum bicimi: 39.74713,39.49048"); return; }
    long hazir = strtol(s_hazir, NULL, 10);
    if (hazir < 0 || hazir > 255) { phone_send(ph, "ERR hazir kod 0-255"); return; }
    while (*args == ' ') args++;
    char text[CHAT_TEXT_MAX + 1];
    snprintf(text, sizeof(text), "%s", args);
    utf8_trim(text, CHAT_TEXT_MAX);
    sanitize_text(text);
    if (text[0] == '\0' && hazir == 0) { phone_send(ph, "ERR bos mesaj"); return; }
    chat_send_from_phone(ph, to, card, &loc, (uint8_t)hazir, text);
}

static void cmd_kur(phone_t *ph, char *args)
{
    if (!ph->admin) { phone_send(ph, "ERR yetkili girisi gerekli (YETKILI <PIN>)"); return; }
    char *what = next_tok(&args), *v1 = next_tok(&args), *v2 = next_tok(&args);
    if (!what || !v1) { phone_send(ph, "ERR KUR <ROL|AD|KONUM|MERKEZ|PIN|WIFI|SUNUCU|DEMO> <deger>"); return; }

    if (strcmp(what, "ROL") == 0) {
        int r = role_from_name(v1);
        if (r < 0) { phone_send(ph, "ERR rol: BINA KURTARICI TOPLANMA MERKEZ"); return; }
        g_cfg.role = (uint8_t)r;
    } else if (strcmp(what, "AD") == 0) {
        snprintf(g_cfg.name, sizeof(g_cfg.name), "%s", v1);
        sanitize_name(g_cfg.name);
    } else if (strcmp(what, "KONUM") == 0) {
        geo_t g;
        if (!parse_geo(v1, &g) || !geo_valid(&g)) { phone_send(ph, "ERR konum: 39.74713,39.49048"); return; }
        g_cfg.loc = g;
    } else if (strcmp(what, "MERKEZ") == 0) {
        geo_t g;
        if (!parse_geo(v1, &g)) { phone_send(ph, "ERR konum: 39.74713,39.49048 veya -"); return; }
        g_cfg.merkez = g;
    } else if (strcmp(what, "PIN") == 0) {
        if (strlen(v1) < 4 || strlen(v1) >= sizeof(g_cfg.pin)) { phone_send(ph, "ERR PIN 4-12 karakter"); return; }
        snprintf(g_cfg.pin, sizeof(g_cfg.pin), "%s", v1);
    } else if (strcmp(what, "WIFI") == 0) {
        if (strcmp(v1, "-") == 0) {
            g_cfg.wifi_ssid[0] = '\0';
        } else {
            snprintf(g_cfg.wifi_ssid, sizeof(g_cfg.wifi_ssid), "%s", v1);
            snprintf(g_cfg.wifi_pass, sizeof(g_cfg.wifi_pass), "%s", v2 ? v2 : "");
        }
    } else if (strcmp(what, "SUNUCU") == 0) {
        if (strcmp(v1, "-") == 0) g_cfg.server[0] = '\0';
        else snprintf(g_cfg.server, sizeof(g_cfg.server), "%s", v1);
    } else if (strcmp(what, "DEMO") == 0) {
        if (strcmp(v1, "-") == 0) memset(g_cfg.ignore_card, 0, CARD_ID_LEN);
        else if (!hex_to_bytes(v1, g_cfg.ignore_card, CARD_ID_LEN)) { phone_send(ph, "ERR kart 12 hex hane"); return; }
    } else {
        phone_send(ph, "ERR bilinmeyen ayar");
        return;
    }
    settings_save();
    phone_adv_refresh();
    gateway_init();                      // MERKEZ + Wi-Fi yeni verildiyse başlasın
    phone_send(ph, "OK KUR %s", what);
    send_info(ph);
}

static void handle_line(phone_t *ph, char *line)
{
    // satır sonundaki '\r' ve boşlukları at
    int n = (int)strlen(line);
    while (n > 0 && (line[n - 1] == '\r' || line[n - 1] == ' ')) line[--n] = '\0';
    if (n == 0) return;
    ESP_LOGI(TAG, "<[%d] %s", ph->conn, line);

    char *args = line;
    char *cmd = next_tok(&args);
    if (!cmd) return;

    if (strcmp(cmd, "HELLO") == 0) {
        cmd_hello(ph, args);
    } else if (strcmp(cmd, "SEND") == 0) {
        cmd_send(ph, args);
    } else if (strcmp(cmd, "BILGI") == 0) {
        send_info(ph);
    } else if (strcmp(cmd, "YETKILI") == 0) {
        char *pin = next_tok(&args);
        uint32_t now = now_s();
        if (now < s_pin_lock_until_s) {
            phone_send(ph, "ERR cok fazla yanlis deneme, %" PRIu32 " sn bekle", s_pin_lock_until_s - now);
        } else if (pin && strcmp(pin, g_cfg.pin) == 0) {
            s_pin_fails = 0;
            ph->admin = true;
            phone_send(ph, "OK YETKILI");
        } else if (++s_pin_fails >= PIN_MAX_FAILS) {
            s_pin_fails = 0;
            s_pin_lock_until_s = now + PIN_LOCK_S;
            ESP_LOGW(TAG, "Art arda %d yanlis PIN: %d sn kilit", PIN_MAX_FAILS, PIN_LOCK_S);
            display_event("PIN kilidi %d dk", PIN_LOCK_S / 60);
            phone_send(ph, "ERR PIN yanlis, kart %d sn kilitlendi", PIN_LOCK_S);
            ble_gap_terminate(ph->conn, BLE_ERR_REM_USER_CONN_TERM);
        } else {
            phone_send(ph, "ERR PIN yanlis (%d deneme kaldi)", PIN_MAX_FAILS - s_pin_fails);
        }
    } else if (strcmp(cmd, "KURTARICI") == 0) {
        ph->rescuer = true;
        phone_send(ph, "OK KURTARICI");
    } else if (strcmp(cmd, "KUR") == 0) {
        cmd_kur(ph, args);
    } else if (!emergency_cmd(ph, cmd, args)) {
        phone_send(ph, "ERR bilinmeyen komut: %s", cmd);
    }
}

// Gelen baytları satırlara böl. Satır '\n' ile biter; '\n' yazmayan uygulamalar (LightBlue,
// nRF Connect) için veri LINE_IDLE_MS boyunca durursa da satır biter (bkz. phone_poll).
static void on_data(phone_t *ph, const char *data, int len)
{
    ph->last_rx_ms = now_ms();
    for (int i = 0; i < len; i++) {
        char c = data[i];
        if (c == '\n') {
            ph->line[ph->line_len] = '\0';
            ph->line_len = 0;
            handle_line(ph, ph->line);
            if (!ph->used) return;                     // komut bağlantıyı kapatmış olabilir
        } else if (ph->line_len < LINE_MAX - 1) {
            ph->line[ph->line_len++] = c;
        } else {
            ph->line_len = 0;
            phone_send(ph, "ERR satir cok uzun");
        }
    }
}

void phone_poll(void)
{
    ble_event_t ev;
    while (xQueueReceive(s_queue, &ev, 0) == pdTRUE) {
        switch (ev.kind) {
        case EV_CONNECT: {
            phone_t *ph = NULL;
            for (int i = 0; i < MAX_PHONES; i++) {
                if (!s_phones[i].used) { ph = &s_phones[i]; break; }
            }
            if (!ph) {
                ble_gap_terminate(ev.conn, BLE_ERR_CONN_LIMIT);
                break;
            }
            memset(ph, 0, sizeof(*ph));
            ph->used = true;
            ph->conn = ev.conn;
            ESP_LOGI(TAG, "Telefon baglandi (%d/%d)", phone_count(), MAX_PHONES);
            break;
        }
        case EV_DISCONNECT: {
            phone_t *ph = phone_by_conn(ev.conn);
            if (ph) {
                ESP_LOGI(TAG, "Telefon ayrildi (%s)", ph->hello ? ph->name : "isimsiz");
                memset(ph, 0, sizeof(*ph));
            }
            break;
        }
        case EV_SUBSCRIBE: {
            phone_t *ph = phone_by_conn(ev.conn);
            if (ph) {
                ph->notify = ev.notify;
                if (ph->notify) send_info(ph);         // hoş geldin: kart bilgisi
            }
            break;
        }
        case EV_DATA: {
            phone_t *ph = phone_by_conn(ev.conn);
            if (ph) on_data(ph, ev.data, ev.len);
            break;
        }
        case EV_BEACON:
            emergency_on_beacon(ev.person, ev.rssi, ev.status, ev.battery, ev.flags);
            break;
        default:
            break;
        }
    }

    // Satır sonu gelmeden veri durduysa satırı yine de çalıştır
    int64_t now = now_ms();
    for (int i = 0; i < MAX_PHONES; i++) {
        phone_t *ph = &s_phones[i];
        if (ph->used && ph->line_len > 0 && now - ph->last_rx_ms >= LINE_IDLE_MS) {
            ph->line[ph->line_len] = '\0';
            ph->line_len = 0;
            handle_line(ph, ph->line);
        }
    }
}
