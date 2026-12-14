/* emergency.c — acil durum mantığı
 *
 *  KİŞİ KAYITLARI
 *    Her kart, duyduğu kişilerin son durumunu tutar (kişi → durum, sürüm, SOS bilgisi).
 *    Birleştirme kuralı: SÜRÜMÜ BÜYÜK OLAN KAZANIR. Eşitse "çözülmeye daha yakın" durum
 *    kazanır (GÜVENDE > EKİP YOLDA > ...). Böylece kartlar mesajları hangi sırayla duyarsa
 *    duysun aynı sonuca varır, kayıtlar karışmaz.
 *
 *  KORUMALI KUYRUK
 *    Bellek dolarsa en eski kayıt silinir, AMA şu sırayla: önce en eski GÜVENDE kayıtları,
 *    sonra BİLİNMİYOR / CEVAPSIZ. YARDIM, OLASI MAHSUR, EKİP YOLDA, İZLENİYOR asla silinmez.
 *
 *  KİM NEYİ DEĞİŞTİREBİLİR (her kart kendisi doğrular)
 *    GÜVENDE   : kişinin kendisi (kapatma sırrı ile) / yetkili / toplanma alanı kartı (imzalı)
 *    EKİP YOLDA: herkes (herkes kurtarıcı olabilir)
 *
 *  MOD
 *    NORMAL → ACİL: yönetici komutu (imzalı) / ilk SOS / BOOT butonu / ACİL bayraklı paket.
 *    ACİL → NORMAL: sadece imzalı yönetici komutu. Girmek kolay, çıkmak zor.
 *
 *  YOKLAMA
 *    ACİL modda kart yayınında "mod=ACİL" der. Telefon bunu görünce bağlanmadan kısa bir
 *    "buradayım" yayını yapar. Kart bunları "yakında görülenler" tablosuna yazar (ağa
 *    YAYMAZ; kurtarıcı yanına gelince sorar). Telefon kendini OLASI_MAHSUR ilan ederse
 *    kart onun adına otomatik SOS oluşturur. Toplanma kartı duyduğu kişiyi GÜVENDE yapar.
 */
#include "app.h"
#include <stdlib.h>
#include "nvs.h"

static const char *TAG = "acil";

static record_t s_recs[MAX_RECORDS];
static uint32_t s_rec_order;
static bool     s_dirty;
static uint32_t s_last_save_s;

typedef struct {
    bool     used;
    uint32_t person;
    int32_t  rssi_sum;
    uint16_t rssi_n;
    int8_t   rssi_max;
    uint32_t first_s, last_s, count;
    uint8_t  status, battery, flags;
    bool     safe_sent;           // toplanma kartı bu kişi için GÜVENDE yolladı
    bool     auto_sent;           // bu kişi için otomatik SOS oluşturuldu
} presence_t;

static presence_t s_pres[PRESENCE_SIZE];

typedef struct {
    uint32_t person;
    uint8_t  tokens;
    uint32_t last_s;
} token_t;

static token_t s_tok[TOKEN_TABLE_SIZE];

static uint32_t s_ignore_acil_until_s;
static uint32_t s_last_rescuer_beacon_s;

static const uint8_t ZERO_CARD[CARD_ID_LEN] = {0};

// ===================================================================== yardımcılar

static bool status_active(uint8_t st)
{
    return st == ST_YARDIM || st == ST_OLASI_MAHSUR || st == ST_EKIP_YOLDA || st == ST_IZLENIYOR;
}

// Kurtarıcı listesindeki grup: 0 tehlikede, 1 bilinmiyor, 2 güvende
static int status_group(uint8_t st)
{
    if (status_active(st)) return 0;
    if (st == ST_GUVENDE) return 2;
    return 1;
}

// Aynı sürümde çakışırsa hangisi kazanır
static int status_rank(uint8_t st)
{
    static const int8_t RANK[ST_COUNT] = { 0, 1, 3, 4, 5, 6, 2 };
    return st < ST_COUNT ? RANK[st] : -1;
}

static bool is_newer(uint8_t version, uint8_t status, const record_t *r)
{
    return version > r->version || (version == r->version && status_rank(status) > status_rank(r->status));
}

bool emergency_is_acil(void) { return g_cfg.mode == MODE_ACIL; }

int emergency_record_count(void)
{
    int n = 0;
    for (int i = 0; i < MAX_RECORDS; i++) n += s_recs[i].used;
    return n;
}

int emergency_active_count(void)
{
    int n = 0;
    for (int i = 0; i < MAX_RECORDS; i++) n += s_recs[i].used && status_active(s_recs[i].status);
    return n;
}

int emergency_presence_count(void)
{
    int n = 0;
    for (int i = 0; i < PRESENCE_SIZE; i++) n += s_pres[i].used;
    return n;
}

// ===================================================================== kayıt tablosu

static record_t *record_find(uint32_t person)
{
    if (person == 0) return NULL;
    for (int i = 0; i < MAX_RECORDS; i++) {
        if (s_recs[i].used && s_recs[i].person == person) return &s_recs[i];
    }
    return NULL;
}

static record_t *record_find_tc(uint32_t tc)
{
    if (tc == TC_NONE) return NULL;
    record_t *best = NULL;
    for (int i = 0; i < MAX_RECORDS; i++) {
        if (s_recs[i].used && s_recs[i].tc == tc && (!best || s_recs[i].updated_s > best->updated_s)) {
            best = &s_recs[i];
        }
    }
    return best;
}

// Yeni kayıt yeri. Doluysa korumalı kuyruk kuralıyla en eski uygun kaydı siler.
static record_t *record_alloc(void)
{
    for (int i = 0; i < MAX_RECORDS; i++) {
        if (!s_recs[i].used) return &s_recs[i];
    }
    for (int pass = 0; pass < 2; pass++) {
        record_t *victim = NULL;
        for (int i = 0; i < MAX_RECORDS; i++) {
            record_t *r = &s_recs[i];
            bool candidate = pass == 0 ? (r->status == ST_GUVENDE)
                                       : (r->status == ST_BILINMIYOR || r->status == ST_CEVAPSIZ);
            if (candidate && (!victim || r->order < victim->order)) victim = r;
        }
        if (victim) {
            char who[9];
            person_to_hex(victim->person, who);
            ESP_LOGW(TAG, "Kayit bellegi dolu: %s (%s) silindi", who, status_name(victim->status));
            return victim;
        }
    }
    ESP_LOGE(TAG, "Kayit bellegi tamamen aktif kayitlarla dolu!");
    return NULL;
}

