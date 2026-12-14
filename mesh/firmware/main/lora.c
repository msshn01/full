/* lora.c — SX1278 LoRa radyo sürücüsü (SPI ile doğrudan yazmaç erişimi)
 *
 * Sadece dört iş yapar: başlat, paket gönder, sürekli dinle, gelen paketi oku.
 * Ağ mantığının tamamı mesh.c'de.
 */
#include "app.h"
#include "driver/spi_master.h"
#include "driver/gpio.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "esp_attr.h"

static const char *TAG = "lora";

// SX1278 yazmaçları (veri sayfası, LoRa modu)
#define REG_FIFO                 0x00
#define REG_OP_MODE              0x01
#define REG_FRF_MSB              0x06
#define REG_FRF_MID              0x07
#define REG_FRF_LSB              0x08
#define REG_PA_CONFIG            0x09
#define REG_FIFO_ADDR_PTR        0x0D
#define REG_FIFO_TX_BASE_ADDR    0x0E
#define REG_FIFO_RX_BASE_ADDR    0x0F
#define REG_FIFO_RX_CURRENT_ADDR 0x10
#define REG_IRQ_FLAGS            0x12
#define REG_RX_NB_BYTES          0x13
#define REG_MODEM_STAT           0x18
#define REG_PKT_SNR_VALUE        0x19
#define REG_PKT_RSSI_VALUE       0x1A
#define REG_MODEM_CONFIG_1       0x1D
#define REG_MODEM_CONFIG_2       0x1E
#define REG_PAYLOAD_LENGTH       0x22
#define REG_MODEM_CONFIG_3       0x26
#define REG_VERSION              0x42

#define MODE_SLEEP          0x80    // en üst bit 1 = LoRa modu
#define MODE_STANDBY        0x81
#define MODE_TX             0x83
#define MODE_RX_CONTINUOUS  0x85

#define IRQ_TX_DONE            0x08
#define IRQ_PAYLOAD_CRC_ERROR  0x20
#define IRQ_RX_DONE            0x40

#define MODEM_STAT_BUSY     0x0B    // sinyal algılandı / kilitlendi / başlık alındı
#define SX1278_VERSION      0x12
#define RSSI_OFFSET_LF      (-164)  // 433 MHz portu için

static spi_device_handle_t s_spi;

static void wr(uint8_t reg, uint8_t value)
{
    spi_transaction_t t = {
        .flags = SPI_TRANS_USE_TXDATA,
        .length = 16,
        .tx_data = { reg | 0x80, value },      // en üst bit 1: yaz
    };
    spi_device_polling_transmit(s_spi, &t);
}

static uint8_t rd(uint8_t reg)
{
    spi_transaction_t t = {
        .flags = SPI_TRANS_USE_TXDATA | SPI_TRANS_USE_RXDATA,
        .length = 16,
        .tx_data = { reg & 0x7F, 0x00 },       // en üst bit 0: oku
    };
    spi_device_polling_transmit(s_spi, &t);
    return t.rx_data[1];
}

static void wr_fifo(const uint8_t *data, int len)
{
    static WORD_ALIGNED_ATTR uint8_t buf[257];  // DMA için kalıcı ve hizalı
    buf[0] = REG_FIFO | 0x80;
    memcpy(&buf[1], data, len);
    spi_transaction_t t = {
        .length = (size_t)(len + 1) * 8,
        .tx_buffer = buf,
    };
    spi_device_polling_transmit(s_spi, &t);
}

