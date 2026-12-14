/* mesh.c — LoRa ağının çekirdeği
 *
 * Her gelen LoRa paketi için karar sırası (mesh_on_lora):
 *   1. Bozuk / eksik paket mi?                         → at
 *   2. Masa testi: yok sayılan karttan DOĞRUDAN mı?     → at
 *   3. (kaynak kart, msg_id, tür, bayraklar, hedef kart) görüldü mü? → at
 *   4. Pakette ACİL bayrağı var mı?                    → ben de ACİL'e geçerim
 *   5. Türüne göre işle (sohbet burada, acil durum emergency.c'de).
 *      İşleyen "bu paket bana geldi, aktarma" derse dur.
 *   6. Değilse aktarıcıyım: yönlü dalga kuralına uyuyorsa rastgele beklemeyle kuyruğa koy.
 *
 * Gönderim: her paket öncelikli kuyruğa girer. Ana döngü kanal boşsa en öncelikli
 * hazır paketi yayar (dinle-sonra-konuş). Son 1 saatin yayın süresi tutulur:
 * yasal sınır olan %10'a yaklaştıkça önce sohbet, sonra diğerleri kısılır; SOS hep gider.
 */
#include "app.h"
#include "driver/gpio.h"
#include "nvs.h"

static const char *TAG = "mesh";

// ===================================================================== sayaçlar

static uint16_t s_msg_counter;
static uint32_t s_rx_count, s_tx_count;

uint16_t mesh_new_msg_id(void) { return ++s_msg_counter; }
uint16_t mesh_last_msg_id(void) { return s_msg_counter; }
uint32_t mesh_rx_count(void) { return s_rx_count; }
uint32_t mesh_tx_count(void) { return s_tx_count; }

// ===================================================================== "gördüklerim" tablosu
//
// Rota pakette yazmaz. Her kart gördüğü paketleri dairesel bir tabloda tutar ve aynı
// paket ikinci kez gelirse atar. Anahtar neden bu kadar uzun?
//   - tür      : ONAY, MESAJ ile aynı msg_id'yi taşır
//   - bayraklar: tekrar denemeleri (deneme bitleri) ve yönlendirilmiş kopya ayrı paket sayılır
//   - hedef kart: eski kart mesajı yeni karta yönlendirdiğinde hedef değişir; zincirleme
//                 yönlendirmede (A→B→C) her halka ayrı paket olmalı
typedef struct {
    uint8_t  card[CARD_ID_LEN];
    uint16_t msg_id;
    uint8_t  type;
    uint8_t  flags;
    uint16_t hint_tag;
} seen_t;

static seen_t s_seen[SEEN_SIZE];
static int s_seen_next, s_seen_count;

// Daha önce gördüysem true. Görmediysem tabloya ekler, false döner.
static bool seen_check_add(const pkt_header_t *h)
{
    uint16_t ht = card_tag(h->hint_card);
    for (int i = 0; i < s_seen_count; i++) {
        const seen_t *s = &s_seen[i];
        if (s->msg_id == h->msg_id && s->type == h->type && s->flags == h->flags &&
            s->hint_tag == ht && card_eq(s->card, h->src_card)) {
            return true;
        }
    }
    seen_t *s = &s_seen[s_seen_next];
    card_cpy(s->card, h->src_card);
    s->msg_id = h->msg_id;
    s->type = h->type;
    s->flags = h->flags;
    s->hint_tag = ht;
    s_seen_next = (s_seen_next + 1) % SEEN_SIZE;
    if (s_seen_count < SEEN_SIZE) s_seen_count++;
    return false;
}

// ===================================================================== kanal doluluğu (duty cycle)
//
// 433 MHz'de bir verici saatin en fazla %10'unda yayın yapabilir. Son 60 dakikanın her
// dakikası için ayrı sayaç: toplam / 3.600.000 ms = doluluk oranı.
typedef struct {
    uint32_t minute;
    uint32_t ms;
} duty_bucket_t;

static duty_bucket_t s_duty[60];

static void duty_add(uint32_t ms)
{
    uint32_t m = now_s() / 60;
    duty_bucket_t *b = &s_duty[m % 60];
    if (b->minute != m) {
        b->minute = m;
        b->ms = 0;
    }
    b->ms += ms;
}

float mesh_duty_percent(void)
{
    uint32_t m = now_s() / 60;
    uint64_t sum = 0;
    for (int i = 0; i < 60; i++) {
        if (s_duty[i].ms && m - s_duty[i].minute < 60) sum += s_duty[i].ms;
    }
    return (float)sum / 36000.0f;     // ms / 3.600.000 × 100
}

// ===================================================================== öncelikli gönderim kuyruğu

