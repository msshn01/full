/* util.c — kimlik, konum ve metin yardımcıları */
#include "app.h"
#include <stdlib.h>
#include <ctype.h>
#include <math.h>
#include "esp_timer.h"
#include "esp_random.h"

uint8_t  g_my_card[CARD_ID_LEN];
uint16_t g_my_tag;

int64_t  now_ms(void) { return esp_timer_get_time() / 1000; }
uint32_t now_s(void)  { return (uint32_t)(esp_timer_get_time() / 1000000); }
// Bluetooth açıkken esp_random() donanımdan gerçek rastgele sayı verir
uint32_t rand32(void) { return esp_random(); }

// ---------------------------------------------------------------- kart kimliği

bool card_eq(const uint8_t *a, const uint8_t *b) { return memcmp(a, b, CARD_ID_LEN) == 0; }
void card_cpy(uint8_t *dst, const uint8_t *src) { memcpy(dst, src, CARD_ID_LEN); }

bool card_zero(const uint8_t *a)
{
    for (int i = 0; i < CARD_ID_LEN; i++) {
        if (a[i]) return false;
    }
    return true;
}

uint16_t card_tag(const uint8_t *card) { return (uint16_t)(card[4] << 8 | card[5]); }

void card_to_hex(const uint8_t *c, char out[13])
{
    snprintf(out, 13, "%02X%02X%02X%02X%02X%02X", c[0], c[1], c[2], c[3], c[4], c[5]);
}

