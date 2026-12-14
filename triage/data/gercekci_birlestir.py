"""data/gercekci/<KATEGORI>.txt dosyalarını data/gercekci_train.csv dosyasında birleştirir (sahibi: İzzet).

KAYNAK (hackathon kuralı): Cümleler SENTETİKTİR, Claude (Anthropic) ile tek tek yazılmıştır.
Şikayetvar'daki gerçek şikayetlerin yalnızca üslubu örnek alınmıştır (başlık + anlatım + talep,
tarih/saat/sokak bilgisi, yazım hataları). Gerçek şikayet metni içermez.

Her satır bir örnektir. {m} yerine rastgele mahalle adı gelir: model mahalleyi kategoriyle eşleştirmesin.
Test setlerindeki bir mesaja çok benzeyen satırlar eğitime alınmaz (ölçüm şişmesin).

Çalıştır (triage/ klasöründen):  python -m data.gercekci_birlestir
"""
import csv
import random
from pathlib import Path

from sklearn.feature_extraction.text import TfidfVectorizer

from model.kategoriler import KATEGORI_ADLARI

ROOT = Path(__file__).resolve().parent
CIKTI = ROOT / "gercekci_train.csv"
TEST = [ROOT / "eval.csv", ROOT / "test.csv"]
EN_AZ = 100
BENZERLIK_SINIRI = 0.6

MAHALLELER = [
    "Munzur", "Çukurkuyu", "Yalnızbağ", "Barbaros", "Akşemsettin", "Hocabey", "İzzetpaşa", "Kavakyolu",
    "Ulalar", "Demirkent", "Cumhuriyet", "Yunus Emre", "Fatih", "Bahçelievler", "Ergenekon", "Karaağaç",
    "Halitpaşa", "Mimar Sinan", "İnönü", "Atatürk", "Kızılay", "Terzibaba", "Mengüceli",
]


def main():
    rnd = random.Random(42)
    satirlar, gorulen = [], set()
    for kat in KATEGORI_ADLARI:
        # GUVENLIK.txt + varsa GUVENLIK_ek.txt
        dosyalar = [d for d in (ROOT / "gercekci" / f"{kat}.txt", ROOT / "gercekci" / f"{kat}_ek.txt") if d.exists()]
        for s in (s for d in dosyalar for s in d.read_text(encoding="utf-8").splitlines()):
            s = s.strip()
            if s and s.lower() not in gorulen:
                gorulen.add(s.lower())
                satirlar.append((s.replace("{m}", rnd.choice(MAHALLELER)), kat))

    test = []
    for yol in TEST:
        if yol.exists():
            with yol.open(encoding="utf-8", newline="") as f:
                test += [r["text"] for r in csv.DictReader(f)]
    if test:
        v = TfidfVectorizer(analyzer="char_wb", ngram_range=(3, 5)).fit([t for t, _ in satirlar] + test)
        benzer = (v.transform([t for t, _ in satirlar]) @ v.transform(test).T).toarray()
        for (t, k), b in zip(satirlar, benzer):
            if b.max() >= BENZERLIK_SINIRI:
                print(f"Teste çok benziyor, çıkarıldı ({b.max():.2f}) [{k}] {t}  ~  {test[b.argmax()]}")
        satirlar = [s for s, b in zip(satirlar, benzer) if b.max() < BENZERLIK_SINIRI]

    with CIKTI.open("w", encoding="utf-8", newline="") as f:
        csv.writer(f, lineterminator="\n").writerows([("text", "category"), *satirlar])

    for kat in KATEGORI_ADLARI:
        n = sum(k == kat for _, k in satirlar)
        print(f"{kat:16} {n}{'' if n >= EN_AZ else '  <-- EKSİK'}")
    print(f"Toplam {len(satirlar)} örnek -> {CIKTI.name}")


if __name__ == "__main__":
    main()