typedef struct {
    bool     used;
    uint8_t  prio;            // 0 en önemli
    uint32_t order;           // aynı öncelikte önce gelen önce gider
    int64_t  not_before_ms;   // aktarıcı beklemesi
    packet_t p;
} txq_t;

static txq_t    s_txq[TXQ_SIZE];
static uint32_t s_txq_order;
static int64_t  s_backoff_until_ms;

static int packet_len(const packet_t *p) { return (int)sizeof(pkt_header_t) + p->h.body_len; }

// 0: hayat kurtaran (SOS, DURUM, KAYIT, MOD, SOS'un merkez onayı)
// 1: ağın düzgün çalışması için (ONAY, SAKLANDI, TAŞINDIM, kurtarıcı sinyali)
// 2: sohbet
static uint8_t packet_prio(const packet_t *p)
{
    switch (p->h.type) {
    case PKT_SOS:
    case PKT_DURUM:
    case PKT_KAYIT:
    case PKT_MOD:
        return 0;
    case PKT_ONAY:
        return (p->h.body_len >= 1 && p->body[0] == PKT_SOS) ? 0 : 1;
    case PKT_MESAJ:
        return 2;
    default:
        return 1;
    }
}

static bool txq_push(const packet_t *p, int delay_ms)
{
    uint8_t prio = packet_prio(p);
    int slot = -1;
    for (int i = 0; i < TXQ_SIZE; i++) {
        if (!s_txq[i].used) {
            slot = i;
            break;
        }
    }
    if (slot < 0) {
        // Kuyruk dolu: en önemsiz ve en yeni paketi feda et (SOS asla feda edilmez)
        int victim = -1;
        for (int i = 0; i < TXQ_SIZE; i++) {
            if (victim < 0 || s_txq[i].prio > s_txq[victim].prio ||
                (s_txq[i].prio == s_txq[victim].prio && s_txq[i].order > s_txq[victim].order)) {
                victim = i;
            }
        }
        if (victim >= 0 && s_txq[victim].prio > prio) {
            ESP_LOGW(TAG, "Kuyruk dolu: %s atildi, yerine %s", type_name(s_txq[victim].p.h.type),
                     type_name(p->h.type));
            slot = victim;
        } else {
            ESP_LOGW(TAG, "Kuyruk dolu: %s #%04X atildi", type_name(p->h.type), p->h.msg_id);
            return false;
        }
    }
    txq_t *e = &s_txq[slot];
    e->used = true;
    e->prio = prio;
    e->order = s_txq_order++;
    e->not_before_ms = now_ms() + delay_ms;
    memcpy(&e->p, p, (size_t)packet_len(p));
    return true;
}

int mesh_queue_len(void)
{
    int n = 0;
    for (int i = 0; i < TXQ_SIZE; i++) n += s_txq[i].used;
    return n;
}

static void txq_service(void)
{
    int64_t now = now_ms();
    if (now < s_backoff_until_ms) return;

    int best = -1;
    for (int i = 0; i < TXQ_SIZE; i++) {
        const txq_t *e = &s_txq[i];
        if (!e->used || now < e->not_before_ms) continue;
        if (best < 0 || e->prio < s_txq[best].prio ||
            (e->prio == s_txq[best].prio && e->order < s_txq[best].order)) {
            best = i;
        }
    }
    if (best < 0) return;
    txq_t *e = &s_txq[best];

    // Kanal bütçesi: yasal sınıra gelindiyse sadece hayat kurtaran paketler
    float duty = mesh_duty_percent();
    if (duty >= DUTY_LIMIT_PCT && e->prio > 0) {
        ESP_LOGW(TAG, "Hava suresi %%%.1f: %s gonderilmedi", duty, type_name(e->p.h.type));
        e->used = false;
        return;
    }
    if (emergency_is_acil() && duty >= DUTY_SLOW_PCT && e->prio >= 2) {
        ESP_LOGW(TAG, "ACIL + kanal %%%.1f dolu: sohbet paketi atildi", duty);
        e->used = false;
        return;
    }
    // Dinle-sonra-konuş: başka kart yayındaysa biraz geri çekil
    if (lora_channel_busy()) {
        s_backoff_until_ms = now + LBT_BACKOFF_MIN_MS + (int64_t)(rand32() % (LBT_BACKOFF_MAX_MS - LBT_BACKOFF_MIN_MS + 1));
        return;
    }

    packet_t p;
    memcpy(&p, &e->p, sizeof(p));
    e->used = false;

    seen_check_add(&p.h);              // kendi paketim geri dönerse tanıyayım
    gpio_set_level(LED_GPIO, 1);
    int airtime = lora_send((const uint8_t *)&p, packet_len(&p));
    gpio_set_level(LED_GPIO, 0);
    lora_start_receive();
    duty_add((uint32_t)airtime);
    s_tx_count++;

    char from[9], to[9];
    person_to_hex(p.h.src_person, from);
    person_to_hex(p.h.dst_person, to);
    ESP_LOGI(TAG, "TX %s #%04X %s->%s atlama=%d/%d %dB %dms bayrak=%02X", type_name(p.h.type), p.h.msg_id,
             from, to, p.h.hops, p.h.max_hops, packet_len(&p), airtime, p.h.flags);
}

