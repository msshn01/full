# Triyaj eğitim verisi

| Dosya | İçerik | Satır |
|---|---|---|
| `train.csv` | İzzet'in verisi (`text,category`). `model/train.py` bu dosyayı okur. | — |
| `synthetic_train.csv` | Sentetik veri. `generate_synthetic.py` üretir. `train.csv` ile birleştirilebilir. | 1710 (19 kategori × 90) |
| `gercekci/*.txt` | Gerçek şikayet **üslubunda** tek tek yazılmış sentetik mesajlar. Her satır bir örnek, `{m}` yerine mahalle adı gelir. | 2473 (kategori başına 100-202) |
| `gercekci_train.csv` | Yukarıdakilerin birleşimi. `python -m data.gercekci_birlestir` üretir. Elle düzenlenmez. | 2473 |
| `eval.csv` | **Elle yazılmış** değerlendirme seti. Şablonlardan bağımsız cümleler. | 90 (kategori başına 5) |
| `generate_synthetic.py` | Sentetik veri üretici (sabit tohum, tekrar üretilebilir) | — |

## Notlar (İzzet için)

- **Kategoriler:** `synthetic_train.csv` ve `eval.csv`, `model/kategoriler.py` içindeki 19 kategoriyi kapsar. `CEVRE_DUZENI` (kaldırım işgali, seyyar satıcı, izinsiz tabela, hurda araç) sonradan eklendi.
- **`eval.csv` ve `test.csv`:** İkisi de elle yazılmış ve modelin görmediği cümleler. İstersen `eval.csv` satırlarını `test.csv`'ye ekle. Ama eğitim verisine **koyma**, yoksa ölçüm şişer.

## Kaynak (hackathon kuralı: açıkça belirtilir)

- **Veri sentetiktir.** Uygun lisanslı, etiketli Türkçe **belediye** ihbar veri seti bulunamadı.
  - İncelenen en yakın aday: [nanelimon/complaint-classification-dataset](https://huggingface.co/datasets/nanelimon/complaint-classification-dataset) (Apache-2.0). Bu set Trendyol ve Şikayetvar'daki **e-ticaret** şikayetlerinden oluşuyor. Kategorileri bizimkilerle örtüşmediği için kullanılmadı.
- Cümle çekirdekleri, ekler, mahalle adları ve `eval.csv`, **Claude (Anthropic)** yardımıyla elle yazıldı.
- `gercekci/` altındaki mesajları **Claude (Anthropic)** tek tek yazdı. Şikayetvar'daki şikayetlerin yalnızca üslubu örnek alındı, metinler kopyalanmadı.
- Gerçek vatandaş ihbarı ya da kişisel veri **içermez**.

## Nasıl üretiliyor

- Her kategori için 11-15 elle yazılmış "çekirdek" cümle var.
- Bu cümlelere rastgele şunlar eklenir:
  - **Önek:** mahalle ya da sokak adı, "Sayın yetkililer," gibi.
  - **Sonek:** "günlerdir böyle.", "lütfen ilgilenin." gibi.
- Gerçek yazıma benzesin diye hafif gürültü eklenir:
  - Örneklerin %15'inde Türkçe karakter yok.
  - %10'u tamamı büyük harf.
- Tekrar eden cümleler atılır.

```powershell
cd triage; python data/generate_synthetic.py
```

**Kullanmak için:** `synthetic_train.csv` satırlarını (başlık hariç) `train.csv`'ye ekle, sonra `python -m model.train` çalıştır. Ya da `model/train.py` iki dosyayı da okuyacak şekilde değiştirilebilir.

## Dürüst doğruluk ölçümü

Sentetik verinin rastgele %20'lik test bölümü aynı çekirdeklerden türediği için doğruluğu **şişirir**. Jüriye gösterilecek sayı `eval.csv` üzerinden ölçülmeli.

**İlk ölçüm:** Yalnızca sentetik veriyle eğitilip `eval.csv` üzerinde ölçüldü: **%81** (73/90). Kurulum: TF-IDF char n-gram + LogisticRegression, 18 kategori, mod filtresi yok.

**Hataların bir kısmı mod karışmasından geliyor.** Örnekler:
- "suyumuz yok" → `SU_GIDA` tahmin edildi
- "çadır alev aldı" → `BARINMA` tahmin edildi

Servis sınıflandırmayı moda göre kısıtlarsa (normal moddaysa yalnızca normal kategoriler) bu hatalar düşer.

**Güncel model** (`model/hibrit.py`): harf/kelime modeli + `intfloat/multilingual-e5-base` cümle vektörleri (MIT lisanslı hazır dil modeli; üstündeki sınıflandırıcıyı biz eğittik).

| Ölçüm (mod filtresi açık) | İlk model | Güncel |
|---|---|---|
| Gerçekçi mesajlar, 5 katlı çapraz doğrulama | %83,3 (1817 mesaj) | **%90,3** (2473 mesaj) |
| Aynı ölçüm, güven ≥ 0,6 olan mesajlar (%68'i) | — | **%97,6** |
| `eval.csv` (90 mesaj) | %86,7 | %96,7 |
| Gerçek Şikayetvar şikayetleri (36, repoda yok) | %63,9 | %77,8 |

- 15 kategori %90 ve üzerinde. Altında kalanlar: `GUVENLIK` %83, `CEVRE_DUZENI` %86, `ALTYAPI_YOL` %87, `COP_CEVRE` %87.
- Güven 0,6'nın altındaysa Spring kararı Gemini'ye bırakır. Kategori bazlı sayılar `model/rapor.txt` içinde.
- Çapraz doğrulama da sentetik mesajlarda yapılır. Gerçek kullanımda sonuç daha düşük olabilir: 36 gerçek şikayette %77,8.
- `eval.csv` iyimser olabilir: gerçekçi veriyi yazan Claude bu seti daha önce görmüştü.
- 36 gerçek şikayetin etiketlerini Claude verdi, ekip kontrol etmeli.

**İyileştirme fikirleri:**
- Zayıf kategorilere (`GUVENLIK`, `DIGER`) daha çok çekirdek cümle eklemek.
- Türkçe BERT (P2).

## `sinav_oncelik.csv` (kategori + aciliyet sınavı)

77 mesaj, yapay zekâ (Claude) ile yazıldı, **eğitimde kullanılmaz**. `beklenen`: T = tehlikeli (aciliyet 4-5 olmalı), S = sıradan (1-3 olmalı). Tehlike kuralları A grubuna bakılarak yazıldı, B grubu yalnızca sonunda ölçüldü. Mesajları ve kuralları aynı kaynak yazdığı için sonuç, gerçek hayattaki başarıdan iyimser olabilir.