static record_t *record_new(uint32_t person)
{
    record_t *r = record_alloc();
    if (!r) return NULL;
    memset(r, 0, sizeof(*r));
    r->used = true;
    r->person = person;
    r->tc = TC_NONE;
    r->floor = -128;
    r->order = ++s_rec_order;
    return r;
}

// SOS / KAYIT gövdesini kayda işle. Değiştiyse kaydı döndürür.
static record_t *apply_rec_body(uint32_t person, const uint8_t *body, int len, uint8_t hops, bool otomatik)
{
    if (len < (int)sizeof(rec_body_t)) return NULL;
    const rec_body_t *b = (const rec_body_t *)body;
    int name_len = b->name_len;
    int text_len = len - (int)sizeof(rec_body_t) - name_len;
    if (name_len > NAME_MAX || text_len < 0) return NULL;
    if (text_len > SOS_TEXT_MAX) text_len = SOS_TEXT_MAX;
    if (b->status >= ST_COUNT) return NULL;

    uint32_t tc = tc_get(b->tc);
    record_t *r = person ? record_find(person) : record_find_tc(tc);
    if (r) {
        if (!is_newer(b->version, b->status, r)) return NULL;
    } else {
        r = record_new(person);
        if (!r) return NULL;
    }
    r->status = b->status;
    r->version = b->version;
    if (b->status == ST_GUVENDE && b->version > r->safe_version) r->safe_version = b->version;
    r->by_role = BY_KISI;
    r->tc = tc;
    memcpy(r->close_hash, b->close_hash, 4);
    card_cpy(r->origin_card, b->origin_card);
    r->origin_loc = b->origin_loc;
    r->gps = b->gps;
    r->gps_acc = b->gps_acc;
    r->needs = b->needs;
    r->people = b->people;
    r->floor = b->floor;
    r->phone_time = b->phone_time;
    memcpy(r->name, body + sizeof(rec_body_t), name_len);
    r->name[name_len] = '\0';
    memcpy(r->text, body + sizeof(rec_body_t) + name_len, text_len);
    r->text[text_len] = '\0';
    sanitize_name(r->name);
    sanitize_text(r->text);
    r->has_sos = true;
    r->otomatik = otomatik;
    r->merkez_acked = false;
    r->hops = hops;
    r->updated_s = now_s();
    r->last_sync_s = 0;
    s_dirty = true;
    return r;
}

static int record_to_body(const record_t *r, uint8_t *out)
{
    rec_body_t *b = (rec_body_t *)out;
    memset(b, 0, sizeof(*b));
    b->status = r->status;
    b->version = r->version;
    tc_put(b->tc, r->tc);
    memcpy(b->close_hash, r->close_hash, 4);
    card_cpy(b->origin_card, r->origin_card);
    b->origin_loc = r->origin_loc;
    b->gps = r->gps;
    b->gps_acc = r->gps_acc;
    b->needs = r->needs;
    b->people = r->people;
    b->floor = r->floor;
    b->phone_time = r->phone_time;
    size_t nl = strlen(r->name), tl = strlen(r->text);
    b->name_len = (uint8_t)nl;
    memcpy(out + sizeof(rec_body_t), r->name, nl);
    memcpy(out + sizeof(rec_body_t) + nl, r->text, tl);
    return (int)(sizeof(rec_body_t) + nl + tl);
}

// Yetkili / toplanma imzası: kişi + durum + sürüm + tc + kim
static void durum_mac(uint32_t person, const durum_body_t *d, uint8_t out[8])
{
    uint8_t msg[14];
    memcpy(msg, &person, 4);
    msg[4] = d->status;
    msg[5] = d->version;
    memcpy(&msg[6], d->tc, 3);
    msg[9] = d->by_role;
    memcpy(&msg[10], &d->by_person, 4);
    admin_mac(msg, sizeof(msg), out);
}

static bool durum_verify(const record_t *r, uint32_t person, const durum_body_t *d)
{
    switch (d->by_role) {
    case BY_KISI: {
        static const uint8_t zero[4] = {0};
        if (d->status == ST_GUVENDE && r && memcmp(r->close_hash, zero, 4) != 0) {
            uint8_t h[32];
            mesh_sha256(d->proof, 8, h);
            return memcmp(h, r->close_hash, 4) == 0;   // kapatma sırrı doğru mu
        }
        return d->status == ST_GUVENDE || d->status == ST_CEVAPSIZ;
    }
    case BY_KURTARICI:
        return d->status == ST_EKIP_YOLDA;             // herkes "Aldım" diyebilir, başka bir şey değil
    case BY_YETKILI:
    case BY_TOPLANMA:
    case BY_KART: {
        uint8_t mac[8];
        durum_mac(person, d, mac);
        return memcmp(mac, d->proof, 8) == 0;
    }
    default:
        return false;
    }
}