// ===================================================================== paket oluşturma

void mesh_header_init(pkt_header_t *h, uint8_t type, uint32_t src_person, uint32_t dst_person,
                      const uint8_t *hint_card, const geo_t *target, uint8_t max_hops)
{
    memset(h, 0, sizeof(*h));
    h->type = type;
    h->flags = emergency_is_acil() ? FLAG_ACIL : 0;
    h->msg_id = mesh_new_msg_id();
    h->src_person = src_person;
    h->dst_person = dst_person;
    card_cpy(h->src_card, g_my_card);
    h->src_loc = g_cfg.loc;
    if (hint_card) card_cpy(h->hint_card, hint_card);
    if (target) h->target = *target;
    h->hops = 0;
    h->max_hops = max_hops;
    if (geo_valid(&h->target) && geo_valid(&g_cfg.loc)) {
        float d = geo_dist_m(&g_cfg.loc, &h->target) / 10.0f;
        h->last_dist = d > 65535.0f ? 65535 : (uint16_t)d;
    } else {
        h->last_dist = 0xFFFF;
    }
    h->relay_tag = g_my_tag;
}

bool mesh_send(const packet_t *p, int delay_ms)
{
    return txq_push(p, delay_ms);
}

static int relay_jitter(void)
{
    return RELAY_JITTER_MIN_MS + (int)(rand32() % (RELAY_JITTER_MAX_MS - RELAY_JITTER_MIN_MS + 1));
}

// ONAY / SAKLANDI: asıl paketi gönderen kişiye, asıl paketin çıktığı karta doğru
void mesh_build_reply(packet_t *out, const packet_t *orig, uint8_t type, uint8_t acked_type, const char *name)
{
    mesh_header_init(&out->h, type, orig->h.dst_person, orig->h.src_person,
                     orig->h.src_card, &orig->h.src_loc, MAX_HOPS_DEFAULT);
    out->h.msg_id = orig->h.msg_id;              // hangi mesaja cevap olduğu buradan anlaşılır
    reply_body_t *b = (reply_body_t *)out->body;
    size_t n = strlen(name);
    if (n > NAME_MAX) n = NAME_MAX;
    b->acked_type = acked_type;
    b->orig_hops = orig->h.hops;
    b->name_len = (uint8_t)n;
    memcpy(out->body + sizeof(reply_body_t), name, n);
    out->h.body_len = (uint8_t)(sizeof(reply_body_t) + n);
}

// ===================================================================== aktarma kararı (yönlü dalga)

static void relay_maybe(const packet_t *in)
{
    const pkt_header_t *h = &in->h;
    if (h->flags & FLAG_TEK_ATLAMA) return;
    if (h->hops >= h->max_hops) return;

    bool me_known = geo_valid(&g_cfg.loc);
    bool target_known = geo_valid(&h->target);
    float my_dist = (me_known && target_known) ? geo_dist_m(&g_cfg.loc, &h->target) : 1e9f;
    float last = h->last_dist == 0xFFFF ? 1e9f : h->last_dist * 10.0f;
    bool progress = me_known && target_known && my_dist < last - PROGRESS_M;
    bool ok = false;

    switch (h->type) {
    case PKT_MOD:
        ok = true;                                   // tek istisna: yönetici komutu tüm ağa
        break;
    case PKT_SOS:
    case PKT_DURUM:
    case PKT_KAYIT:
        if (h->hops < LOCAL_SPREAD_HOPS) ok = true;  // yakın çevre: kurtarıcılar duysun
        else if (progress) ok = true;                // merkeze doğru yönlü dalga
        if ((h->flags & FLAG_ARAMA) && me_known && geo_valid(&h->src_loc) &&
            geo_dist_m(&g_cfg.loc, &h->src_loc) <= SEARCH_RADIUS_SOS_M) {
            ok = true;                               // merkez bulunamıyor: kaynak çevresinde ara
        }
        break;
    default:
        if (!target_known) ok = h->hops < LOCAL_SPREAD_HOPS;
        else if (h->flags & FLAG_ARAMA) ok = me_known && my_dist <= SEARCH_RADIUS_CHAT_M;
        else ok = progress;
        break;
    }
    if (!ok) return;

    packet_t out;
    memcpy(&out, in, (size_t)packet_len(in));
    out.h.hops++;
    out.h.relay_tag = g_my_tag;
    if (progress) {
        float d = my_dist / 10.0f;
        out.h.last_dist = d > 65535.0f ? 65535 : (uint16_t)d;
    }
    txq_push(&out, relay_jitter());
}

