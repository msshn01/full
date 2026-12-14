/* gateway.c — MERKEZ kartı: mesh'teki kayıtları koordinasyon merkezine iletir
 *
 *  İki çıkış (ikisi birden çalışır):
 *   1. USB seri (her zaman): her olay "GW {json}" satırı olarak basılır. Laptopa takılı
 *      kartın çıktısını okuyan küçük bir betik bunları panele aktarabilir. Wi-Fi sorun
 *      çıkarırsa demo bununla kurtarılır.
 *   2. Wi-Fi (KUR WIFI + KUR SUNUCU verildiyse): yerel ağdaki Spring sunucusuna
 *      POST /api/safety-checks. İnternet GEREKMEZ, laptop ile aynı ağ yeter.
 *
 *  Gönderim ayrı görevde yapılır; ana döngü (LoRa, Bluetooth) beklemez.
 */
#include "app.h"
#include "freertos/FreeRTOS.h"
#include "freertos/queue.h"
#include "freertos/task.h"
#include "esp_wifi.h"
#include "esp_netif.h"
#include "esp_event.h"
#include "esp_http_client.h"

static const char *TAG = "merkez";

typedef struct {
    char body[256];
    char device[24];
} http_job_t;

static QueueHandle_t s_queue;
static bool          s_started;
static volatile bool s_wifi_up;

// JSON metni için kaçış: " \ ve kontrol karakterleri
static void json_escape(const char *in, char *out, int n)
{
    int k = 0;
    for (; *in && k < n - 7; in++) {
        unsigned char c = (unsigned char)*in;
        if (c == '"' || c == '\\') {
            out[k++] = '\\';
            out[k++] = (char)c;
        } else if (c < 0x20) {
            k += snprintf(out + k, n - k, "\\u%04x", c);
        } else {
            out[k++] = (char)c;
        }
    }
    out[k] = '\0';
}

static int needs_json(uint16_t needs, char *out, int n)
{
    int k = snprintf(out, n, "[");
    bool first = true;
    for (int b = 0; b < NEED_COUNT && k < n - 20; b++) {
        if (needs & (1u << b)) {
            k += snprintf(out + k, n - k, "%s\"%s\"", first ? "" : ",", need_name(b));
            first = false;
        }
    }
    k += snprintf(out + k, n - k, "]");
    return k;
}

static void wifi_event(void *arg, esp_event_base_t base, int32_t id, void *data)
{
    if (base == WIFI_EVENT && id == WIFI_EVENT_STA_START) {
        esp_wifi_connect();
    } else if (base == WIFI_EVENT && id == WIFI_EVENT_STA_DISCONNECTED) {
        s_wifi_up = false;
        esp_wifi_connect();                              // ağ gidip gelirse tekrar dene
    } else if (base == IP_EVENT && id == IP_EVENT_STA_GOT_IP) {
        s_wifi_up = true;
        ESP_LOGI(TAG, "Wi-Fi bagli, sunucu: %s", g_cfg.server);
        display_event("Wi-Fi bagli");
    }
}

static void http_task(void *arg)
{
    http_job_t job;
    char url[128];
    for (;;) {
        if (xQueueReceive(s_queue, &job, portMAX_DELAY) != pdTRUE) continue;
        for (int attempt = 0; attempt < 3; attempt++) {
            if (!s_wifi_up || g_cfg.server[0] == '\0') {
                vTaskDelay(pdMS_TO_TICKS(5000));
                continue;
            }
            snprintf(url, sizeof(url), "%s/api/safety-checks", g_cfg.server);
            esp_http_client_config_t cfg = {
                .url = url,
                .method = HTTP_METHOD_POST,
                .timeout_ms = 4000,
            };
            esp_http_client_handle_t h = esp_http_client_init(&cfg);
            if (!h) break;
            esp_http_client_set_header(h, "Content-Type", "application/json");
            esp_http_client_set_header(h, "X-Device-Id", job.device);
            esp_http_client_set_post_field(h, job.body, (int)strlen(job.body));
            esp_err_t err = esp_http_client_perform(h);
            int status = esp_http_client_get_status_code(h);
            esp_http_client_cleanup(h);
            if (err == ESP_OK && status >= 200 && status < 300) {
                ESP_LOGI(TAG, "Sunucuya iletildi (%d)", status);
                break;
            }
            ESP_LOGW(TAG, "Sunucuya iletilemedi: %s, HTTP %d", esp_err_to_name(err), status);
            vTaskDelay(pdMS_TO_TICKS(3000));
        }
    }
}

