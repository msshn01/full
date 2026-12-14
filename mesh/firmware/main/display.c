/* display.c — kartın OLED ekranı (128x64, satır başı 21 karakter)
 *
 *   ACIL-FATIH-12   BINA      ← ad + rol
 *   !! ACIL MOD !!  tel:2     ← mod + bağlı telefon
 *   SOS:3 kayit:12 gor:5      ← aktif yardım, toplam kayıt, yakında görülen
 *   hava %1.2 kuyruk 0        ← son 1 saatte yayın süresi (sınır %10)
 *   <son olay>                ← ör. "SOS 4AC93586 YARDIM"
 *
 * Jüri telefona bakmadan kartın ne yaptığını buradan görebilir.
 */
#include "app.h"
#include "driver/i2c_master.h"
#include "ssd1306.h"

static ssd1306_handle_t s_oled;
static bool s_ok;
static char s_event[22] = "";

void display_init(void)
{
    i2c_master_bus_config_t bus_cfg = {
        .i2c_port = I2C_NUM_0,
        .sda_io_num = OLED_PIN_SDA,
        .scl_io_num = OLED_PIN_SCL,
        .clk_source = I2C_CLK_SRC_DEFAULT,
        .glitch_ignore_cnt = 7,
        .flags.enable_internal_pullup = true,
    };
    i2c_master_bus_handle_t bus;
    if (i2c_new_master_bus(&bus_cfg, &bus) != ESP_OK) return;

    ssd1306_config_t cfg = {
        .bus = SSD1306_I2C,
        .width = 128,
        .height = 64,
        .iface.i2c = {
            .port = I2C_NUM_0,
            .addr = OLED_I2C_ADDR,
            .rst_gpio = -1,
        },
    };
    s_ok = ssd1306_new_i2c(&cfg, &s_oled) == ESP_OK;
    if (!s_ok) ESP_LOGW("ekran", "OLED bulunamadi, ekransiz devam");
}

void display_event(const char *fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(s_event, sizeof(s_event), fmt, ap);
    va_end(ap);
}

static void draw(const char *l0, const char *l1, const char *l2, const char *l3, const char *l4)
{
    if (!s_ok) return;
    ssd1306_clear(s_oled);
    ssd1306_draw_text(s_oled, 0, 0, l0, true);
    ssd1306_draw_text(s_oled, 0, 14, l1, true);
    ssd1306_draw_text(s_oled, 0, 26, l2, true);
    ssd1306_draw_text(s_oled, 0, 38, l3, true);
    ssd1306_draw_text(s_oled, 0, 52, l4, true);
    ssd1306_display(s_oled);
}

void display_fatal(const char *l1, const char *l2)
{
    draw("HATA", l1, l2, "", "");
}

void display_refresh(void)
{
    static const char *const ROLE_SHORT[ROLE_COUNT] = { "BINA", "KURT", "TOPL", "MRKZ" };
    char l0[22], l1[22], l2[22], l3[22];
    snprintf(l0, sizeof(l0), "%-15.15s %s", g_cfg.name, g_cfg.role < ROLE_COUNT ? ROLE_SHORT[g_cfg.role] : "?");
    snprintf(l1, sizeof(l1), "%s tel:%d", emergency_is_acil() ? "!! ACIL MOD !!" : "Mod: normal   ",
             phone_count());
    snprintf(l2, sizeof(l2), "SOS:%d kayit:%d gor:%d", emergency_active_count(), emergency_record_count(),
             emergency_presence_count());
    if (!geo_valid(&g_cfg.loc)) {
        snprintf(l3, sizeof(l3), "KONUM AYARLANMADI!");
    } else {
        int duty10 = (int)(mesh_duty_percent() * 10.0f);
        snprintf(l3, sizeof(l3), "hava %%%d.%d kuyruk %d", duty10 / 10, duty10 % 10, mesh_queue_len());
    }
    draw(l0, l1, l2, l3, s_event);
}
