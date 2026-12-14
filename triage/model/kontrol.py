"""CSV veri dosyasını kontrol eder ve kategori dağılımını gösterir.

Kullanım (triage klasöründen):
    python -m model.kontrol data/train.csv
    python -m model.kontrol data/test.csv
"""
import csv
import sys
from collections import Counter
from pathlib import Path

from model.kategoriler import KATEGORI_ADLARI


def sorun_var_mi(text, category):
    if not text or not text.strip():
        return "metin boş"
    if category not in KATEGORI_ADLARI:
        return f"geçersiz kategori: {category!r}"
    return None


def main():
    yol = Path(sys.argv[1] if len(sys.argv) > 1 else "data/train.csv")
    sayac, hata = Counter(), 0
    with yol.open(encoding="utf-8", newline="") as f:
        for no, satir in enumerate(csv.DictReader(f), start=2):
            sorun = sorun_var_mi(satir.get("text"), satir.get("category"))
            if sorun:
                print(f"❌ Satır {no}: {sorun}")
                hata += 1
                continue
            sayac[satir["category"]] += 1

    print("\n📊 Kategori dağılımı:")
    for k in KATEGORI_ADLARI:
        print(f"   {k:18} {sayac[k]:4}  {'█' * min(sayac[k], 60)}")
    print(f"\n{'✅ Hata yok' if hata == 0 else f'⚠️ {hata} hatalı satır'} — toplam {sum(sayac.values())} örnek")


if __name__ == "__main__":
    main()