void gateway_init(void)
{
    if (s_started || g_cfg.role != ROLE_MERKEZ) return;
    if (g_cfg.wifi_ssid[0] == '\0') {
        ESP_LOGI(TAG, "MERKEZ: Wi-Fi ayarli degil, sadece USB seri cikis (GW satirlari)");
        return;                                          // sonra KUR WIFI gelirse tekrar çağrılır
    }
    s_started = true;
    s_queue = xQueueCreate(16, sizeof(http_job_t));

    esp_netif_init();
    esp_event_loop_create_default();
    esp_netif_create_default_wifi_sta();
    wifi_init_config_t init = WIFI_INIT_CONFIG_DEFAULT();
    if (esp_wifi_init(&init) != ESP_OK) {
        ESP_LOGE(TAG, "Wi-Fi baslatilamadi");
        return;
    }
    esp_event_handler_register(WIFI_EVENT, ESP_EVENT_ANY_ID, wifi_event, NULL);
    esp_event_handler_register(IP_EVENT, IP_EVENT_STA_GOT_IP, wifi_event, NULL);

    wifi_config_t wc = {0};
    snprintf((char *)wc.sta.ssid, sizeof(wc.sta.ssid), "%s", g_cfg.wifi_ssid);
    snprintf((char *)wc.sta.password, sizeof(wc.sta.password), "%s", g_cfg.wifi_pass);
    esp_wifi_set_mode(WIFI_MODE_STA);
    esp_wifi_set_config(WIFI_IF_STA, &wc);
    esp_wifi_start();
    xTaskCreate(http_task, "merkez_http", 6144, NULL, 4, NULL);
    ESP_LOGI(TAG, "MERKEZ: Wi-Fi '%s' agina baglaniyor", g_cfg.wifi_ssid);
}

void gateway_report(const record_t *r, const char *event)
{
    char who[9], tc[8], lat[16], lon[16], name[40], text[120], needs[200];
    person_to_hex(r->person, who);
    tc_to_str(r->tc, tc);
    const geo_t *pos = geo_valid(&r->gps) ? &r->gps : &r->origin_loc;
    geo_part_str(pos->lat, lat, sizeof(lat));
    geo_part_str(pos->lon, lon, sizeof(lon));
    json_escape(r->name, name, sizeof(name));
    json_escape(r->text, text, sizeof(text));
    needs_json(r->needs, needs, sizeof(needs));

    // 1) USB seri: tüm ayrıntı
    printf("GW {\"olay\":\"%s\",\"kisi\":\"%s\",\"durum\":\"%s\",\"surum\":%u,\"tc\":\"%s\","
           "\"lat\":%s,\"lng\":%s,\"gps\":%s,\"dogrulukM\":%u,\"ihtiyac\":%s,\"kisiSayisi\":%u,"
           "\"kat\":%d,\"atlama\":%u,\"otomatik\":%s,\"ad\":\"%s\",\"not\":\"%s\"}\n",
           event, who, status_name(r->status), r->version, tc, lat, lon,
           geo_valid(&r->gps) ? "true" : "false", r->gps_acc * 10u, needs, r->people, r->floor,
           r->hops, r->otomatik ? "true" : "false", name, text);

    // 2) Spring sunucusu (CLAUDE.md: POST /api/safety-checks)
    if (!s_queue) return;
    http_job_t job;
    snprintf(job.device, sizeof(job.device), "mesh-%s", who);
    snprintf(job.body, sizeof(job.body), "{\"status\":\"%s\",\"lat\":%s,\"lng\":%s,\"needs\":%s}",
             r->status == ST_GUVENDE ? "SAFE" : "NEED_HELP", lat, lon, needs);
    if (xQueueSend(s_queue, &job, 0) != pdTRUE) ESP_LOGW(TAG, "Sunucu kuyrugu dolu");
}