// ===================================================================== yönlendirme notları
//
// "Bu kişi artık şu kartta". TAŞINDIM paketini alan ESKİ kart yazar. Kalıcı bellekte
// saklanır (kart yeniden başlasa da mesajlar doğru yere gider). Dolarsa en eski silinir.
typedef struct {
    uint32_t person;          // 0 = boş
    uint8_t  card[CARD_ID_LEN];
    geo_t    loc;
    uint32_t order;
} note_t;

static note_t   s_notes[NOTES_SIZE];
static uint32_t s_note_order;
static bool     s_notes_dirty;

static note_t *note_find(uint32_t person)
{
    for (int i = 0; i < NOTES_SIZE; i++) {
        if (s_notes[i].person == person) return &s_notes[i];
    }
    return NULL;
}

static void note_set(uint32_t person, const uint8_t *card, const geo_t *loc)
{
    note_t *n = note_find(person);
    if (!n) {
        n = &s_notes[0];
        for (int i = 0; i < NOTES_SIZE; i++) {
            if (s_notes[i].person == 0) { n = &s_notes[i]; break; }
            if (s_notes[i].order < n->order) n = &s_notes[i];
        }
    }
    n->person = person;
    card_cpy(n->card, card);
    n->loc = *loc;
    n->order = ++s_note_order;
    s_notes_dirty = true;
}

static void note_del(uint32_t person)
{
    note_t *n = note_find(person);
    if (n) {
        memset(n, 0, sizeof(*n));
        s_notes_dirty = true;
    }
}

static void notes_save(void)
{
    nvs_handle_t h;
    if (nvs_open("acil", NVS_READWRITE, &h) != ESP_OK) return;
    nvs_set_blob(h, "notes", s_notes, sizeof(s_notes));
    nvs_commit(h);
    nvs_close(h);
    s_notes_dirty = false;
}

static void notes_load(void)
{
    nvs_handle_t h;
    if (nvs_open("acil", NVS_READONLY, &h) != ESP_OK) return;
    size_t len = sizeof(s_notes);
    if (nvs_get_blob(h, "notes", s_notes, &len) != ESP_OK || len != sizeof(s_notes)) {
        memset(s_notes, 0, sizeof(s_notes));
    }
    nvs_close(h);
    for (int i = 0; i < NOTES_SIZE; i++) {
        if (s_notes[i].order > s_note_order) s_note_order = s_notes[i].order;
    }
}

// Paketi nottaki yeni karta yönlendir (YONLENDIRILDI bayrağıyla)
static void forward_to_note(const packet_t *orig, const note_t *n)
{
    if (orig->h.hops >= orig->h.max_hops || card_eq(n->card, g_my_card)) return;
    packet_t f;
    memcpy(&f, orig, (size_t)packet_len(orig));
    f.h.flags |= FLAG_YONLENDIRILDI;
    f.h.flags &= (uint8_t)~FLAG_ARAMA;
    card_cpy(f.h.hint_card, n->card);
    f.h.target = n->loc;
    f.h.hops++;
    f.h.relay_tag = g_my_tag;
    f.h.last_dist = geo_valid(&g_cfg.loc) && geo_valid(&n->loc)
                    ? (uint16_t)(geo_dist_m(&g_cfg.loc, &n->loc) / 10.0f) : 0xFFFF;
    char who[9], to[13];
    person_to_hex(orig->h.dst_person, who);
    card_to_hex(n->card, to);
    ESP_LOGI(TAG, "%s #%04X yonlendirildi: %s artik %s kartinda", type_name(orig->h.type), orig->h.msg_id, who, to);
    txq_push(&f, relay_jitter());
}

// ===================================================================== bekleyen mesajlar (inbox)
//
// Kişi bu karta bağlı değilken ona gelen MESAJ / ONAY / SAKLANDI paketleri burada bekler.
// Kişi HELLO deyince teslim edilir; başka karta taşındığını öğrenince oraya yönlendirilir.
typedef struct {
    bool     used;
    uint32_t order;
    packet_t p;
} inbox_t;

static inbox_t  s_inbox[INBOX_SIZE];
static uint32_t s_inbox_order;

static void inbox_put(const packet_t *p)
{
    inbox_t *slot = NULL;
    for (int i = 0; i < INBOX_SIZE; i++) {
        if (!s_inbox[i].used) { slot = &s_inbox[i]; break; }
    }
    if (!slot) {                                  // dolu: en eskisinin üstüne
        slot = &s_inbox[0];
        for (int i = 1; i < INBOX_SIZE; i++) {
            if (s_inbox[i].order < slot->order) slot = &s_inbox[i];
        }
        ESP_LOGW(TAG, "Bekleyen mesaj kutusu dolu, en eski silindi");
    }
    slot->used = true;
    slot->order = ++s_inbox_order;
    memcpy(&slot->p, p, (size_t)packet_len(p));
}