static int hexval(char c)
{
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

// "A1B2..." (tam 2n hane) → n bayt
bool hex_to_bytes(const char *s, uint8_t *out, int n)
{
    if (s == NULL || (int)strlen(s) != 2 * n) return false;
    for (int i = 0; i < n; i++) {
        int hi = hexval(s[2 * i]), lo = hexval(s[2 * i + 1]);
        if (hi < 0 || lo < 0) return false;
        out[i] = (uint8_t)(hi << 4 | lo);
    }
    return true;
}

// ---------------------------------------------------------------- kişi kimliği

bool parse_person(const char *s, uint32_t *out)
{
    if (s == NULL || strlen(s) != 8) return false;
    uint32_t v = 0;
    for (int i = 0; i < 8; i++) {
        int d = hexval(s[i]);
        if (d < 0) return false;
        v = v << 4 | (uint32_t)d;
    }
    if (v == 0) return false;            // 0 = "kimse" anlamında ayrılmış
    *out = v;
    return true;
}

void person_to_hex(uint32_t p, char out[9]) { snprintf(out, 9, "%08" PRIX32, p); }

// ---------------------------------------------------------------- konum

bool geo_valid(const geo_t *g) { return g->lat != 0 || g->lon != 0; }

// "39.74713,39.49048" → derece × 100000. "-" → bilinmiyor (0,0) ve true döner.
bool parse_geo(const char *s, geo_t *out)
{
    if (s == NULL) return false;
    if (strcmp(s, "-") == 0) {
        out->lat = 0;
        out->lon = 0;
        return true;
    }
    char *end;
    double lat = strtod(s, &end);
    if (end == s || *end != ',') return false;
    const char *s2 = end + 1;
    double lon = strtod(s2, &end);
    if (end == s2 || *end != '\0') return false;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return false;
    out->lat = (int32_t)lround(lat * 100000.0);
    out->lon = (int32_t)lround(lon * 100000.0);
    return true;
}

// Tek koordinatı "39.74713" biçiminde yazar (printf'in float desteğine güvenmeden)
void geo_part_str(int32_t v, char *out, int n)
{
    const char *sign = v < 0 ? "-" : "";
    uint32_t a = v < 0 ? (uint32_t)(-(int64_t)v) : (uint32_t)v;
    snprintf(out, n, "%s%" PRIu32 ".%05" PRIu32, sign, a / 100000, a % 100000);
}

void geo_to_str(const geo_t *g, char *out, int n)
{
    if (!geo_valid(g)) {
        snprintf(out, n, "-");
        return;
    }
    char a[16], b[16];
    geo_part_str(g->lat, a, sizeof(a));
    geo_part_str(g->lon, b, sizeof(b));
    snprintf(out, n, "%s,%s", a, b);
}

// İki nokta arası uzaklık (metre). Şehir ölçeğinde düz-dünya yaklaşımı yeterli.
float geo_dist_m(const geo_t *a, const geo_t *b)
{
    float mid_lat = (float)(a->lat + (int64_t)b->lat) * 0.5e-5f * (float)M_PI / 180.0f;
    float dy = (float)(b->lat - a->lat) * 1e-5f * 110540.0f;
    float dx = (float)(b->lon - a->lon) * 1e-5f * 111320.0f * cosf(mid_lat);
    return sqrtf(dx * dx + dy * dy);
}

// ---------------------------------------------------------------- TC kodu (24 bit)

uint32_t tc_get(const uint8_t b[3]) { return (uint32_t)b[0] | (uint32_t)b[1] << 8 | (uint32_t)b[2] << 16; }

void tc_put(uint8_t b[3], uint32_t tc)
{
    b[0] = tc & 0xFF;
    b[1] = (tc >> 8) & 0xFF;
    b[2] = (tc >> 16) & 0xFF;
}

bool parse_tc(const char *s, uint32_t *out)
{
    if (s == NULL) return false;
    if (strcmp(s, "-") == 0) {
        *out = TC_NONE;
        return true;
    }
    size_t n = strlen(s);
    if (n == 0 || n > 6) return false;
    uint32_t v = 0;
    for (size_t i = 0; i < n; i++) {
        if (!isdigit((unsigned char)s[i])) return false;
        v = v * 10 + (uint32_t)(s[i] - '0');
    }
    *out = v;
    return true;
}

void tc_to_str(uint32_t tc, char out[8])
{
    if (tc == TC_NONE) snprintf(out, 8, "-");
    else snprintf(out, 8, "%06" PRIu32, tc);
}

// ---------------------------------------------------------------- metin

void utf8_trim(char *s, size_t max_bytes)
{
    size_t len = strlen(s);
    if (len <= max_bytes) return;
    size_t cut = max_bytes;
    // kesim noktası bir karakterin devam baytına (10xxxxxx) denk geliyorsa geri git
    while (cut > 0 && ((unsigned char)s[cut] & 0xC0) == 0x80) {
        cut--;
    }
    s[cut] = '\0';
}

void sanitize_name(char *s)
{
    for (; *s; s++) {
        unsigned char c = (unsigned char)*s;
        if (c < 0x20 || c == ' ' || c == '|' || c == 0x7F) *s = '_';
    }
}

void sanitize_text(char *s)
{
    for (; *s; s++) {
        unsigned char c = (unsigned char)*s;
        if (c < 0x20 || c == 0x7F) *s = ' ';
    }
}

// Boşlukları atlayıp sıradaki kelimeyi döndürür ve sonunu '\0' yapar. Kelime yoksa NULL.
char *next_tok(char **p)
{
    char *s = *p;
    while (*s == ' ') s++;
    if (*s == '\0') {
        *p = s;
        return NULL;
    }
    char *start = s;
    while (*s && *s != ' ') s++;
    if (*s) *s++ = '\0';
    *p = s;
    return start;
}

// ---------------------------------------------------------------- adlar

static const char *const STATUS_NAMES[ST_COUNT] = {
    "BILINMIYOR", "CEVAPSIZ", "YARDIM", "OLASI_MAHSUR", "EKIP_YOLDA", "GUVENDE", "IZLENIYOR",
};

const char *status_name(uint8_t st) { return st < ST_COUNT ? STATUS_NAMES[st] : "?"; }

int status_from_name(const char *s)
{
    for (int i = 0; i < ST_COUNT; i++) {
        if (s && strcmp(s, STATUS_NAMES[i]) == 0) return i;
    }
    return -1;
}

static const char *const ROLE_NAMES[ROLE_COUNT] = { "BINA", "KURTARICI", "TOPLANMA", "MERKEZ" };

const char *role_name(uint8_t role) { return role < ROLE_COUNT ? ROLE_NAMES[role] : "?"; }

int role_from_name(const char *s)
{
    for (int i = 0; i < ROLE_COUNT; i++) {
        if (s && strcmp(s, ROLE_NAMES[i]) == 0) return i;
    }
    return -1;
}

const char *type_name(uint8_t type)
{
    switch (type) {
    case PKT_MESAJ:         return "MESAJ";
    case PKT_ONAY:          return "ONAY";
    case PKT_SAKLANDI:      return "SAKLANDI";
    case PKT_TASINDIM:      return "TASINDIM";
    case PKT_SOS:           return "SOS";
    case PKT_DURUM:         return "DURUM";
    case PKT_MOD:           return "MOD";
    case PKT_TASINDIM_ONAY: return "TASINDIM_ONAY";
    case PKT_KAYIT:         return "KAYIT";
    case PKT_KURTARICI:     return "KURTARICI";
    default:                return "?";
    }
}

static const char *const NEED_NAMES[NEED_COUNT] = {
    "ENKAZ", "YARALI", "MAHSUR", "YANIMDA_YARALI", "SU", "ILAC", "BARINMA", "GIDA",
    "BEBEK", "GAZ", "YANGIN", "COKME", "ENGELLI", "COCUK", "YASLI",
};

const char *need_name(int bit) { return bit >= 0 && bit < NEED_COUNT ? NEED_NAMES[bit] : "?"; }