// DURUM gövdesini kayda işle. Değiştiyse kaydı döndürür.
// src_card: paketi çıkaran kart (yerel değişiklikte NULL).
// *upgraded: eski sürümlü imzalı GÜVENDE kabul edildi; bu kart onu güncel sürümle yeniden yaymalı.
static record_t *apply_durum(uint32_t person, const durum_body_t *d, uint8_t hops,
                             const uint8_t *src_card, bool *upgraded)
{
    if (upgraded) *upgraded = false;
    if (d->status >= ST_COUNT) return NULL;
    uint32_t tc = tc_get(d->tc);
    record_t *r = person ? record_find(person) : record_find_tc(tc);
    if (!durum_verify(r, person, d)) {
        char who[9];
        person_to_hex(person, who);
        ESP_LOGW(TAG, "DURUM %s -> %s reddedildi (yetki/kanit yok)", who, status_name(d->status));
        return NULL;
    }
    uint8_t version = d->version;
    if (r) {
        if (!is_newer(d->version, d->status, r)) {
            // Toplanma alanı / yetkili kişiyi gözüyle gördü ama kaydın son sürümünü bilmiyor olabilir
            // (ör. SOS'u hiç duymamış uzak bir toplanma kartı sürüm 1 yollar, ağda sürüm 3 vardır).
            // İmzalı GÜVENDE yine de kazanır. Tek istisna: SOS'u bu paketi çıkaran kartın kendisinde
            // verilmişse o kart son sürümü biliyordu, yani SOS GÜVENDE'den SONRA verildi: ezilmez.
            // İkinci istisna: bu kart bu sürümde (ya da daha yenisinde) bir GÜVENDE'yi zaten işlemişse
            // gelen paket onun gecikmiş kopyası / tekrarıdır; kişi sonradan yeniden SOS vermiştir: ezilmez.
            bool signed_safe = d->status == ST_GUVENDE && (d->by_role == BY_TOPLANMA || d->by_role == BY_YETKILI);
            bool sos_from_signer = src_card && card_eq(r->origin_card, src_card);
            bool stale_safe = r->safe_version != 0 && d->version <= r->safe_version;
            if (!(signed_safe && status_active(r->status) && !sos_from_signer && !stale_safe)) return NULL;
            version = r->version;                // sürümü koru: eski SOS tekrarları geri çeviremesin
            if (upgraded) *upgraded = true;
        }
        if (r->person == 0 && person) r->person = person;
    } else {
        r = record_new(person);
        if (!r) return NULL;
    }
    r->status = d->status;
    r->version = version;
    if (d->status == ST_GUVENDE && version > r->safe_version) r->safe_version = version;
    r->by_role = d->by_role;
    if (r->tc == TC_NONE) r->tc = tc;
    r->hops = hops;
    r->updated_s = now_s();
    r->last_sync_s = 0;
    s_dirty = true;
    return r;
}

// ===================================================================== kalıcı bellek

static void records_save(void)
{
    int n = emergency_record_count();
    record_t *buf = n ? malloc((size_t)n * sizeof(record_t)) : NULL;
    if (n && !buf) return;
    int k = 0;
    for (int i = 0; i < MAX_RECORDS; i++) {
        if (s_recs[i].used) buf[k++] = s_recs[i];
    }
    nvs_handle_t h;
    if (nvs_open("acil", NVS_READWRITE, &h) == ESP_OK) {
        if (n) nvs_set_blob(h, "recs", buf, (size_t)n * sizeof(record_t));
        else nvs_erase_key(h, "recs");
        nvs_commit(h);
        nvs_close(h);
    }
    free(buf);
    s_dirty = false;
    s_last_save_s = now_s();
}

static void records_load(void)
{
    nvs_handle_t h;
    if (nvs_open("acil", NVS_READONLY, &h) != ESP_OK) return;
    size_t len = 0;
    if (nvs_get_blob(h, "recs", NULL, &len) == ESP_OK && len % sizeof(record_t) == 0 &&
        len <= sizeof(s_recs)) {
        nvs_get_blob(h, "recs", s_recs, &len);
        int n = (int)(len / sizeof(record_t));
        for (int i = 0; i < n; i++) {
            s_recs[i].safe_version = 0;      // eski sürümün kaydında bu bayt dolguydu: güvenli varsayılan
            s_recs[i].updated_s = 0;         // kartın saati yeniden başladı
            s_recs[i].last_sync_s = 0;
            s_recs[i].order = ++s_rec_order;
        }
        ESP_LOGI(TAG, "%d kayit kalici bellekten yuklendi", n);
    }
    nvs_close(h);
}

// ===================================================================== telefona / merkeze bildirme

static void rec_line(const record_t *r, char *out, int n)
{
    char who[9], tc[8], card[13], cloc[24], gps[24], fl[6];
    person_to_hex(r->person, who);
    tc_to_str(r->tc, tc);
    card_to_hex(r->origin_card, card);
    geo_to_str(&r->origin_loc, cloc, sizeof(cloc));
    geo_to_str(&r->gps, gps, sizeof(gps));
    if (r->floor == -128) snprintf(fl, sizeof(fl), "-");
    else snprintf(fl, sizeof(fl), "%d", r->floor);
    snprintf(out, n, "REC %s %s %u %s %s %s %s %u %04X %u %s %" PRIu32 " %u %u %s|%s",
             who, status_name(r->status), r->version, tc, card, cloc, gps, r->gps_acc * 10u,
             r->needs, r->people, fl, (now_s() - r->updated_s) / 60, r->hops, r->otomatik ? 1 : 0,
             r->name[0] ? r->name : "-", r->text);
}

static void on_record_changed(const record_t *r, const char *event)
{
    char who[9];
    person_to_hex(r->person, who);
    ESP_LOGI(TAG, "%s: %s -> %s (surum %u)", event, who, status_name(r->status), r->version);
    display_event("%.4s %.8s %.7s", event, who, status_name(r->status));

    phone_t *ph = phone_by_person(r->person);
    if (ph) phone_send(ph, "DURUM_DEGISTI %s %s %u", who, status_name(r->status), r->by_role);

    char line[240];
    rec_line(r, line, sizeof(line));
    phone_send_all(true, "%s", line);              // KURTARICI modundaki telefonlar

    if (g_cfg.role == ROLE_MERKEZ) gateway_report(r, event);
}

// ===================================================================== mod

