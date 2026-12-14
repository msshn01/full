"""Eğitim betiği (sahibi: İzzet).

Veri (hangileri varsa hepsi okunur):
    EĞİTİM: data/train.csv            -> Gemini ile üretilmiş sentetik veri (İzzet)
            data/synthetic_train.csv  -> şablonla üretilmiş sentetik veri (Temel)
            data/gercekci_train.csv   -> gerçek şikayet üslubunda tek tek yazılmış sentetik veri (Claude ile)
    TEST:   data/eval.csv             -> elle yazılmış değerlendirme seti (Temel)
            data/test.csv             -> elle yazılmış test seti (ekip) + etiketli Şikayetvar şikayetleri
    Test dosyaları ASLA eğitime katılmaz.
Çıktı:
    model/triage_model.joblib   (app/main.py açılışta otomatik yükler)
    model/rapor.txt             (doğruluk raporu: sunumda kullanılacak)

Çalıştır (triage/ klasöründen):
    python -m model.train             # sadece sentetik veri
    python -m model.train --cogalt    # + veri çoğaltma (harf hatası, kısaltma, Türkçe karaktersiz)
"""

import argparse
import csv
from pathlib import Path

import joblib
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, classification_report, confusion_matrix
from sklearn.model_selection import train_test_split
from sklearn.pipeline import make_pipeline

from model.cogalt import cogalt
from model.kategoriler import KATEGORILER, moda_uygun

ROOT = Path(__file__).resolve().parent.parent
EGITIM_DOSYALARI = [ROOT / "data" / ad for ad in ("train.csv", "synthetic_train.csv", "gercekci_train.csv")]
TEST_DOSYALARI = [ROOT / "data" / "eval.csv", ROOT / "data" / "test.csv"]
OUT = ROOT / "model" / "triage_model.joblib"
RAPOR = ROOT / "model" / "rapor.txt"


def oku(yol):
    with yol.open(encoding="utf-8", newline="") as f:
        rows = [r for r in csv.DictReader(f) if r.get("text", "").strip() and r.get("category", "").strip()]
    return [r["text"] for r in rows], [r["category"].strip() for r in rows]


def hepsini_oku(yollar):
    texts, labels, ozet = [], [], []
    for yol in yollar:
        if yol.exists():
            t, l = oku(yol)
            texts += t
            labels += l
            ozet.append(f"{yol.name}: {len(t)}")
    return texts, labels, ozet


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
    parser = argparse.ArgumentParser()
    parser.add_argument("--cogalt", action="store_true", help="Eğitim verisini çoğalt")
    args = parser.parse_args()

    texts, labels, ozet = hepsini_oku(EGITIM_DOSYALARI)
    # Test cümleleri yanlışlıkla eğitimde varsa çıkar (veri sızıntısı olmasın)
    test_metinleri = {t.strip().lower() for t in hepsini_oku(TEST_DOSYALARI)[0]}
    temiz = [(t, l) for t, l in zip(texts, labels) if t.strip().lower() not in test_metinleri]
    sizinti = len(texts) - len(temiz)
    texts, labels = [t for t, _ in temiz], [l for _, l in temiz]
    satirlar = [f"Eğitim verisi: {len(texts)} örnek, {len(set(labels))} kategori ({', '.join(ozet)})"
                f"{' (+ veri çoğaltma)' if args.cogalt else ''}"
                f"{f' — test setiyle çakışan {sizinti} cümle çıkarıldı' if sizinti else ''}\n"]

    # 1) Sentetik verinin %20'si ayrılarak doğrulama (çoğaltma sadece eğitim kısmına)
    x_tr, x_val, y_tr, y_val = train_test_split(texts, labels, test_size=0.2, random_state=42, stratify=labels)
    if args.cogalt:
        x_tr, y_tr = cogalt(x_tr, y_tr)
    model = model_kur().fit(x_tr, y_tr)
    val_acc = accuracy_score(y_val, model.predict(x_val))
    satirlar.append(f"[1] Doğrulama (sentetik veri, %20 ayrılmış): doğruluk %{val_acc * 100:.1f}\n")

    # 2) Son model tüm sentetik veriyle
    if args.cogalt:
        texts, labels = cogalt(texts, labels)
        satirlar.append(f"Çoğaltma sonrası eğitim: {len(texts)} örnek\n")
    model = model_kur().fit(texts, labels)
    joblib.dump(model, OUT)

    # 3) ASIL SINAV: elle yazılmış test setleri (her biri ayrı ölçülür)
    toplam_dogru = toplam = 0
    for yol in TEST_DOSYALARI:
        if not yol.exists():
            continue
        x_test, y_test = oku(yol)
        if not x_test:
            continue
        # Servisteki gibi: uygulama hangi modda olduğunu bilir, moda uymayan kategoriler elenir
        siniflar = list(model.classes_)
        tahmin = []
        for olas, gercek in zip(model.predict_proba(x_test), y_test):
            mod = "CRISIS" if KATEGORILER.get(gercek, {}).get("mod") == "KRIZ" else "NORMAL"
            tahmin.append(max((p, c) for p, c in zip(olas, siniflar) if moda_uygun(c, mod))[1])
        dogru = sum(int(g == t) for g, t in zip(y_test, tahmin))
        toplam_dogru += dogru
        toplam += len(x_test)
        satirlar.append(f"\n[TEST] {yol.name} (elle yazılmış {len(x_test)} mesaj): "
                        f"doğruluk %{100 * dogru / len(x_test):.1f} ({dogru}/{len(x_test)}) [mod filtreli, servisteki gibi]")
        satirlar.append(classification_report(y_test, tahmin, zero_division=0))
        etiketler = sorted(set(y_test) | set(tahmin))
        satirlar.append("En sık karıştırılanlar (gerçek → tahmin):")
        for adet, gercek, tah in karisanlar(y_test, tahmin, etiketler):
            satirlar.append(f"   {adet} kez: {gercek} → {tah}")
        satirlar.append("Yanlış bilinen mesajlar:")
        for metin, g, t in zip(x_test, y_test, tahmin):
            if g != t:
                satirlar.append(f"   [{g} → {t}] {metin}")
    if toplam:
        satirlar.insert(1, f"⭐ TOPLAM TEST DOĞRULUĞU (elle yazılmış {toplam} mesaj): "
                           f"%{100 * toplam_dogru / toplam:.1f}\n")
    else:
        satirlar.append("[TEST] Elle yazılmış test dosyası yok (data/eval.csv veya data/test.csv).")

    rapor = "\n".join(satirlar)
    print(rapor)
    RAPOR.write_text(rapor, encoding="utf-8")
    print(f"\n💾 Model: {OUT}\n💾 Rapor: {RAPOR}")


if __name__ == "__main__":
    main()
