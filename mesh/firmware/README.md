# Acil Durum LoRa Mesh — kart yazılımı

LILYGO T3 V1.6.1 (ESP32 + SX1278 433 MHz + OLED). Üç karta da aynı yazılım yüklenir.
Protokolün tamamı ve telefon komutları: [`main/protocol.h`](main/protocol.h). Arayüzü yazan kişi sadece bu dosyayı okusa yeter.

## Derle ve yükle

```bash
cd mesh/firmware
. ~/.espressif/tools/activate_idf_v6.1.sh
idf.py build
idf.py -p /dev/cu.usbserial-XXXX flash monitor     # port: ls /dev/cu.*
```

## Kurulum (her kart için bir kez, telefondan)

Telefonda **nRF Connect** uygulamasını aç, karta bağlan (adı `ACIL-XXXX`), "Nordic UART" servisinde
TX bildirimlerini aç ve RX'e aşağıdaki satırları yaz:

```
YETKILI 2026
KUR ROL BINA                      (KURTARICI / TOPLANMA / MERKEZ)
KUR AD ACIL-FATIH-12
KUR KONUM 39.74000,39.49000
KUR MERKEZ 39.76000,39.49000
```

## Masa testi (3 kart: A bina → B bina → C merkez)

Kartlar yan yanayken de çok atlamalı çalışsın diye konumları bir çizgiye koy ve A ile C birbirini duymasın:

| Kart | ROL | KONUM | DEMO |
|---|---|---|---|
| A | BINA | 39.74000,39.49000 | `KUR DEMO <C'nin kart kimliği>` |
| B | BINA | 39.74600,39.49000 | – |
| C | MERKEZ | 39.75200,39.49000 | `KUR DEMO <A'nın kart kimliği>` |

Kart kimliği `BILGI` komutunun cevabında (`INFO <KART> ...`) yazar.

Senaryo:
1. A'ya bağlan: `HELLO 4AC93586 Musa`
2. `SOS YARDIM 482915 - - 0 0001 2 3 - enkaz altindayim`
   → A'nın ekranında SOS, B aktarır, C'nin seri çıktısında `GW {...}` satırı, telefonda `MERKEZ_ALDI`.
3. C'ye başka telefonla bağlan: `KURTARICI`, `LISTE` → kayıt görünür. `ALDIM 4AC93586` → A'daki telefona `DURUM_DEGISTI ... EKIP_YOLDA`.
4. A'da: `GUVENDE` (kapatma özeti vermediysen sır gerekmez) → herkeste GÜVENDE.
5. Yakınını ara (konum dönmez): `ARA 482915` → `SONUC 482915 IYI ...`

Sohbet: B'ye ikinci telefonla `HELLO 11223344 Ali` de, A'dan
`SEND 11223344 <B'nin kart kimliği> 39.74600,39.49000 0 merhaba` gönder.

BOOT butonuna 2 sn basmak ağı ACİL moda alır (deprem anı canlandırması).

## Bilinen sınırlar

- Kartın gerçek saati yok: kart yeniden başlayınca "kaç dk önce" bilgisi sıfırlanır (mesajın asıl zamanı telefonun saatiyle pakette taşınır).
- LED pini (GPIO 25) ve BOOT butonu (GPIO 0) T3 V1.6.1'e göre; farklı kartta `config.h`'den değiştir.
- PIN tüm kartlarda aynı olmalı; fabrika değeri `2026`, sahada `KUR PIN` ile değiştirilmeli.

Kaynak: protokol, Musa'nın "LoRa Mesh" bitirme projesinde tasarlanıp simüle edilen yönlü yayılım
ve kişi adresli iletim fikirlerine dayanır; kod bu proje için sıfırdan yazıldı (Claude ile).