void emergency_set_mode(uint8_t mode, const char *why)
{
    if (g_cfg.mode == mode) return;
    g_cfg.mode = mode;
    settings_save();
    if (mode == MODE_ACIL) memset(s_tok, 0, sizeof(s_tok));
    ESP_LOGW(TAG, "MOD -> %s (%s)", mode == MODE_ACIL ? "ACIL" : "NORMAL", why);
    display_event("MOD %s: %.10s", mode == MODE_ACIL ? "ACIL" : "NORMAL", why);
    phone_send_all(false, "MOD %s", mode == MODE_ACIL ? "ACIL" : "NORMAL");
    phone_adv_refresh();                           // yayındaki mod baytı değişti
}

void emergency_note_acil_flag(void)
{
    if (!emergency_is_acil() && now_s() >= s_ignore_acil_until_s) {
        emergency_set_mode(MODE_ACIL, "ag bayragi");
    }
}

// İmzalı MOD komutu: tüm ağa bir kez yayılır
static void send_mod(uint8_t mode, const char *why)
{
    packet_t p;
    mesh_header_init(&p.h, PKT_MOD, 0, 0, NULL, NULL, MAX_HOPS_DEFAULT);
    mod_body_t *m = (mod_body_t *)p.body;
    m->mode = mode;
    m->merkez = *merkez_loc();
    m->seq = g_cfg.mode_seq + 1;
    admin_mac(m, offsetof(mod_body_t, mac), m->mac);
    p.h.body_len = sizeof(mod_body_t);
    if (mode == MODE_NORMAL) p.h.flags &= (uint8_t)~FLAG_ACIL;
    g_cfg.mode_seq = m->seq;
    if (mode == MODE_NORMAL) s_ignore_acil_until_s = now_s() + ACIL_FLAG_IGNORE_S;
    emergency_set_mode(mode, why);
    settings_save();
    mesh_send(&p, 0);
}

static bool on_mod(const packet_t *p)
{
    if (p->h.body_len < sizeof(mod_body_t)) return true;
    const mod_body_t *m = (const mod_body_t *)p->body;
    if (m->seq <= g_cfg.mode_seq) return true;               // eski komut
    uint8_t mac[8];
    admin_mac(m, offsetof(mod_body_t, mac), mac);
    if (memcmp(mac, m->mac, 8) != 0) {
        ESP_LOGW(TAG, "MOD komutu imzasi gecersiz (PIN farkli mi?)");
        return true;                                         // sahte komutu yayma
    }
    g_cfg.mode_seq = m->seq;
    if (geo_valid(&m->merkez) && g_cfg.role != ROLE_MERKEZ) g_cfg.merkez = m->merkez;
    if (m->mode == MODE_NORMAL) s_ignore_acil_until_s = now_s() + ACIL_FLAG_IGNORE_S;
    settings_save();
    emergency_set_mode(m->mode, "yonetici");
    return false;                                            // aktar (tüm ağa)
}

void emergency_boot_button(void)
{
    if (!emergency_is_acil()) send_mod(MODE_ACIL, "BOOT butonu");
}

// ===================================================================== SOS / DURUM gönderme

static void send_record(record_t *r, uint8_t type, uint8_t extra_flags, bool tracked, int delay_ms)
{
    packet_t p;
    mesh_header_init(&p.h, type, r->person, 0, ZERO_CARD, merkez_loc(), MAX_HOPS_DEFAULT);
    p.h.flags |= extra_flags;
    p.h.body_len = (uint8_t)record_to_body(r, p.body);
    if (tracked) mesh_send_tracked(&p, PEND_SOS, r->person);
    else mesh_send(&p, delay_ms);
}

// Bu kartın kendisi merkezse SOS'u hemen "merkeze ulaştı" say
static void merkez_self_ack(record_t *r)
{
    if (g_cfg.role != ROLE_MERKEZ) return;
    r->merkez_acked = true;
    mesh_pending_done(PEND_SOS, 0, r->person);
    char who[9];
    person_to_hex(r->person, who);
    phone_t *ph = phone_by_person(r->person);
    if (ph) phone_send(ph, "MERKEZ_ALDI %s", who);
}

// Bu karttan yeni bir SOS (veya SOS güncellemesi) çıkar
static record_t *local_sos(const record_t *tmpl, bool otomatik)
{
    record_t *r = tmpl->person ? record_find(tmpl->person) : NULL;
    uint8_t version = r ? (uint8_t)(r->version + 1) : 1;
    if (!r) {
        r = record_new(tmpl->person);
        if (!r) return NULL;
    }
    uint32_t order = r->order;
    *r = *tmpl;
    r->used = true;
    r->order = order;
    r->version = version;
    r->by_role = BY_KISI;
    card_cpy(r->origin_card, g_my_card);
    r->origin_loc = g_cfg.loc;
    r->has_sos = true;
    r->otomatik = otomatik;
    r->merkez_acked = false;
    r->hops = 0;
    r->updated_s = now_s();
    r->last_sync_s = 0;
    s_dirty = true;

    send_record(r, PKT_SOS, otomatik ? FLAG_OTOMATIK : 0, true, 0);
    if (!emergency_is_acil()) emergency_set_mode(MODE_ACIL, "ilk SOS");
    on_record_changed(r, "SOS");
    merkez_self_ack(r);
    return r;
}

// DURUM paketini yay. İki yöne gider:
//  1) merkeze doğru (takipli: onay gelmezse bir kez tekrar),
//  2) SOS'un çıktığı bina kartına doğru: kişi orada bekliyor olabilir ("Ekip yolda" görsün),
//     o kart da SOS'u tekrar etmeyi bıraksın.
static void durum_broadcast(uint32_t person, const durum_body_t *d, const record_t *r, bool tracked, int delay_ms)
{
    packet_t p;
    mesh_header_init(&p.h, PKT_DURUM, person, 0, ZERO_CARD, merkez_loc(), MAX_HOPS_DEFAULT);
    memcpy(p.body, d, sizeof(*d));
    p.h.body_len = sizeof(durum_body_t);
    if (tracked) mesh_send_tracked(&p, PEND_DURUM, person);
    else mesh_send(&p, delay_ms);

    if (r && r->has_sos && geo_valid(&r->origin_loc) && !card_zero(r->origin_card) &&
        !card_eq(r->origin_card, g_my_card)) {
        packet_t q;
        mesh_header_init(&q.h, PKT_DURUM, person, 0, r->origin_card, &r->origin_loc, MAX_HOPS_DEFAULT);
        memcpy(q.body, d, sizeof(*d));
        q.h.body_len = sizeof(durum_body_t);
        mesh_send(&q, delay_ms + 150 + (int)(rand32() % 300));
    }
}