int mesh_inbox_count(void)
{
    int n = 0;
    for (int i = 0; i < INBOX_SIZE; i++) n += s_inbox[i].used;
    return n;
}

// ===================================================================== tekrar denemeler

typedef struct {
    bool     used;
    uint8_t  kind;            // PEND_*
    uint32_t person;          // bekleyen kişi (gönderen)
    uint16_t msg_id;
    uint8_t  attempts;        // kaç kez TEKRAR gönderildi
    uint32_t first_s;
    uint32_t next_s;
    packet_t p;
} pending_t;

static pending_t s_pend[PENDING_SIZE];

static uint32_t sos_retry_delay(uint8_t attempts)
{
    uint32_t d = SOS_RETRY_FIRST_S;
    for (int i = 0; i < attempts && d < SOS_RETRY_MAX_S; i++) d *= 2;
    return d > SOS_RETRY_MAX_S ? SOS_RETRY_MAX_S : d;
}

bool mesh_send_tracked(const packet_t *p, uint8_t kind, uint32_t person)
{
    // SOS / DURUM: aynı kişinin eski sürümü artık geçersiz
    if (kind == PEND_SOS || kind == PEND_DURUM) {
        for (int i = 0; i < PENDING_SIZE; i++) {
            if (s_pend[i].used && s_pend[i].kind == kind && s_pend[i].person == person) {
                s_pend[i].used = false;
            }
        }
    }
    pending_t *slot = NULL;
    for (int i = 0; i < PENDING_SIZE; i++) {
        if (!s_pend[i].used) { slot = &s_pend[i]; break; }
    }
    if (!slot) {
        // yer yoksa en eski sohbet takibini bırak (SOS takibi bırakılmaz)
        for (int i = 0; i < PENDING_SIZE; i++) {
            if (s_pend[i].kind == PEND_CHAT && (!slot || s_pend[i].first_s < slot->first_s)) slot = &s_pend[i];
        }
    }
    if (slot) {
        uint32_t now = now_s();
        slot->used = true;
        slot->kind = kind;
        slot->person = person;
        slot->msg_id = p->h.msg_id;
        slot->attempts = 0;
        slot->first_s = now;
        switch (kind) {
        case PEND_CHAT:     slot->next_s = now + CHAT_RETRY_1_S; break;
        case PEND_TASINDIM: slot->next_s = now + TASINDIM_RETRY_S; break;
        case PEND_SOS:      slot->next_s = now + sos_retry_delay(0); break;
        default:            slot->next_s = now + DURUM_RETRY_S; break;
        }
        memcpy(&slot->p, p, (size_t)packet_len(p));
    }
    return txq_push(p, 0);
}

bool mesh_pending_done(uint8_t kind, uint16_t msg_id, uint32_t person)
{
    bool found = false;
    for (int i = 0; i < PENDING_SIZE; i++) {
        pending_t *e = &s_pend[i];
        if (e->used && e->kind == kind && e->person == person &&
            (kind == PEND_SOS || kind == PEND_DURUM || e->msg_id == msg_id)) {
            e->used = false;
            found = true;
        }
    }
    return found;
}

// Aynı paketi yeniden gönder: deneme bitleri değişir (aracılar "gördüm" deyip atmasın)
static void resend(pending_t *e, bool search)
{
    packet_t p;
    memcpy(&p, &e->p, (size_t)packet_len(&e->p));
    p.h.flags = (uint8_t)((p.h.flags & ~FLAG_DENEME_MASK) | (((e->attempts) & 3) << FLAG_DENEME_SHIFT));
    p.h.flags = emergency_is_acil() ? (p.h.flags | FLAG_ACIL) : (p.h.flags & (uint8_t)~FLAG_ACIL);
    if (search) p.h.flags |= FLAG_ARAMA;
    ESP_LOGI(TAG, "Tekrar #%d: %s #%04X%s", e->attempts, type_name(p.h.type), p.h.msg_id,
             search ? " (sinirli arama)" : "");
    txq_push(&p, 0);
}

