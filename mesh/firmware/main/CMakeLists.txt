idf_component_register(
    SRCS "main.c" "util.c" "sha256.c" "lora.c" "mesh.c" "emergency.c"
         "phone.c" "display.c" "gateway.c"
    INCLUDE_DIRS "."
    PRIV_REQUIRES esp_driver_spi esp_driver_i2c esp_driver_gpio esp_timer nvs_flash bt
                  esp_wifi esp_netif esp_event esp_http_client
)
# Metinleri bilerek sabit boyutlu alanlara kısaltıyoruz (ekran satırı, paket alanları)
target_compile_options(${COMPONENT_LIB} PRIVATE -Wno-format-truncation)