// Eski sürümlü imzalı GÜVENDE'yi bu kartın bildiği sürümle yeniden imzalayıp yay
static void durum_reemit(const record_t *r, const durum_body_t *in)
{
    durum_body_t d = *in;
    d.version = r->version;
    durum_mac(r->person, &d, d.proof);
    char who[9];
    person_to_hex(r->person, who);
    ESP_LOGI(TAG, "GUVENDE %s surum %u ile yeniden yayildi", who, r->version);
    durum_broadcast(r->person, &d, r, false, 200 + (int)(rand32() % 400));
}

// DURUM oluştur, kendi kaydına işle ve yay. secret: BY_KISI için kapatma sırrı (yoksa NULL).
// tracked=false: tek gönderim (kalabalıkta toplanma alanı yükünü azaltmak için).
static record_t *send_durum(uint32_t person, uint32_t tc, uint8_t status, uint8_t by_role,
                            uint32_t by_person, const uint8_t *secret, bool tracked)
{
    record_t *r = person ? record_find(person) : record_find_tc(tc);
    if (r && r->person) person = r->person;
    if (r && tc == TC_NONE) tc = r->tc;

    durum_body_t body;
    durum_body_t *d = &body;
    memset(d, 0, sizeof(*d));
    d->status = status;
    d->version = r ? (uint8_t)(r->version + 1) : 1;
    tc_put(d->tc, tc);
    d->by_role = by_role;
    d->by_person = by_person;
    if (by_role == BY_KISI) {
        if (secret) memcpy(d->proof, secret, 8);
    } else if (by_role != BY_KURTARICI) {
        durum_mac(person, d, d->proof);
    }

    record_t *changed = apply_durum(person, d, 0, NULL, NULL);
    if (!changed) return NULL;                       // doğrulanamadı
    durum_broadcast(person, d, changed, tracked, tracked ? 0 : (int)(rand32() % 20000));
    if (status == ST_GUVENDE) mesh_pending_done(PEND_SOS, 0, person);   // artık tekrar etme
    on_record_changed(changed, "DURUM");
    return changed;
}

// ===================================================================== radyodan gelenler

static void on_rescuer_beacon(const packet_t *p, int rssi)
{
    if (g_cfg.role == ROLE_KURTARICI) return;
    uint32_t now = now_s();
    int sent = 0;
    for (int i = 0; i < MAX_RECORDS && sent < SYNC_MAX_PER_BEACON; i++) {
        record_t *r = &s_recs[i];
        if (!r->used || !status_active(r->status)) continue;
        if (r->last_sync_s && now - r->last_sync_s < SYNC_COOLDOWN_S) continue;
        r->last_sync_s = now;
        if (r->has_sos) {
            send_record(r, PKT_KAYIT, FLAG_TEK_ATLAMA, false, 300 + sent * 400 + (int)(rand32() % 200));
            sent++;
        }
    }
    char card[13];
    card_to_hex(p->h.src_card, card);
    ESP_LOGI(TAG, "Kurtarici %s yakinda (rssi %d): %d kayit verildi", card, rssi, sent);
    if (sent) display_event("Kurtariciya %d kayit", sent);
}

bool emergency_on_packet(const packet_t *p, int rssi)
{
    switch (p->h.type) {
    case PKT_SOS:
    case PKT_KAYIT: {
        bool oto = (p->h.flags & FLAG_OTOMATIK) != 0;
        record_t *r = apply_rec_body(p->h.src_person, p->body, p->h.body_len, p->h.hops, oto);
        if (r) on_record_changed(r, p->h.type == PKT_SOS ? "SOS" : "KAYIT");
        if (p->h.type == PKT_SOS) {
            if (!emergency_is_acil()) emergency_set_mode(MODE_ACIL, "ilk SOS");
            if (g_cfg.role == ROLE_MERKEZ) {
                // Merkez: kaynak karta "aldım" (tekrar gelse de yine cevapla, önceki ONAY kaybolmuş olabilir)
                packet_t a;
                mesh_build_reply(&a, p, PKT_ONAY, PKT_SOS, g_cfg.name);
                mesh_send(&a, 200 + (int)(rand32() % 300));
                return true;                       // hedefe ulaştı, daha öteye gitmesin
            }
        }
        return false;
    }
    case PKT_DURUM: {
        if (p->h.body_len < sizeof(durum_body_t)) return true;
        const durum_body_t *d = (const durum_body_t *)p->body;
        bool upgraded = false;
        record_t *r = apply_durum(p->h.src_person, d, p->h.hops, p->h.src_card, &upgraded);
        if (r) {
            on_record_changed(r, "DURUM");
            if (r->status == ST_GUVENDE && r->person) mesh_pending_done(PEND_SOS, 0, r->person);
            if (upgraded) durum_reemit(r, d);
        }
        // Hedefe ulaştı mı: merkeze giden kopya merkezde, kaynak karta giden kopya o kartta durur
        if (card_zero(p->h.hint_card)) return g_cfg.role == ROLE_MERKEZ;
        return card_eq(p->h.hint_card, g_my_card);
    }
    case PKT_MOD:
        return on_mod(p);
    case PKT_KURTARICI:
        on_rescuer_beacon(p, rssi);
        return true;
    default:
        return true;
    }
}

