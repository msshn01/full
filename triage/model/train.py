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
    python -m model.hibrit    # yalnızca ilk kurulumda: dil modelini indirir (~1,1 GB)
    python -m model.train
"""

import csv
from pathlib import Path

import joblib
import numpy as np
from sklearn.metrics import accuracy_score, classification_report, confusion_matrix
from sklearn.model_selection import StratifiedKFold

from model.hibrit import HibritModel, vektorler
from model.kategoriler import KATEGORILER, moda_uygun

ROOT = Path(__file__).resolve().parent.parent
EGITIM_DOSYALARI = [ROOT / "data" / ad for ad in ("train.csv", "synthetic_train.csv", "gercekci_train.csv")]
GERCEKCI = ROOT / "data" / "gercekci_train.csv"
TEST_DOSYALARI = [ROOT / "data" / "eval.csv", ROOT / "data" / "test.csv"]
OUT = ROOT / "model" / "triage_model.joblib"
GUVEN_ESIGI = 0.6  # CLAUDE.md yedekleme zinciri: altındaysa Gemini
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


def moda_gore_sec(olasiliklar, siniflar, gercekler):
    """Servisteki gibi: uygulama hangi modda olduğunu bilir, moda uymayan kategoriler elenir. [(kategori, güven)] döner."""
    tahmin = []
    for olas, gercek in zip(olasiliklar, gercekler):
        mod = "CRISIS" if KATEGORILER.get(gercek, {}).get("mod") == "KRIZ" else "NORMAL"
        uygun = [(p, c) for p, c in zip(olas, siniflar) if moda_uygun(c, mod)]
        p, c = max(uygun)
        tahmin.append((c, p / sum(q for q, _ in uygun)))
    return tahmin


def capraz_dogrula(texts, labels, vektor, gercekci):
    """5 katlı çapraz doğrulama. Yalnızca gerçekçi mesajlarda ölçülür, her mesaj eğitimde görülmeden tahmin edilir."""
    labels, gercekci = np.array(labels), np.array(gercekci)
    sabit = np.setdiff1d(np.arange(len(texts)), gercekci)  # şablon verisi: hep eğitimde, hiç ölçümde değil
    tahmin, guven = np.empty(len(texts), dtype=object), np.zeros(len(texts))
    for tr, te in StratifiedKFold(5, shuffle=True, random_state=1).split(gercekci, labels[gercekci]):
        tr, te = np.concatenate([sabit, gercekci[tr]]), gercekci[te]
        model = HibritModel().fit([texts[i] for i in tr], list(labels[tr]), vektor[tr])
        sonuc = moda_gore_sec(model.predict_proba([texts[i] for i in te], vektor[te]), model.classes_, labels[te])
        tahmin[te] = [c for c, _ in sonuc]
        guven[te] = [g for _, g in sonuc]
    return labels[gercekci], tahmin[gercekci], guven[gercekci]


def karisanlar(y_true, y_pred, etiketler, adet=5):
    """En sık karıştırılan kategori çiftleri: hata analizi için."""
    cm = confusion_matrix(y_true, y_pred, labels=etiketler)
    ciftler = [(cm[i][j], etiketler[i], etiketler[j])
               for i in range(len(etiketler)) for j in range(len(etiketler)) if i != j and cm[i][j]]
    return sorted(ciftler, reverse=True)[:adet]


def main() -> None:
    texts, labels, ozet = hepsini_oku(EGITIM_DOSYALARI)
    # Test cümleleri yanlışlıkla eğitimde varsa çıkar (veri sızıntısı olmasın)
    test_metinleri = {t.strip().lower() for t in hepsini_oku(TEST_DOSYALARI)[0]}
    temiz = [(t, l) for t, l in zip(texts, labels) if t.strip().lower() not in test_metinleri]
    sizinti = len(texts) - len(temiz)
    texts, labels = [t for t, _ in temiz], [l for _, l in temiz]
    satirlar = [f"Eğitim verisi: {len(texts)} örnek, {len(set(labels))} kategori ({', '.join(ozet)})"
                f"{f' — test setiyle çakışan {sizinti} cümle çıkarıldı' if sizinti else ''}\n"]
    print("Cümle vektörleri hesaplanıyor (birkaç dakika)...")
    vektor = vektorler(texts)

    # 1) Çapraz doğrulama: gerçekçi mesajlarda
    gercekci_metin = set(oku(GERCEKCI)[0])
    y, tahmin, guven = capraz_dogrula(texts, labels, vektor, [i for i, t in enumerate(texts) if t in gercekci_metin])
    satirlar.append(f"[1] 5 katlı çapraz doğrulama ({len(y)} gerçekçi mesaj): doğruluk %{accuracy_score(y, tahmin) * 100:.1f}")
    satirlar.append(classification_report(y, tahmin, zero_division=0))
    satirlar.append("En sık karıştırılanlar (gerçek → tahmin):")
    satirlar += [f"   {adet} kez: {g} → {t}" for adet, g, t in karisanlar(y, tahmin, sorted(set(y)), 12)]

    emin = guven >= GUVEN_ESIGI
    satirlar.append(f"\nGüven ≥ {GUVEN_ESIGI} olan mesajlar (kalanı yedeğe, Gemini'ye gider): mesajların "
                    f"%{emin.mean() * 100:.0f}'i, doğruluk %{(y == tahmin)[emin].mean() * 100:.1f}")
    for k in sorted(set(y)):
        j = y == k
        satirlar.append(f"   {k:16} genel %{(tahmin[j] == k).mean() * 100:.0f} | emin olduğunda "
                        f"%{(tahmin[j & emin] == k).mean() * 100:.0f} (mesajların %{emin[j].mean() * 100:.0f}'i)")

    # 2) Son model tüm veriyle
    model = HibritModel().fit(texts, labels, vektor)
    joblib.dump(model, OUT, compress=3)

    # 3) ASIL SINAV: elle yazılmış test setleri (her biri ayrı ölçülür)
    toplam_dogru = toplam = 0
    for yol in TEST_DOSYALARI:
        if not yol.exists():
            continue
        x_test, y_test = oku(yol)
        if not x_test:
            continue
        tahmin = [c for c, _ in moda_gore_sec(model.predict_proba(x_test), model.classes_, y_test)]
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