static void pending_service(void)
{
    uint32_t now = now_s();
    for (int i = 0; i < PENDING_SIZE; i++) {
        pending_t *e = &s_pend[i];
        if (!e->used || now < e->next_s) continue;

        switch (e->kind) {
        case PEND_CHAT:
            if (e->attempts == 0) {
                e->attempts = 1;
                resend(e, false);
                e->next_s = e->first_s + CHAT_RETRY_2_S;
            } else if (e->attempts == 1) {
                e->attempts = 2;
                resend(e, true);                       // son deneme: ipucu çevresinde ara
                e->next_s = e->first_s + CHAT_TIMEOUT_S;
            } else {
                char to[9];
                person_to_hex(e->p.h.dst_person, to);
                phone_t *ph = phone_by_person(e->person);
                if (ph) phone_send(ph, "TIMEOUT %04X %s", e->msg_id, to);
                ESP_LOGW(TAG, "Mesaj #%04X icin cevap gelmedi", e->msg_id);
                e->used = false;
            }
            break;
        case PEND_TASINDIM:
            if (e->attempts < 2) {
                e->attempts++;
                resend(e, false);
                e->next_s = now + TASINDIM_RETRY_S;
            } else {
                ESP_LOGW(TAG, "TASINDIM onayi gelmedi, vazgecildi");
                e->used = false;
            }
            break;
        case PEND_SOS:                                 // merkez onayı gelene kadar vazgeçme
            e->attempts++;
            resend(e, e->attempts >= SOS_SEARCH_AFTER);
            e->next_s = now + sos_retry_delay(e->attempts);
            break;
        default:                                       // PEND_DURUM: bir kez tekrar yeter
            e->attempts++;
            resend(e, false);
            e->used = false;
            break;
        }
    }
}

// ===================================================================== sohbet: telefonla

static bool parse_chat(const packet_t *p, uint8_t *hazir, char *name, char *text)
{
    if (p->h.body_len < sizeof(chat_body_t)) return false;
    const chat_body_t *b = (const chat_body_t *)p->body;
    int name_len = b->name_len;
    int text_len = p->h.body_len - (int)sizeof(chat_body_t) - name_len;
    if (name_len > NAME_MAX || text_len < 0 || text_len > CHAT_TEXT_MAX) return false;
    *hazir = b->hazir;
    memcpy(name, p->body + sizeof(chat_body_t), name_len);
    name[name_len] = '\0';
    memcpy(text, p->body + sizeof(chat_body_t) + name_len, text_len);
    text[text_len] = '\0';
    sanitize_name(name);
    sanitize_text(text);
    return true;
}

static bool chat_deliver(phone_t *ph, const packet_t *p)
{
    uint8_t hazir;
    char name[NAME_MAX + 1], text[CHAT_TEXT_MAX + 1];
    if (!parse_chat(p, &hazir, name, text)) return true;     // bozuk: teslim edilmiş say, sakla(ma)
    char from[9], card[13], loc[24];
    person_to_hex(p->h.src_person, from);
    card_to_hex(p->h.src_card, card);
    geo_to_str(&p->h.src_loc, loc, sizeof(loc));
    return phone_send(ph, "MSG %04X %s %s %s %u %u %s|%s", p->h.msg_id, from, card, loc,
                      p->h.hops, hazir, name[0] ? name : "-", text);
}

static bool reply_to_phone(phone_t *ph, const packet_t *p)
{
    if (p->h.body_len < sizeof(reply_body_t)) return true;
    const reply_body_t *b = (const reply_body_t *)p->body;
    char name[NAME_MAX + 1];
    int n = b->name_len > NAME_MAX ? NAME_MAX : b->name_len;
    if ((int)sizeof(reply_body_t) + n > p->h.body_len) n = 0;
    memcpy(name, p->body + sizeof(reply_body_t), n);
    name[n] = '\0';
    sanitize_name(name);
    char who[9], card[13], loc[24];
    person_to_hex(p->h.src_person, who);
    card_to_hex(p->h.src_card, card);
    geo_to_str(&p->h.src_loc, loc, sizeof(loc));
    if (p->h.type == PKT_ONAY) {
        return phone_send(ph, "ACK %04X %s %s %s %u %s", p->h.msg_id, who, card, loc, b->orig_hops,
                          name[0] ? name : "-");
    }
    return phone_send(ph, "STORED %04X %s %s %s %u", p->h.msg_id, who, card, loc, b->orig_hops);
}

// Kişi bu karta bağlandı: bekleyenleri ver
static void inbox_flush(phone_t *ph)
{
    for (int i = 0; i < INBOX_SIZE; i++) {
        inbox_t *e = &s_inbox[i];
        if (!e->used || e->p.h.dst_person != ph->person) continue;
        if (e->p.h.type == PKT_MESAJ) {
            if (!chat_deliver(ph, &e->p)) return;          // telefon hazır değil, sonra
            packet_t r;
            mesh_build_reply(&r, &e->p, PKT_ONAY, PKT_MESAJ, ph->name);
            txq_push(&r, relay_jitter());
        } else {
            if (!reply_to_phone(ph, &e->p)) return;
        }
        e->used = false;
    }
}