// SOS'un merkez onayı kaynak karta geldi
bool emergency_on_reply(const packet_t *p)
{
    if (p->h.type != PKT_ONAY || p->h.body_len < sizeof(reply_body_t) || p->body[0] != PKT_SOS) return false;
    if (!card_eq(p->h.hint_card, g_my_card)) return false;
    uint32_t person = p->h.dst_person;
    record_t *r = record_find(person);
    if (r) {
        r->merkez_acked = true;
        s_dirty = true;
    }
    mesh_pending_done(PEND_SOS, 0, person);
    char who[9];
    person_to_hex(person, who);
    ESP_LOGI(TAG, "SOS %s merkeze ulasti (%u atlama)", who, p->body[1]);
    display_event("SOS merkeze ulasti");
    phone_t *ph = phone_by_person(person);
    if (ph) phone_send(ph, "MERKEZ_ALDI %s", who);
    return true;
}

// ===================================================================== yoklama (Bluetooth yayınları)

static presence_t *presence_get(uint32_t person)
{
    presence_t *oldest = &s_pres[0];
    for (int i = 0; i < PRESENCE_SIZE; i++) {
        if (s_pres[i].used && s_pres[i].person == person) return &s_pres[i];
    }
    for (int i = 0; i < PRESENCE_SIZE; i++) {
        if (!s_pres[i].used) { oldest = &s_pres[i]; break; }
        if (s_pres[i].last_s < oldest->last_s) oldest = &s_pres[i];
    }
    memset(oldest, 0, sizeof(*oldest));
    oldest->used = true;
    oldest->person = person;
    oldest->first_s = now_s();
    oldest->rssi_max = -128;
    return oldest;
}

static void mark_safe_at_assembly(uint32_t person, const char *how)
{
    record_t *r = record_find(person);
    if (r && r->status == ST_GUVENDE) return;
    // SOS bu toplanma alanında verildiyse (kişi buraya geldikten sonra fenalaştı) ezme
    if (r && status_active(r->status) && card_eq(r->origin_card, g_my_card)) return;
    char who[9];
    person_to_hex(person, who);
    ESP_LOGI(TAG, "Toplanma alani: %s guvende (%s)", who, how);
    // Ağda kaydı olan (SOS'u / durumu bilinen) kişi: takipli gönder.
    // Kaydı olmayan: tek gönderim, 0-20 sn'ye yayılmış; kalabalıkta kanal SOS'lara kalsın.
    send_durum(person, TC_NONE, ST_GUVENDE, BY_TOPLANMA, 0, NULL, r != NULL);
}

void emergency_on_beacon(uint32_t person, int rssi, uint8_t status, uint8_t battery, uint8_t flags)
{
    if (person == 0) return;
    presence_t *pr = presence_get(person);
    uint32_t now = now_s();
    if (now - pr->last_s < 2 && pr->count > 0) return;      // aynı yayını çok sık sayma
    pr->last_s = now;
    pr->count++;
    pr->rssi_sum += rssi;
    pr->rssi_n++;
    if (rssi > pr->rssi_max) pr->rssi_max = (int8_t)rssi;
    pr->status = status;
    pr->battery = battery;
    pr->flags = flags;

    if (!emergency_is_acil() || (flags & PHONE_FLAG_KURTARICI)) return;

    if (g_cfg.role == ROLE_TOPLANMA) {
        if (!pr->safe_sent) {
            pr->safe_sent = true;
            mark_safe_at_assembly(person, "telefonu goruldu");
        }
        return;
    }
    // Telefon kendini mahsur / yardım bekliyor ilan etti ama karta bağlanamadı: onun adına SOS
    if ((status == ST_OLASI_MAHSUR || status == ST_YARDIM) && !pr->auto_sent) {
        record_t *r = record_find(person);
        if (!r || !status_active(r->status)) {
            pr->auto_sent = true;
            record_t t;
            memset(&t, 0, sizeof(t));
            t.person = person;
            t.status = status;
            t.tc = TC_NONE;
            t.floor = -128;
            if (r) {                              // önceden bildiği ad / TC varsa koru
                t.tc = r->tc;
                memcpy(t.name, r->name, sizeof(t.name));
            }
            ESP_LOGW(TAG, "Otomatik SOS: telefon %s durumunda", status_name(status));
            local_sos(&t, true);
        }
    }
}

// ===================================================================== telefon bağlandı

void emergency_on_hello(phone_t *ph)
{
    record_t *r = record_find(ph->person);
    if (r) {
        char who[9];
        person_to_hex(r->person, who);
        phone_send(ph, "DURUM_DEGISTI %s %s %u", who, status_name(r->status), r->by_role);
        if (r->merkez_acked && status_active(r->status)) phone_send(ph, "MERKEZ_ALDI %s", who);
    }
    // Kurtarıcılar işaretlenmez: kurtarıcı uygulaması KURTARICI'yı HELLO'dan ÖNCE göndermeli
    if (g_cfg.role == ROLE_TOPLANMA && emergency_is_acil() && !ph->rescuer) {
        mark_safe_at_assembly(ph->person, "karta baglandi");
    }
}

// ===================================================================== jetonlar (ACİL modda sohbet sınırı)

static token_t *token_get(uint32_t person)
{
    token_t *slot = &s_tok[0];
    for (int i = 0; i < TOKEN_TABLE_SIZE; i++) {
        if (s_tok[i].person == person) return &s_tok[i];
    }
    for (int i = 0; i < TOKEN_TABLE_SIZE; i++) {
        if (s_tok[i].person == 0) { slot = &s_tok[i]; break; }
        if (s_tok[i].last_s < slot->last_s) slot = &s_tok[i];
    }
    slot->person = person;
    slot->tokens = TOKENS_MAX;
    slot->last_s = now_s();
    return slot;
}

// Döner: bir sonraki jetona kalan saniye
static uint32_t token_refill(token_t *t)
{
    uint32_t interval = mesh_duty_percent() >= DUTY_SLOW_PCT ? TOKEN_REFILL_SLOW_S : TOKEN_REFILL_S;
    uint32_t now = now_s();
    if (t->tokens >= TOKENS_MAX) {
        t->last_s = now;
        return 0;
    }
    uint32_t n = (now - t->last_s) / interval;
    if (n) {
        t->tokens = (uint8_t)(t->tokens + n > TOKENS_MAX ? TOKENS_MAX : t->tokens + n);
        t->last_s += n * interval;
        if (t->tokens >= TOKENS_MAX) t->last_s = now;
    }
    return t->tokens >= TOKENS_MAX ? 0 : interval - (now - t->last_s);
}

