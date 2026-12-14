"""Eğitim betiği (sahibi: İzzet).

Beklenen veri: data/train.csv  ->  sütunlar: text,category   (UTF-8, başlık satırlı)
Çıktı: model/triage_model.joblib  (app/main.py açılışta otomatik yükler)

Çalıştır (triage/ klasöründen):  python -m model.train
"""

import csv
from pathlib import Path

import joblib
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import classification_report
from sklearn.model_selection import train_test_split
from sklearn.pipeline import make_pipeline

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data" / "train.csv"
OUT = ROOT / "model" / "triage_model.joblib"


def main() -> None:
    with DATA.open(encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    texts = [r["text"].lower() for r in rows]
    labels = [r["category"] for r in rows]

    x_train, x_test, y_train, y_test = train_test_split(
        texts, labels, test_size=0.2, random_state=42, stratify=labels
    )
    model = make_pipeline(
        TfidfVectorizer(analyzer="char_wb", ngram_range=(2, 5), sublinear_tf=True),
        LogisticRegression(max_iter=2000),
    )
    model.fit(x_train, y_train)
    print(classification_report(y_test, model.predict(x_test)))

    model.fit(texts, labels)  # son model tüm veriyle
    joblib.dump(model, OUT)
    print(f"Kaydedildi: {OUT}")


if __name__ == "__main__":
    main()
