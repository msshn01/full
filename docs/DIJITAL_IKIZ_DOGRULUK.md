# Dijital ikiz: doğruluk ve veri sınırları

Bu sürüm şehir kayıtlarını, hava modelini ve temsili senaryoları birleştiren bir **dijital ikiz prototipidir**. Tam kapsamlı, doğrulanmış fiziksel şehir veya deprem modeli değildir.

## Düzeltilen davranışlar

- Hava bulunamadığında yollar `UNKNOWN`; bu durum normal yol veya akıcı trafik olarak gösterilmez.
- Vatandaş buzlanma ihbarı `ICE_REPORTED` olur. Yetkili panel işareti olan `ICE` ile ayrı gösterilir. Yetkili işaretlemesi de otomatik sensör ölçümü değildir.
- Veritabanı veya şehir modu okunamazsa uç 503 döner. Başarısız sorgu, sıfır ihbar/yardım veya normal şehir durumu üretemez. Panel son başarılı görüntüyü tutarsa güncel olmadığı belirtilir.
- Hava 10 dakikada bir yenilenir. Veri veya alınma zamanı 30 dakikaya ulaştığında kullanılamaz; başarısız yenilemeler eski verinin ömrünü uzatmaz.
- Yağış ve kar toplamı, zaman damgalarıyla seçilmiş **tam altı saatlik** penceredir. Eski/fazladan/gelecek saatler eklenmez. Eksik saat sıfır yağış sayılmaz. API bilinmeyen toplamları `null` döndürür. `observedAt` modelin geçerli olduğu zamanı, `fetchedAt` alınma zamanını belirtir; saha sensörü gözlemi anlamına gelmez.
- Geçmiş kayıt görünümü bugünkü hava veya şehir modunu geçmişe taşımaz. Arşiv yoksa `HISTORY_UNAVAILABLE` / `UNKNOWN` gösterilir. Sonradan güncellenmiş ihbarın eski durumu uydurulmaz; durumu bilinmeyen kayıtlar sayaçta açıkça belirtilir. Diğer ihbar alanlarının değişim geçmişi de tutulmadığından bu görünüm eksiksiz olay yeniden oynatımı değildir.
- Trafik sınıfını rastgele yol kimliği etkisi değiştirmez. Saat/yol/hava/ihbar kuralları hâlâ kalibre edilmemiş varsayımlardır; canlı trafik ölçümü değildir.
- Mahalle puanı **operasyon önceliğidir**; deprem tehlikesi, yapı dayanımı veya olasılık değildir. Mahalle sınırları yaklaşık, nüfuslar temsili dağılımdır. Paylaşılan en yakın alan kapasitesi mahalle puanına katılmaz.

## Deprem ekranı

`modelStatus = ILLUSTRATIVE_UNVALIDATED`. Eski Bakun–Wentworth atfı, kullanılan ifadeyi desteklemediği için kaldırıldı. 1992 olayına uydurulmuş +1 katsayısı da kaldırıldı. Bu düzeltmeler modeli bilimsel olarak doğrulamış **olmaz**.

Hasar payları, kişi sayıları ve yol inceleme sıraları yalnızca arayüz/iş akışı denemesi için temsili varsayımlardır. 1992 seçeneği yaklaşık girdi örneğidir; geçmiş depremin yeniden üretimi veya doğrulama testi değildir. Düşük çıktı, gerçek hasarın yokluğunu veya yolun açık olduğunu göstermez.

Toplanma alanı geçici barınma tesisi değildir. `shelterCapacity` ve `shelterGap` bilinmediği için `null`; kayıtlı toplanma kapasitesi `knownAssemblyCapacity` olarak ayrıdır. Alanlara yük dağıtımı kuş uçuşu en yakın alan denemesidir; yol ağı, gerçek tahliye veya doğrulanmış kişi dağılımı modeli değildir.

## Sonraki aşama: deprem etki raporu (henüz uygulanmadı)

Kullanıcının önerdiği rapor; senaryo girdilerini, kullanılan veriyi, varsayımları, olası etkileri ve eksik verileri ayrı sunmalı. “M5 deprem” tek başına belirli bir bina veya yol sonucunu çıkarmak için yeterli değildir. Yerel sarsıntı/zemin modeli, bina envanteri, yol geometrisi/kapasitesi, talep ve tesis envanteri gerekir; sonuçlar uygun uzmanlıkla doğrulanmalıdır.

Çevre görüntüsü veya harita verisi tek başına “bu bina dayanıklı/dayanıksız” sonucu üretmemeli. Doğrulanmış mühendislik değerlendirmesi bulunmayan bina **değerlendirilmedi / veri eksik** olarak kalmalı. İlk yararlı kapsam, kaynakları belli bir senaryo raporu ve yol/tesis erişimindeki inceleme ihtiyaçlarını göstermektir.

## Kaynaklar

- [Digital Twin Consortium: tanım](https://www.digitaltwinconsortium.org/initiatives/the-definition-of-a-digital-twin/)
- [Open-Meteo: değişkenler ve saatlik veri](https://open-meteo.com/en/docs) — yağış önceki saatin toplamıdır; 0 cm toprak sıcaklığı yol sensörü değildir.
- [Bakun ve Wentworth (1997), özgün makale](https://usuarios.geofisica.unam.mx/cruz/Sismociones_Libres/Biblio_Sismocion/Bakun_and_Wentworth_BSSA_1997.pdf) — kaldırılan atfın kontrol edildiği kaynak; mevcut temsili modelin dayanağı değildir.
- [AFAD: toplanma alanına erişim](https://agri.afad.gov.tr/toplanma-alanina-erisim) — toplanma alanı ile geçici barınma alanı ayrımı.