int emergency_chat_check(phone_t *ph, bool has_text)
{
    if (!emergency_is_acil() || !has_text) return 0;    // NORMAL mod / sadece hazır mesaj: serbest
    if (mesh_duty_percent() >= DUTY_CANNED_ONLY_PCT) {
        phone_send(ph, "ERR kanal cok yogun: sadece hazir mesaj gonderilebilir");
        return -1;
    }
    token_t *t = token_get(ph->person);
    uint32_t wait = token_refill(t);
    if (t->tokens == 0) {
        phone_send(ph, "ERR mesaj hakkin doldu, %" PRIu32 " sn sonra yeni hak", wait);
        phone_send(ph, "JETON 0 %" PRIu32, wait);
        return -1;
    }
    if (t->tokens == TOKENS_MAX) t->last_s = now_s();  // dolum sayacı ilk harcamada başlar
    t->tokens--;
    wait = token_refill(t);
    phone_send(ph, "JETON %u %" PRIu32, t->tokens, wait);
    return 0;
}

// ===================================================================== telefon komutları

static bool need_admin(phone_t *ph)
{
    if (ph->admin) return true;
    phone_send(ph, "ERR yetkili girisi gerekli (YETKILI <PIN>)");
    return false;
}

static void cmd_sos(phone_t *ph, char *args)
{
    if (!ph->hello) { phone_send(ph, "ERR once HELLO"); return; }
    char *s_type = next_tok(&args), *s_tc = next_tok(&args), *s_hash = next_tok(&args);
    char *s_gps = next_tok(&args), *s_acc = next_tok(&args), *s_needs = next_tok(&args);
    char *s_people = next_tok(&args), *s_floor = next_tok(&args), *s_time = next_tok(&args);
    if (!s_time) {
        phone_send(ph, "ERR SOS <YARDIM|OLASI_MAHSUR> <TC|-> <OZET|-> <GPS|-> <DOGRULUK_M> <IHTIYAC_HEX> <KISI> <KAT|-> <ZAMAN|-> [not]");
        return;
    }
    record_t t;
    memset(&t, 0, sizeof(t));
    t.person = ph->person;
    int st = status_from_name(s_type);
    if (st != ST_YARDIM && st != ST_OLASI_MAHSUR) { phone_send(ph, "ERR SOS turu YARDIM veya OLASI_MAHSUR"); return; }
    t.status = (uint8_t)st;
    if (!parse_tc(s_tc, &t.tc)) { phone_send(ph, "ERR TC kodu 6 hane"); return; }
    if (strcmp(s_hash, "-") != 0 && !hex_to_bytes(s_hash, t.close_hash, 4)) {
        phone_send(ph, "ERR kapatma ozeti 8 hex hane");
        return;
    }
    if (!parse_geo(s_gps, &t.gps)) { phone_send(ph, "ERR GPS bicimi: 39.74713,39.49048"); return; }
    long acc = strtol(s_acc, NULL, 10);
    t.gps_acc = acc <= 0 ? 0 : (acc >= 2550 ? 255 : (uint8_t)((acc + 9) / 10));
    t.needs = (uint16_t)strtoul(s_needs, NULL, 16);
    long people = strtol(s_people, NULL, 10);
    t.people = people < 0 ? 0 : (people > 255 ? 255 : (uint8_t)people);
    if (strcmp(s_floor, "-") == 0) t.floor = -128;
    else {
        long f = strtol(s_floor, NULL, 10);
        t.floor = (int8_t)(f < -10 ? -10 : (f > 100 ? 100 : f));
    }
    t.phone_time = strcmp(s_time, "-") == 0 ? 0 : (uint32_t)strtoul(s_time, NULL, 10);
    while (*args == ' ') args++;
    snprintf(t.text, sizeof(t.text), "%s", args);
    utf8_trim(t.text, SOS_TEXT_MAX);
    sanitize_text(t.text);
    memcpy(t.name, ph->name, sizeof(t.name));

    record_t *r = local_sos(&t, st == ST_OLASI_MAHSUR);
    if (!r) { phone_send(ph, "ERR kayit bellegi dolu"); return; }
    phone_send(ph, "SOS_OK %04X %u", mesh_last_msg_id(), r->version);
}

static void cmd_guvende(phone_t *ph, char *args)
{
    if (!ph->hello) { phone_send(ph, "ERR once HELLO"); return; }
    char *s_secret = next_tok(&args);
    uint8_t secret[8] = {0};
    bool has = s_secret && hex_to_bytes(s_secret, secret, 8);
    if (!send_durum(ph->person, TC_NONE, ST_GUVENDE, BY_KISI, ph->person, has ? secret : NULL, true)) {
        phone_send(ph, "ERR kapatma sirri yanlis veya eksik");
        return;
    }
    phone_send(ph, "OK GUVENDE");
}

static void cmd_aldim(phone_t *ph, char *args)
{
    uint32_t person;
    if (!parse_person(next_tok(&args), &person)) { phone_send(ph, "ERR ALDIM <KISI>"); return; }
    record_t *r = record_find(person);
    if (!r) { phone_send(ph, "ERR bu kartta boyle bir kayit yok"); return; }
    if (r->status == ST_GUVENDE) { phone_send(ph, "ERR kisi zaten guvende"); return; }
    send_durum(person, TC_NONE, ST_EKIP_YOLDA, BY_KURTARICI, ph->hello ? ph->person : 0, NULL, true);
    phone_send(ph, "OK ALDIM");
}

static void cmd_kapat(phone_t *ph, char *args)
{
    if (!need_admin(ph)) return;
    uint32_t person;
    if (!parse_person(next_tok(&args), &person)) { phone_send(ph, "ERR KAPAT <KISI>"); return; }
    if (!send_durum(person, TC_NONE, ST_GUVENDE, BY_YETKILI, ph->hello ? ph->person : 0, NULL, true)) {
        phone_send(ph, "ERR kapatilamadi");
        return;
    }
    phone_send(ph, "OK KAPAT");
}

