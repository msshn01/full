# Yerel acil mesaj modeli seçimi

`python -m model.compare_local_llms <model-adı>` komutuyla aynı 12 Türkçe örnek,
aynı istem ve aynı JSON şeması üzerinden Ollama 0.40.22 ile değerlendirildi.
Bilgisayar 16 GB RAM ve CPU çalıştırması kullanıyordu. Ölçüm 14 Aralık 2026'da yapıldı.

| Model | Ana kategori | Aktif acil olay | Kaçırılan acil olay | Gereksiz acil alarm | Toplam süre |
|---|---:|---:|---:|---:|---:|
| Önceki yerel 3B model | 6/12 | 6/12 | 0/6 | 6/6 | 89,7 sn |
| Gemma 3 4B | 8/12 | 8/12 | 0/6 | 4/6 | 259,4 sn |

Gemma 3 4B, özellikle enkaz ve elektrik tehlikesinin kategorisini daha iyi seçtiği için
acil yolun varsayılanı yapıldı. Üretim akışına benchmark sonrasında varsayımsal sorular
ve açıkça kapanmış olaylar için kontroller eklendi; tablodaki sayılar bu kontrolleri içermez.

Bu test yalnızca küçük bir duman testidir. Örnekler ekip tarafından yazıldı; gerçek afet
mesajlarında başarı, gecikme ve yüksek hacimde davranış bu sayılardan çıkarılamaz.
Gerçek kullanımdan önce bağımsız, insan etiketli Türkçe mesajlarla özellikle hayati
tehlike kaçırma oranı ölçülmelidir.