void chat_on_hello(phone_t *ph, const uint8_t *prev_card, const geo_t *prev_loc)
{
    note_del(ph->person);                        // kişi burada: eski yönlendirme notu geçersiz
    if (prev_card && !card_zero(prev_card) && !card_eq(prev_card, g_my_card)) {
        // Eski karta "bu kişi artık bende" de. Eski kart notu yazar ve bekleyenleri gönderir.
        packet_t p;
        mesh_header_init(&p.h, PKT_TASINDIM, ph->person, 0, prev_card, prev_loc, MAX_HOPS_DEFAULT);
        p.h.body_len = 0;
        mesh_send_tracked(&p, PEND_TASINDIM, ph->person);
    }
    inbox_flush(ph);
}

void chat_send_from_phone(phone_t *ph, uint32_t dst, const uint8_t *hint_card,
                          const geo_t *hint_loc, uint8_t hazir, const char *text)
{
    if (emergency_chat_check(ph, text[0] != '\0') != 0) return;   // ACİL: jeton / kanal sınırı

    packet_t p;
    mesh_header_init(&p.h, PKT_MESAJ, ph->person, dst, hint_card, hint_loc, MAX_HOPS_DEFAULT);
    chat_body_t *b = (chat_body_t *)p.body;
    size_t nl = strlen(ph->name), tl = strlen(text);
    b->hazir = hazir;
    b->name_len = (uint8_t)nl;
    memcpy(p.body + sizeof(chat_body_t), ph->name, nl);
    memcpy(p.body + sizeof(chat_body_t) + nl, text, tl);
    p.h.body_len = (uint8_t)(sizeof(chat_body_t) + nl + tl);

    char to[9];
    person_to_hex(dst, to);
    phone_send(ph, "SENT %04X %s", p.h.msg_id, to);

    // Alıcı aynı karta bağlıysa radyoya hiç çıkma
    phone_t *rcv = phone_by_person(dst);
    if (rcv && chat_deliver(rcv, &p)) {
        char card[13], loc[24];
        card_to_hex(g_my_card, card);
        geo_to_str(&g_cfg.loc, loc, sizeof(loc));
        phone_send(ph, "ACK %04X %s %s %s 0 %s", p.h.msg_id, to, card, loc, rcv->name);
        return;
    }
    // İpucu bu kartın kendisi ama kişi bağlı değil
    if (card_eq(hint_card, g_my_card)) {
        note_t *n = note_find(dst);
        if (n) {                                   // başka karta taşınmış: oraya yolla
            card_cpy(p.h.hint_card, n->card);
            p.h.target = n->loc;
            p.h.flags |= FLAG_YONLENDIRILDI;
            p.h.last_dist = geo_valid(&g_cfg.loc) && geo_valid(&n->loc)
                            ? (uint16_t)(geo_dist_m(&g_cfg.loc, &n->loc) / 10.0f) : 0xFFFF;
        } else {                                   // burada bekletilir
            inbox_put(&p);
            char card[13], loc[24];
            card_to_hex(g_my_card, card);
            geo_to_str(&g_cfg.loc, loc, sizeof(loc));
            phone_send(ph, "STORED %04X %s %s %s 0", p.h.msg_id, to, card, loc);
            return;
        }
    }
    mesh_send_tracked(&p, PEND_CHAT, ph->person);
}

// ===================================================================== sohbet: radyodan

// MESAJ bana mı? Döner: true = işlendi, aktarma
static bool chat_on_message(const packet_t *p)
{
    bool for_me = card_eq(p->h.hint_card, g_my_card);
    bool search = (p->h.flags & FLAG_ARAMA) != 0;
    phone_t *ph = phone_by_person(p->h.dst_person);

    if (ph && (for_me || search)) {                // alıcı bana bağlı
        packet_t r;
        if (chat_deliver(ph, p)) {
            mesh_build_reply(&r, p, PKT_ONAY, PKT_MESAJ, ph->name);
        } else {
            inbox_put(p);
            mesh_build_reply(&r, p, PKT_SAKLANDI, PKT_MESAJ, "");
        }
        txq_push(&r, relay_jitter());
        return true;
    }
    note_t *n = note_find(p->h.dst_person);
    if (n && (for_me || search)) {                 // kişi taşınmış: yeni kartına yönlendir
        forward_to_note(p, n);
        return true;
    }
    if (for_me) {                                  // kişi burada değil: sakla, gönderene haber ver
        inbox_put(p);
        packet_t r;
        mesh_build_reply(&r, p, PKT_SAKLANDI, PKT_MESAJ, "");
        txq_push(&r, relay_jitter());
        return true;
    }
    return false;
}

