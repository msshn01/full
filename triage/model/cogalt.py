"""Veri çoğaltma (augmentation): API gerektirmez, saniyeler sürer.

Her eğitim cümlesinden gerçek vatandaş yazımına benzeyen varyantlar üretir:
  - Türkçe karaktersiz yazım:   "çukur var" → "cukur var"
  - Kısaltmalar:                "mahallesi" → "mah", "sokak" → "sk"
  - Küçük harf, noktalamasız:   "Acil! Yol çöktü." → "acil yol çöktü"
  - Harf hataları:              "lamba" → "lmaba", "yanmıyor" → "yanmıyr"
  - Bağırarak yazım:            "KABLO SARKIYOR"

Not: Çoğaltma SADECE eğitim verisine uygulanır, test setine asla.
"""
import random
import re

TR_ASCII = str.maketrans("çğıöşüÇĞİÖŞÜ", "cgiosuCGIOSU")
KISALTMA = [
    (r"\bmahallesi\b", "mah"), (r"\bmahalle\b", "mh"), (r"\bsokağı\b", "sk"), (r"\bsokak\b", "sk"),
    (r"\bcaddesi\b", "cad"), (r"\bcadde\b", "cd"), (r"\bapartmanı\b", "apt"), (r"\bnumara\b", "no"),
    (r"\byok\b", "yk"), (r"\bbir\b", "1"), (r"\bçok\b", "cok"), (r"\bgeliyor\b", "geliyo"),
    (r"\byapıyor\b", "yapıyo"), (r"\bolmuyor\b", "olmuyo"), (r"\blütfen\b", "lutfen"),
]


def _harf_hatasi(kelime, rnd):
    if len(kelime) < 4:
        return kelime
    i = rnd.randrange(1, len(kelime) - 1)
    islem = rnd.choice(["sil", "degistir", "tekrar"])
    if islem == "sil":
        return kelime[:i] + kelime[i + 1:]
    if islem == "degistir":
        return kelime[:i] + kelime[i + 1] + kelime[i] + kelime[i + 2:]
    return kelime[:i] + kelime[i] + kelime[i:]


def varyantlar(metin, adet=2, seed=None):
    """Bir cümleden `adet` kadar farklı varyant üretir."""
    rnd = random.Random(seed if seed is not None else metin)
    sonuc = set()
    for _ in range(adet * 3):
        v = metin
        if rnd.random() < 0.6:
            for kalip, yeni in KISALTMA:
                if rnd.random() < 0.7:
                    v = re.sub(kalip, yeni, v, flags=re.IGNORECASE)
        if rnd.random() < 0.7:
            v = re.sub(r"[^\w\s]", " ", v.lower())
        if rnd.random() < 0.5:
            v = v.translate(TR_ASCII)
        if rnd.random() < 0.5:
            kelimeler = v.split()
            for _ in range(rnd.randint(1, 2)):
                if kelimeler:
                    j = rnd.randrange(len(kelimeler))
                    kelimeler[j] = _harf_hatasi(kelimeler[j], rnd)
            v = " ".join(kelimeler)
        if rnd.random() < 0.1:
            v = v.upper()
        v = " ".join(v.split())
        if v and v != metin:
            sonuc.add(v)
        if len(sonuc) >= adet:
            break
    return list(sonuc)


def cogalt(texts, labels, adet=2):
    """Orijinaller + varyantlar."""
    yeni_t, yeni_l = list(texts), list(labels)
    for t, l in zip(texts, labels):
        for v in varyantlar(t, adet):
            yeni_t.append(v)
            yeni_l.append(l)
    return yeni_t, yeni_l


if __name__ == "__main__":
    for ornek in ["Cumhuriyet Mahallesi 3. sokakta lamba yanmıyor, çok karanlık!",
                  "Okulun önündeki direkten elektrik kablosu sarkıyor, lütfen acil gelin."]:
        print("📝", ornek)
        for v in varyantlar(ornek, 3):
            print("   →", v)
