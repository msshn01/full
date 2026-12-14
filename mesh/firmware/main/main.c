/* main.c — açılış, ayarlar ve ana döngü
 *
 *  Üç karta da AYNI yazılım yüklenir. İlk açılışta kart BINA rolündedir ve konumu yoktur.
 *  Kurulum (telefondan, nRF Connect ile de olur):
 *      YETKILI 2026
 *      KUR ROL BINA            (veya KURTARICI / TOPLANMA / MERKEZ)
 *      KUR AD ACIL-FATIH-12
 *      KUR KONUM 39.74713,39.49048
 *      KUR MERKEZ 39.75000,39.50000
 *
 *  Ana döngü (10 ms'de bir):  LoRa'dan paket var mı → Bluetooth olayları → gönderim
 *  kuyruğu ve tekrar denemeler → acil durum işleri → BOOT butonu → ekran (1 sn'de bir)
 */
#include "app.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "driver/gpio.h"
#include "nvs_flash.h"
#include "nvs.h"
#include "esp_mac.h"

static const char *TAG = "main";

settings_t g_cfg;

// ===================================================================== ayarlar (kalıcı bellek)

static void settings_defaults(void)
{
    memset(&g_cfg, 0, sizeof(g_cfg));
    g_cfg.role = ROLE_BINA;
    g_cfg.mode = MODE_NORMAL;
    snprintf(g_cfg.name, sizeof(g_cfg.name), "ACIL-%02X%02X", g_my_card[4], g_my_card[5]);
    snprintf(g_cfg.pin, sizeof(g_cfg.pin), "%s", DEFAULT_ADMIN_PIN);
}

static void settings_load(void)
{
    nvs_handle_t h;
    bool ok = false;
    if (nvs_open("acil", NVS_READONLY, &h) == ESP_OK) {
        size_t len = sizeof(g_cfg);
        ok = nvs_get_blob(h, "cfg", &g_cfg, &len) == ESP_OK && len == sizeof(g_cfg);
        nvs_close(h);
    }
    if (!ok) {
        settings_defaults();
        settings_save();
    }
    g_cfg.name[sizeof(g_cfg.name) - 1] = '\0';
    g_cfg.pin[sizeof(g_cfg.pin) - 1] = '\0';
}

void settings_save(void)
{
    nvs_handle_t h;
    if (nvs_open("acil", NVS_READWRITE, &h) != ESP_OK) return;
    nvs_set_blob(h, "cfg", &g_cfg, sizeof(g_cfg));
    nvs_commit(h);
    nvs_close(h);
}

const geo_t *merkez_loc(void)
{
    return g_cfg.role == ROLE_MERKEZ ? &g_cfg.loc : &g_cfg.merkez;
}

// Yönetici imzası: anahtar = SHA-256("ACILMESH-PIN:" + PIN), imza = HMAC ilk 8 bayt.
// PIN tüm kartlarda aynı olduğu için her kart diğerinin imzasını doğrulayabilir.
void admin_mac(const void *msg, size_t len, uint8_t out[8])
{
    char seed[40];
    int n = snprintf(seed, sizeof(seed), "ACILMESH-PIN:%s", g_cfg.pin);
    uint8_t key[32], full[32];
    mesh_sha256(seed, (size_t)n, key);
    mesh_hmac_sha256(key, sizeof(key), msg, len, full);
    memcpy(out, full, 8);
}

// ===================================================================== yardımcılar

static void self_test(void)
{
    // SHA-256("abc") = ba7816bf... (telefonla aynı hesabı yaptığımızdan emin olalım)
    static const uint8_t expect[4] = { 0xba, 0x78, 0x16, 0xbf };
    uint8_t h[32];
    mesh_sha256("abc", 3, h);
    if (memcmp(h, expect, 4) != 0) ESP_LOGE(TAG, "SHA-256 oz-testi BASARISIZ");
    else ESP_LOGI(TAG, "SHA-256 oz-testi tamam");
}

static void button_poll(void)
{
    static int64_t down_since;
    static bool fired;
    if (gpio_get_level(BOOT_BUTTON_GPIO) == 0) {
        if (down_since == 0) down_since = now_ms();
        else if (!fired && now_ms() - down_since >= BOOT_LONG_PRESS_MS) {
            fired = true;
            ESP_LOGW(TAG, "BOOT butonu: ACIL mod");
            emergency_boot_button();
        }
    } else {
        down_since = 0;
        fired = false;
    }
}

// ===================================================================== giriş

void app_main(void)
{
    esp_err_t err = nvs_flash_init();
    if (err == ESP_ERR_NVS_NO_FREE_PAGES || err == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        nvs_flash_erase();
        nvs_flash_init();
    }
    esp_read_mac(g_my_card, ESP_MAC_WIFI_STA);
    g_my_tag = card_tag(g_my_card);
    settings_load();
    self_test();

    gpio_config_t btn = {
        .pin_bit_mask = 1ULL << BOOT_BUTTON_GPIO,
        .mode = GPIO_MODE_INPUT,
        .pull_up_en = GPIO_PULLUP_ENABLE,
    };
    gpio_config(&btn);

    display_init();
    display_event("Basliyor...");
    display_refresh();

    if (!lora_init()) {
        display_fatal("RADYO HATASI", "SX1278 yok");
        while (1) vTaskDelay(pdMS_TO_TICKS(1000));
    }

    mesh_init();
    emergency_init();
    phone_init();
    gateway_init();
    lora_start_receive();

    char card[13], loc[24];
    card_to_hex(g_my_card, card);
    geo_to_str(&g_cfg.loc, loc, sizeof(loc));
    ESP_LOGI(TAG, "Kart %s | %s | rol %s | mod %s | konum %s", card, g_cfg.name, role_name(g_cfg.role),
             emergency_is_acil() ? "ACIL" : "NORMAL", loc);
    display_event("Hazir");

    uint8_t buf[256];
    int64_t last_display = 0;
    while (1) {
        int rssi;
        float snr;
        int n = lora_receive(buf, sizeof(buf), &rssi, &snr);
        if (n > 0) mesh_on_lora(buf, n, rssi);
        else if (n < 0) ESP_LOGW(TAG, "Bozuk paket (CRC)");

        phone_poll();
        mesh_tick();
        emergency_tick();
        button_poll();

        if (now_ms() - last_display >= 1000) {
            last_display = now_ms();
            display_refresh();
        }
        vTaskDelay(pdMS_TO_TICKS(10));
    }
}
