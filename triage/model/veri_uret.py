"""Gemini ile sentetik eğitim verisi üretir → data/train.csv (text,category).

Kullanım (triage klasöründen):
    python -m model.veri_uret --deneme     # 1 kategori, 1 istek (test için)
    python -m model.veri_uret              # tüm kategoriler (kaldığı yerden devam eder)

Kota dolarsa otomatik olarak bir sonraki modele geçer.
Anahtar: triage/.env içinde GEMINI_API_KEY=...
"""
import argparse
import csv
import json
import os
import random
import re
import sys
import time
from collections import Counter
from pathlib import Path

from dotenv import load_dotenv
from google import genai
from google.genai import types

from model.kategoriler import KATEGORILER, KATEGORI_ADLARI

ROOT = Path(__file__).resolve().parent.parent
load_dotenv(ROOT / ".env")
MODELLER = os.getenv("GEMINI_MODELLER", "gemini-3.5-flash,gemini-3.5-flash-lite,gemini-3.1-flash-lite").split(",")
HEDEF = 60            # Her kategoriden kaç örnek
PARTI = 30            # Bir istekte kaç örnek
CIKTI = ROOT / "data" / "train.csv"
TEST = ROOT / "data" / "test.csv"

USLUPLAR = [
    "kısa ve öfkeli, büyük harf ve ünlem kullanan",
    "kibar ve ayrıntılı, adres ve yer tarifi veren",
    "Türkçe karakter kullanmayan, harf hatalı, noktalamasız",
    "yaşlı bir vatandaş gibi, uzun cümlelerle dert yanan",
    "üniversite öğrencisi gibi, kısaltmalı ve samimi",
    "esnaf gibi, işinin etkilendiğini anlatan",
    "çok kısa, 3-6 kelimelik",
    "endişeli bir ebeveyn gibi, çocukların güvenliğinden bahseden",
]
BAGLAM_NORMAL = "Erzincan'da sıradan bir günde yaşayan vatandaşları düşün."
BAGLAM_KRIZ = ("Erzincan'da büyük bir deprem oldu, şehir kriz modunda. "
               "Panik içindeki, yazım hatası yapan, kısa yazan vatandaşları düşün.")

ISTEM = """{baglam} Bu kişilerin şehir uygulamasının ihbar bölümüne yazdığı Türkçe mesajları üret.

KATEGORİ: {kategori}
TANIM: {aciklama}

TÜM KATEGORİLER (karıştırma, sadece yukarıdaki kategoriye uyan mesaj yaz):
{tum}

KURALLAR:
- Tam {adet} farklı mesaj üret. Hepsi YUKARIDAKİ kategoriye ait olsun.
- Üslup: {uslup}.
- Erzincan'daki gerçekçi mahalle, cadde ve yer adlarını kullan; bazı mesajlarda adres olmasın.
- Mesajlar birbirini tekrar etmesin; farklı durumlar, farklı kelimeler kullan.
- Kategori adını ya da birim adını mesajın içine yazma.
"""
SEMA = {"type": "array", "items": {"type": "string"}}


class KotaBitti(Exception):
    pass


def anahtar(metin):
    return re.sub(r"[^a-z0-9çğıöşü]", "", metin.lower())


def oku(yol):
    if not yol.exists():
        return []
    with yol.open(encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def iste(client, model, kategori, adet):
    bilgi = KATEGORILER[kategori]
    tum = "\n".join(f"- {k}: {v['aciklama']}" for k, v in KATEGORILER.items())
    if bilgi["mod"] == "KRIZ":
        baglam = BAGLAM_KRIZ
    elif bilgi["mod"] == "HER_IKISI":
        baglam = random.choice([BAGLAM_NORMAL, BAGLAM_NORMAL, BAGLAM_KRIZ])
    else:
        baglam = BAGLAM_NORMAL
    istem = ISTEM.format(baglam=baglam, kategori=kategori, aciklama=bilgi["aciklama"],
                         tum=tum, adet=adet, uslup=random.choice(USLUPLAR))
    for deneme in range(1, 4):
        try:
            yanit = client.models.generate_content(
                model=model, contents=istem,
                config=types.GenerateContentConfig(
                    temperature=1.0, response_mime_type="application/json",
                    response_json_schema=SEMA))
            return json.loads(yanit.text)
        except Exception as e:
            metin = str(e)
            if "PerDay" in metin or "404" in metin:
                raise KotaBitti(model) from e
            print(f"   ⚠️ {e.__class__.__name__}: {metin[:100]} → {15 * deneme} sn bekleniyor")
            time.sleep(15 * deneme)
    return []


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--deneme", action="store_true")
    args = parser.parse_args()
    if not os.getenv("GEMINI_API_KEY"):
        sys.exit("❌ GEMINI_API_KEY yok. triage/.env dosyasını kontrol et.")

    client = genai.Client()
    mevcut = oku(CIKTI)
    gorulen = {anahtar(r["text"]) for r in mevcut + oku(TEST)}
    sayac = Counter(r["category"] for r in mevcut)
    yeni_dosya = not CIKTI.exists() or CIKTI.stat().st_size == 0
    model_sira = 0

    with CIKTI.open("a", encoding="utf-8", newline="") as f:
        yazici = csv.writer(f)
        if yeni_dosya:
            yazici.writerow(["text", "category"])

        for kategori in (KATEGORI_ADLARI[:1] if args.deneme else KATEGORI_ADLARI):
            while sayac[kategori] < HEDEF:
                if model_sira >= len(MODELLER):
                    print("\n⛔ Tüm modellerin günlük kotası doldu. .env'de başka bir GEMINI_API_KEY dene.")
                    return
                model = MODELLER[model_sira].strip()
                try:
                    metinler = iste(client, model, kategori, PARTI)
                except KotaBitti:
                    print(f"   🔁 {model} kotası doldu → sıradaki model")
                    model_sira += 1
                    continue

                yeni = 0
                for metin in metinler:
                    metin = " ".join(str(metin).split())
                    k = anahtar(metin)
                    if not k or k in gorulen:
                        continue
                    gorulen.add(k)
                    yazici.writerow([metin, kategori])
                    yeni += 1
                f.flush()
                sayac[kategori] += yeni
                print(f"✅ {kategori:18} +{yeni:2}  (toplam {sayac[kategori]}/{HEDEF})  [{model}]")
                if args.deneme or yeni == 0:
                    break
                time.sleep(2)

    print(f"\n🏁 Bitti → {CIKTI}  ({sum(sayac.values())} örnek)")


if __name__ == "__main__":
    main()