static bool chat_on_reply(const packet_t *p)
{
    if (!card_eq(p->h.hint_card, g_my_card)) return false;
    if (p->h.body_len < sizeof(reply_body_t) || p->body[0] != PKT_MESAJ) return false;
    mesh_pending_done(PEND_CHAT, p->h.msg_id, p->h.dst_person);
    phone_t *ph = phone_by_person(p->h.dst_person);
    if (!ph || !reply_to_phone(ph, p)) {
        note_t *n = note_find(p->h.dst_person);
        if (n) forward_to_note(p, n);              // gönderen de taşınmış
        else inbox_put(p);
    }
    return true;
}

// Eski kart: "bu kişi artık şu kartta"
static bool on_tasindim(const packet_t *p)
{
    if (!card_eq(p->h.hint_card, g_my_card)) return false;
    uint32_t person = p->h.src_person;
    note_set(person, p->h.src_card, &p->h.src_loc);
    char who[9], card[13];
    person_to_hex(person, who);
    card_to_hex(p->h.src_card, card);
    ESP_LOGI(TAG, "TASINDIM: %s -> %s (not yazildi)", who, card);
    display_event("%s tasindi", who);

    // Bu kişi için bekleyenleri yeni kartına gönder
    note_t *n = note_find(person);
    for (int i = 0; i < INBOX_SIZE && n; i++) {
        if (s_inbox[i].used && s_inbox[i].p.h.dst_person == person) {
            forward_to_note(&s_inbox[i].p, n);
            s_inbox[i].used = false;
        }
    }
    // Yeni karta "notu aldım"
    packet_t a;
    mesh_header_init(&a.h, PKT_TASINDIM_ONAY, person, person, p->h.src_card, &p->h.src_loc, MAX_HOPS_DEFAULT);
    a.h.msg_id = p->h.msg_id;
    a.h.body_len = 0;
    txq_push(&a, relay_jitter());
    return true;
}

static bool on_tasindim_onay(const packet_t *p)
{
    if (!card_eq(p->h.hint_card, g_my_card)) return false;
    mesh_pending_done(PEND_TASINDIM, p->h.msg_id, p->h.src_person);
    return true;
}

// ===================================================================== giriş noktaları

void mesh_init(void)
{
    s_msg_counter = (uint16_t)rand32();     // her açılışta farklı başlasın (tekrar ayıklama)
    notes_load();
    gpio_reset_pin(LED_GPIO);
    gpio_set_direction(LED_GPIO, GPIO_MODE_OUTPUT);
    gpio_set_level(LED_GPIO, 0);
}

void mesh_on_lora(const uint8_t *data, int len, int rssi)
{
    if (len < (int)sizeof(pkt_header_t)) return;
    packet_t p;
    memset(&p, 0, sizeof(p));
    memcpy(&p, data, len > (int)sizeof(p) ? sizeof(p) : (size_t)len);
    if (p.h.body_len > PKT_MAX_BODY || packet_len(&p) != len) {
        ESP_LOGW(TAG, "Bicimsiz paket (%d bayt)", len);
        return;
    }
    // Masa testi: kartlar yan yanayken çok atlamayı göstermek için
    if (!card_zero(g_cfg.ignore_card) && p.h.relay_tag == card_tag(g_cfg.ignore_card)) return;
    if (card_eq(p.h.src_card, g_my_card)) return;          // kendi paketim geri döndü
    if (seen_check_add(&p.h)) return;
    s_rx_count++;

    char from[9], to[9];
    person_to_hex(p.h.src_person, from);
    person_to_hex(p.h.dst_person, to);
    ESP_LOGI(TAG, "RX %s #%04X %s->%s atlama=%d rssi=%d bayrak=%02X", type_name(p.h.type), p.h.msg_id,
             from, to, p.h.hops, rssi, p.h.flags);

    if (p.h.flags & FLAG_ACIL) emergency_note_acil_flag();

    bool consumed = false;
    switch (p.h.type) {
    case PKT_MESAJ:
        consumed = chat_on_message(&p);
        break;
    case PKT_ONAY:
    case PKT_SAKLANDI:
        consumed = chat_on_reply(&p) || emergency_on_reply(&p);
        break;
    case PKT_TASINDIM:
        consumed = on_tasindim(&p);
        break;
    case PKT_TASINDIM_ONAY:
        consumed = on_tasindim_onay(&p);
        break;
    case PKT_SOS:
    case PKT_DURUM:
    case PKT_KAYIT:
    case PKT_MOD:
    case PKT_KURTARICI:
        consumed = emergency_on_packet(&p, rssi);
        break;
    default:
        consumed = true;                                   // tanımadığım tür: aktarma
        break;
    }
    if (!consumed) relay_maybe(&p);
}

void mesh_tick(void)
{
    txq_service();
    pending_service();
    static uint32_t last_note_save;
    if (s_notes_dirty && now_s() - last_note_save >= 5) {
        last_note_save = now_s();
        notes_save();
    }
}
