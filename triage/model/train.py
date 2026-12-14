"""Eğitim betiği (sahibi: İzzet).

Veri:
    data/train.csv  ->  text,category   (sentetik, Gemini ile üretildi)
    data/test.csv   ->  text,category   (ekibin ELLE yazdığı, modelin hiç görmediği mesajlar)
Çıktı:
    model/triage_model.joblib   (app/main.py açılışta otomatik yükler)
    model/rapor.txt             (doğruluk raporu: sunumda kullanılacak)

Çalıştır (triage/ klasöründen):  python -m model.train
"""

import csv
from pathlib import Path

import joblib
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, classification_report, confusion_matrix
from sklearn.model_selection import train_test_split
from sklearn.pipeline import make_pipeline

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "train.csv"
TEST = ROOT / "data" / "test.csv"
OUT = ROOT / "model" / "triage_model.joblib"
RAPOR = ROOT / "model" / "rapor.txt"


def oku(yol):
    with yol.open(encoding="utf-8", newline="") as f:
        rows = [r for r in csv.DictReader(f) if r.get("text", "").strip()]
    return [r["text"] for r in rows], [r["category"] for r in rows]


def model_kur():
    # Harf grupları (char n-gram): "cukur", "çukr", "cukurrr" gibi yazım hatalarına dayanıklı
    return make_pipeline(
        TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 5), sublinear_tf=True, min_df=2),
        LogisticRegression(max_iter=3000, C=5, class_weight="balanced"),
    )


def karisanlar(y_true, y_pred, etiketler, adet=5):
    """En sık karıştırılan kategori çiftleri: hata analizi için."""
    cm = confusion_matrix(y_true, y_pred, labels=etiketler)
    ciftler = [(cm[i][j], etiketler[i], etiketler[j])
               for i in range(len(etiketler)) for j in range(len(etiketler)) if i != j and cm[i][j]]
    return sorted(ciftler, reverse=True)[:adet]


def main() -> None:
    texts, labels = oku(DATA)
    satirlar = [f"Eğitim verisi: {len(texts)} örnek, {len(set(labels))} kategori\n"]

    # 1) Sentetik verinin %20'si ayrılarak doğrulama
    x_tr, x_val, y_tr, y_val = train_test_split(texts, labels, test_size=0.2, random_state=42, stratify=labels)
    model = model_kur().fit(x_tr, y_tr)
    val_acc = accuracy_score(y_val, model.predict(x_val))
    satirlar.append(f"[1] Doğrulama (sentetik veri, %20 ayrılmış): doğruluk %{val_acc * 100:.1f}\n")

    # 2) Son model tüm sentetik veriyle
    model = model_kur().fit(texts, labels)
    joblib.dump(model, OUT)

    # 3) ASIL SINAV: ekibin elle yazdığı test seti
    if TEST.exists():
        x_test, y_test = oku(TEST)
        if x_test:
            tahmin = model.predict(x_test)
            test_acc = accuracy_score(y_test, tahmin)
            satirlar.append(f"[2] TEST (elle yazılmış {len(x_test)} mesaj): doğruluk %{test_acc * 100:.1f}\n")
            satirlar.append(classification_report(y_test, tahmin, zero_division=0))
            etiketler = sorted(set(y_test) | set(tahmin))
            satirlar.append("\nEn sık karıştırılanlar (gerçek → tahmin):")
            for adet, gercek, tah in karisanlar(y_test, tahmin, etiketler):
                satirlar.append(f"   {adet} kez: {gercek} → {tah}")
            satirlar.append("\nYanlış bilinen mesajlar:")
            for metin, g, t in zip(x_test, y_test, tahmin):
                if g != t:
                    satirlar.append(f"   [{g} → {t}] {metin}")
    else:
        satirlar.append("[2] data/test.csv yok: elle yazılmış test seti ekleyince tekrar çalıştır.")

    rapor = "\n".join(satirlar)
    print(rapor)
    RAPOR.write_text(rapor, encoding="utf-8")
    print(f"\n💾 Model: {OUT}\n💾 Rapor: {RAPOR}")


if __name__ == "__main__":
    main()
