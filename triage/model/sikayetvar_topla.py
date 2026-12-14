"""Şikayetvar'daki "Erzincan Belediyesi" şikayetlerini toplar (Selenium).

AMAÇ: Modeli GERÇEK vatandaş mesajlarıyla TEST etmek (eğitim için değil).
Toplanan metinler elle etiketlenip data/test_gercek.csv olarak kullanılır.

Kurallar (bu betik bunlara uyar):
  - Sadece robots.txt'nin izin verdiği sayfalar: marka sayfası, ?page=N ve şikayet sayfaları.
  - Sayfa başına 2-4 sn bekleme (siteyi yormamak için).
  - CAPTCHA / bot engeli görülürse DURUR, aşmaya çalışmaz.
  - Kişisel bilgi temizlenir: telefon, e-posta, TC kimlik no gibi numaralar.
  - Çıktı dosyası public repoya COMMIT EDİLMEZ (.gitignore'a ekle).

Kullanım (triage klasöründen):
    pip install selenium
    python -m model.sikayetvar_topla
Çıktı: data/sikayetvar_ham.csv  (text,category,url)  → category sütununu SEN dolduracaksın
"""
import csv
import random
import re
import time
from pathlib import Path

from selenium import webdriver
from selenium.webdriver.chrome.options import Options
from selenium.webdriver.common.by import By

MARKA = "erzincan-belediyesi"
TABAN = f"https://www.sikayetvar.com/{MARKA}"
MAKS_SAYFA = 10          # Liste sayfası üst sınırı (şu an ~3 sayfa var)
MAKS_SIKAYET = 150
ROOT = Path(__file__).resolve().parent.parent
CIKTI = ROOT / "data" / "sikayetvar_ham.csv"

SIKAYET_LINKI = re.compile(rf"^https://www\.sikayetvar\.com/{MARKA}/[a-z0-9-]{{15,}}$")
ENGEL_ISARETLERI = ["captcha", "just a moment", "attention required", "erişim engellendi", "access denied"]

# Kişisel bilgi temizleme
KISISEL = [
    (re.compile(r"\b0?5\d{2}[\s.-]?\d{3}[\s.-]?\d{2}[\s.-]?\d{2}\b"), "[TELEFON]"),
    (re.compile(r"\b\d{11}\b"), "[NUMARA]"),
    (re.compile(r"[\w.+-]+@[\w-]+\.[\w.]+"), "[EPOSTA]"),
]


def temizle(metin):
    for desen, yerine in KISISEL:
        metin = desen.sub(yerine, metin)
    return " ".join(metin.split())


def bekle():
    time.sleep(random.uniform(2, 4))


def engel_var_mi(driver):
    sayfa = (driver.title + " " + driver.page_source[:3000]).lower()
    return any(i in sayfa for i in ENGEL_ISARETLERI)


def tarayici():
    secenek = Options()
    secenek.add_argument("--lang=tr-TR")
    secenek.add_argument("--window-size=1280,900")
    return webdriver.Chrome(options=secenek)  # Selenium kendi sürücüsünü otomatik indirir


def linkleri_topla(driver):
    linkler = []
    for sayfa in range(1, MAKS_SAYFA + 1):
        driver.get(TABAN if sayfa == 1 else f"{TABAN}?page={sayfa}")
        bekle()
        if engel_var_mi(driver):
            print("⛔ Bot engeli / CAPTCHA görüldü. Durduruluyor (aşmaya çalışmıyoruz).")
            break
        yeni = 0
        for a in driver.find_elements(By.CSS_SELECTOR, f"a[href*='/{MARKA}/']"):
            href = (a.get_attribute("href") or "").split("?")[0].split("#")[0]
            if SIKAYET_LINKI.match(href) and href not in linkler:
                linkler.append(href)
                yeni += 1
        print(f"📄 Sayfa {sayfa}: {yeni} yeni şikayet linki (toplam {len(linkler)})")
        if yeni == 0 or len(linkler) >= MAKS_SIKAYET:
            break
    return linkler[:MAKS_SIKAYET]


# Sayfadaki en uzun anlamlı metin bloğunu bulan küçük JavaScript (site tasarımı değişse de çalışsın diye)
EN_UZUN_METIN_JS = """
const adaylar = [...document.querySelectorAll(
  '[class*="description"], [class*="complaint-detail"], article p, main p, [itemprop="description"]')];
let enIyi = '';
for (const el of adaylar) {
  const t = (el.innerText || '').trim();
  if (t.length > enIyi.length && t.length < 5000) enIyi = t;
}
return enIyi;
"""


def sikayet_oku(driver, url):
    driver.get(url)
    bekle()
    if engel_var_mi(driver):
        return None, True
    baslik = ""
    h1 = driver.find_elements(By.TAG_NAME, "h1")
    if h1:
        baslik = h1[0].text.strip()
    govde = driver.execute_script(EN_UZUN_METIN_JS) or ""
    metin = temizle(f"{baslik}. {govde}" if govde and baslik not in govde else govde or baslik)
    return (metin if len(metin) > 20 else None), False


def main():
    CIKTI.parent.mkdir(exist_ok=True)
    driver = tarayici()
    try:
        linkler = linkleri_topla(driver)
        print(f"\n🔗 {len(linkler)} şikayet okunacak (~{len(linkler) * 3 // 60 + 1} dk)\n")
        sayac = 0
        with CIKTI.open("w", encoding="utf-8", newline="") as f:
            yazici = csv.writer(f)
            yazici.writerow(["text", "category", "url"])
            for i, url in enumerate(linkler, start=1):
                metin, engel = sikayet_oku(driver, url)
                if engel:
                    print("⛔ Bot engeli / CAPTCHA görüldü. Toplananlar kaydedildi, durduruluyor.")
                    break
                if metin:
                    yazici.writerow([metin, "", url])
                    f.flush()
                    sayac += 1
                    print(f"✅ {i:3}/{len(linkler)}  {metin[:70]}")
    finally:
        driver.quit()
    print(f"\n🏁 {sayac} şikayet → {CIKTI}")
    print("👉 Şimdi 'category' sütununu doldur (Excel ya da VS Code ile). Alakasız olanları DIGER yap.")


if __name__ == "__main__":
    main()