bool lora_init(void)
{
    spi_bus_config_t bus = {
        .mosi_io_num = LORA_PIN_MOSI,
        .miso_io_num = LORA_PIN_MISO,
        .sclk_io_num = LORA_PIN_SCK,
        .quadwp_io_num = -1,
        .quadhd_io_num = -1,
    };
    if (spi_bus_initialize(SPI2_HOST, &bus, SPI_DMA_CH_AUTO) != ESP_OK) return false;

    spi_device_interface_config_t dev = {
        .clock_speed_hz = 1000000,
        .mode = 0,
        .spics_io_num = LORA_PIN_CS,
        .queue_size = 1,
    };
    if (spi_bus_add_device(SPI2_HOST, &dev, &s_spi) != ESP_OK) return false;

    // çipi sıfırla
    gpio_reset_pin(LORA_PIN_RST);
    gpio_set_direction(LORA_PIN_RST, GPIO_MODE_OUTPUT);
    gpio_set_level(LORA_PIN_RST, 0);
    vTaskDelay(pdMS_TO_TICKS(10));
    gpio_set_level(LORA_PIN_RST, 1);
    vTaskDelay(pdMS_TO_TICKS(10));

    uint8_t ver = rd(REG_VERSION);
    if (ver != SX1278_VERSION) {
        ESP_LOGE(TAG, "SX1278 cevap vermiyor (version=0x%02X). Pinleri kontrol et.", ver);
        return false;
    }

    wr(REG_OP_MODE, MODE_SLEEP);                    // LoRa modu sadece uykudayken açılır
    vTaskDelay(pdMS_TO_TICKS(10));
    wr(REG_FRF_MSB, (LORA_FRF >> 16) & 0xFF);
    wr(REG_FRF_MID, (LORA_FRF >> 8) & 0xFF);
    wr(REG_FRF_LSB, LORA_FRF & 0xFF);
    wr(REG_PA_CONFIG, LORA_PA_CONFIG);
    wr(REG_MODEM_CONFIG_1, 0x72);                   // BW 125 kHz, CR 4/5, açık başlık
    wr(REG_MODEM_CONFIG_2, (LORA_SF << 4) | 0x04);  // SF, CRC açık
    // otomatik kazanç; SF11-12'de "düşük veri hızı iyileştirmesi" şart
    wr(REG_MODEM_CONFIG_3, 0x04 | (LORA_SF >= 11 ? 0x08 : 0x00));
    wr(REG_FIFO_TX_BASE_ADDR, 0x00);
    wr(REG_FIFO_RX_BASE_ADDR, 0x00);
    wr(REG_OP_MODE, MODE_STANDBY);
    ESP_LOGI(TAG, "Radyo hazir: 433.5 MHz, SF%d, BW125", LORA_SF);
    return true;
}

// Paketi gönderir, gönderim bitene kadar bekler. Döner: havada kalma süresi (ms).
int lora_send(const uint8_t *data, int len)
{
    wr(REG_OP_MODE, MODE_STANDBY);
    wr(REG_FIFO_ADDR_PTR, 0x00);
    wr_fifo(data, len);
    wr(REG_PAYLOAD_LENGTH, (uint8_t)len);
    wr(REG_IRQ_FLAGS, 0xFF);
    int64_t start = now_ms();
    wr(REG_OP_MODE, MODE_TX);
    while ((rd(REG_IRQ_FLAGS) & IRQ_TX_DONE) == 0) {
        if (now_ms() - start > 3000) {
            ESP_LOGW(TAG, "Gonderim zaman asimi");
            break;
        }
        vTaskDelay(1);
    }
    int airtime = (int)(now_ms() - start);
    wr(REG_IRQ_FLAGS, 0xFF);
    return airtime;
}

void lora_start_receive(void)
{
    wr(REG_FIFO_ADDR_PTR, 0x00);
    wr(REG_IRQ_FLAGS, 0xFF);
    wr(REG_OP_MODE, MODE_RX_CONTINUOUS);
}

// Kanal dolu mu? (başka bir kart şu an yayın yapıyor mu) — dinle-sonra-konuş için
bool lora_channel_busy(void)
{
    return (rd(REG_MODEM_STAT) & MODEM_STAT_BUSY) != 0;
}

// Döner: paket uzunluğu, paket yoksa 0, bozuk paketse -1
int lora_receive(uint8_t *data, int max_len, int *rssi, float *snr)
{
    uint8_t flags = rd(REG_IRQ_FLAGS);
    if ((flags & IRQ_RX_DONE) == 0) return 0;
    wr(REG_IRQ_FLAGS, 0xFF);
    if (flags & IRQ_PAYLOAD_CRC_ERROR) return -1;

    int len = rd(REG_RX_NB_BYTES);
    if (len > max_len) len = max_len;
    wr(REG_FIFO_ADDR_PTR, rd(REG_FIFO_RX_CURRENT_ADDR));
    for (int i = 0; i < len; i++) {
        data[i] = rd(REG_FIFO);
    }
    *rssi = RSSI_OFFSET_LF + rd(REG_PKT_RSSI_VALUE);
    *snr = (int8_t)rd(REG_PKT_SNR_VALUE) / 4.0f;
    return len;
}