static void cmd_goruldu(phone_t *ph, char *args)
{
    if (!need_admin(ph)) return;
    uint32_t tc;
    char *s = next_tok(&args);
    if (!s || !parse_tc(s, &tc) || tc == TC_NONE) { phone_send(ph, "ERR GORULDU <TC_KOD>"); return; }
    record_t *r = record_find_tc(tc);
    send_durum(r ? r->person : 0, tc, ST_GUVENDE, BY_YETKILI, ph->hello ? ph->person : 0, NULL, true);
    phone_send(ph, "OK GORULDU");
}

static void cmd_ara(phone_t *ph, char *args)
{
    uint32_t tc;
    char *s = next_tok(&args);
    if (!s || !parse_tc(s, &tc) || tc == TC_NONE) { phone_send(ph, "ERR ARA <TC_KOD>"); return; }
    char code[8];
    tc_to_str(tc, code);
    record_t *r = record_find_tc(tc);
    if (!r) {
        phone_send(ph, "SONUC %s HABER_YOK -", code);
        return;
    }
    const char *answer;
    switch (r->status) {
    case ST_GUVENDE:    answer = "IYI"; break;
    case ST_EKIP_YOLDA: answer = "EKIP_YOLDA"; break;
    case ST_YARDIM:
    case ST_OLASI_MAHSUR:
    case ST_IZLENIYOR:  answer = "YARDIM_BEKLIYOR"; break;
    default:            answer = "HABER_YOK"; break;
    }
    // Bilerek KONUM yok: sadece durum ve ne kadar önce
    phone_send(ph, "SONUC %s %s %" PRIu32, code, answer, (now_s() - r->updated_s) / 60);
}

static void cmd_liste(phone_t *ph)
{
    int n = 0;
    char line[240];
    for (int g = 0; g < 3; g++) {                        // önce tehlikede, sonra bilinmiyor, sonra güvende
        for (int i = 0; i < MAX_RECORDS; i++) {
            if (!s_recs[i].used || status_group(s_recs[i].status) != g) continue;
            rec_line(&s_recs[i], line, sizeof(line));
            if (!phone_send(ph, "%s", line)) return;
            n++;
        }
    }
    phone_send(ph, "LISTE_SON %d", n);
}

static void cmd_yakin(phone_t *ph)
{
    int n = 0;
    uint32_t now = now_s();
    for (int i = 0; i < PRESENCE_SIZE; i++) {
        const presence_t *p = &s_pres[i];
        if (!p->used) continue;
        char who[9];
        person_to_hex(p->person, who);
        int avg = p->rssi_n ? (int)(p->rssi_sum / p->rssi_n) : 0;
        if (!phone_send(ph, "GORULEN %s %s %d %d %" PRIu32 " %" PRIu32 " %" PRIu32 " %u %u", who,
                        status_name(p->status), avg, p->rssi_max, (now - p->first_s) / 60,
                        (now - p->last_s) / 60, p->count, p->battery, (p->flags & PHONE_FLAG_HAREKET) ? 1 : 0)) {
            return;
        }
        n++;
    }
    phone_send(ph, "YAKIN_SON %d", n);
}

static void cmd_mod(phone_t *ph, char *args)
{
    if (!need_admin(ph)) return;
    char *s = next_tok(&args);
    if (s && strcmp(s, "ACIL") == 0) send_mod(MODE_ACIL, "yetkili");
    else if (s && strcmp(s, "NORMAL") == 0) send_mod(MODE_NORMAL, "yetkili");
    else { phone_send(ph, "ERR MOD <ACIL|NORMAL>"); return; }
    phone_send(ph, "OK MOD");
}

static void cmd_jeton(phone_t *ph)
{
    if (!emergency_is_acil()) {
        phone_send(ph, "JETON %d 0", TOKENS_MAX);
        return;
    }
    token_t *t = token_get(ph->person);
    uint32_t wait = token_refill(t);
    phone_send(ph, "JETON %u %" PRIu32, t->tokens, wait);
}

bool emergency_cmd(phone_t *ph, const char *cmd, char *args)
{
    if (strcmp(cmd, "SOS") == 0)          cmd_sos(ph, args);
    else if (strcmp(cmd, "GUVENDE") == 0) cmd_guvende(ph, args);
    else if (strcmp(cmd, "ALDIM") == 0)   cmd_aldim(ph, args);
    else if (strcmp(cmd, "KAPAT") == 0)   cmd_kapat(ph, args);
    else if (strcmp(cmd, "GORULDU") == 0) cmd_goruldu(ph, args);
    else if (strcmp(cmd, "ARA") == 0)     cmd_ara(ph, args);
    else if (strcmp(cmd, "LISTE") == 0)   cmd_liste(ph);
    else if (strcmp(cmd, "YAKIN") == 0)   cmd_yakin(ph);
    else if (strcmp(cmd, "MOD") == 0)     cmd_mod(ph, args);
    else if (strcmp(cmd, "JETON") == 0)   cmd_jeton(ph);
    else return false;
    return true;
}

// ===================================================================== başlangıç ve periyodik işler

void emergency_init(void)
{
    records_load();
}

void emergency_tick(void)
{
    uint32_t now = now_s();
    if (s_dirty && now - s_last_save_s >= PERSIST_INTERVAL_S) records_save();

    // Kurtarıcı kartı: "buradayım" de, yakındaki bina kartları kayıtlarını versin
    if (g_cfg.role == ROLE_KURTARICI && emergency_is_acil() &&
        now - s_last_rescuer_beacon_s >= RESCUER_BEACON_S) {
        s_last_rescuer_beacon_s = now;
        packet_t p;
        mesh_header_init(&p.h, PKT_KURTARICI, 0, 0, NULL, NULL, 0);
        p.h.flags |= FLAG_TEK_ATLAMA;
        p.h.body_len = 0;
        mesh_send(&p, 0);
    }
}
