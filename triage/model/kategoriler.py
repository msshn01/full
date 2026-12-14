"""İhbar kategorileri, hangi modda geçerli oldukları ve sorumlu birimleri.

Kategori adları CLAUDE.md'deki sabit listeyle AYNIDIR (Flutter, Spring ve Python ortak kullanır).
Elektrik tehlikesi (sarkan kablo, kıvılcım) AYDINLATMA içinde; yapı tehlikesi (çatlak duvar, düşecek balkon)
GUVENLIK içinde. Bu ihbarların aciliyetini kurallar yükseltir (bkz. app/rules.py → RISK_WORDS).

Model SADECE kategoriyi tahmin eder. Birim bu tablodan bulunur.
"""

KATEGORILER = {
    # ---------------- Normal mod ----------------
    "ALTYAPI_YOL": {"mod": "NORMAL", "birim": "Belediye - Fen İşleri",
        "aciklama": "Yolda çukur, bozuk asfalt, kırık kaldırım, yol çökmesi, engelli rampası sorunu"},
    "AYDINLATMA": {"mod": "NORMAL", "birim": "Aras EDAŞ (Alo 186)",
        "aciklama": "Yanmayan sokak lambası, karanlık sokak; ayrıca sarkan veya kopmuş elektrik kablosu, kapağı açık direk, kıvılcım"},
    "SU_KANALIZASYON": {"mod": "NORMAL", "birim": "Belediye - Su ve Kanalizasyon",
        "aciklama": "Su kesintisi, boru patlaması, kanalizasyon taşması, tıkalı mazgal, açık rögar, su baskını"},
    "COP_CEVRE": {"mod": "NORMAL", "birim": "Belediye - Temizlik İşleri",
        "aciklama": "Toplanmayan çöp, taşan konteyner, moloz ve hafriyat dökülmesi, kötü koku, çevre kirliliği"},
    "TRAFIK": {"mod": "NORMAL", "birim": "Belediye - Ulaşım Hizmetleri",
        "aciklama": "Arızalı trafik ışığı, devrilmiş tabela, silinmiş yaya geçidi, tehlikeli kavşak, durak sorunu"},
    "PARK_BAHCE": {"mod": "NORMAL", "birim": "Belediye - Park ve Bahçeler",
        "aciklama": "Kırık oyun parkı, devrilmek üzere olan ağaç, budanmamış dal, bakımsız yeşil alan"},
    "GURULTU": {"mod": "NORMAL", "birim": "Belediye - Zabıta",
        "aciklama": "Gece gürültüsü, yüksek sesli müzik, inşaat gürültüsü"},
    "GUVENLIK": {"mod": "NORMAL", "birim": "Zabıta / Emniyet (155)",
        "aciklama": "Şüpheli kişi, kavga, hırsızlık, saldırgan köpek sürüsü, terk edilmiş tehlikeli bina, çatlak duvar, düşmek üzere olan balkon"},
    "CEVRE_DUZENI": {"mod": "NORMAL", "birim": "Belediye - Zabıta",
        "aciklama": "Kaldırım işgali (masa, tezgâh, tabela), seyyar satıcı, izinsiz afiş veya büfe, terk edilmiş hurda araç"},
    "KAR_BUZLANMA": {"mod": "NORMAL", "birim": "Belediye - Fen İşleri (Karla Mücadele)",
        "aciklama": "Kar küremesi yapılmamış yol, buzlanma, tuzlama ihtiyacı, kardan kapanan sokak"},
    "SOSYAL_YARDIM": {"mod": "NORMAL", "birim": "Belediye - Sosyal Yardım İşleri",
        "aciklama": "Yaşlıya market alışverişi, yalnız yaşayan hasta, ihtiyaç sahibi aile, kapı önü kar küreme yardımı"},
    "DIGER": {"mod": "NORMAL", "birim": "Beyaz Masa (Alo 153)",
        "aciklama": "Şikayet olmayan ya da başka kategoriye girmeyen mesaj: teşekkür, soru, reklam, anlamsız metin"},
    # ---------------- Her iki modda ----------------
    "GAZ_KACAGI": {"mod": "HER_IKISI", "birim": "Doğalgaz Acil (187)",
        "aciklama": "Gaz kokusu, gaz kaçağı, hasarlı doğalgaz borusu veya kutusu"},
    "YANGIN": {"mod": "HER_IKISI", "birim": "İtfaiye (112)",
        "aciklama": "Yangın, duman, konteyner yanması, bacadan alev"},
    # ---------------- Kriz modu ----------------
    "ENKAZ": {"mod": "KRIZ", "birim": "AFAD - Arama Kurtarma",
        "aciklama": "Enkaz altında kalan insanlar, ses gelen bina, çöken yapı, mahsur kalanlar"},
    "YARALI": {"mod": "KRIZ", "birim": "112 Acil Sağlık",
        "aciklama": "Yaralı, kanaması olan, kırığı olan, bilinci kapalı kişi"},
    "SU_GIDA": {"mod": "KRIZ", "birim": "AFAD / Kızılay",
        "aciklama": "Afet sonrası su, gıda, bebek maması ihtiyacı"},
    "BARINMA": {"mod": "KRIZ", "birim": "AFAD - Barınma",
        "aciklama": "Afet sonrası çadır, battaniye, ısınma, sokakta kalma"},
    "ILAC_SAGLIK": {"mod": "KRIZ", "birim": "İl Sağlık Müdürlüğü / 112",
        "aciklama": "Afet sonrası kronik hasta ilacı (insülin, kalp), diyaliz, hamile, oksijen ihtiyacı"},
}

KATEGORI_ADLARI = list(KATEGORILER)


DEPARTMENTS = {k: v["birim"] for k, v in KATEGORILER.items()}


def moda_uygun(kategori, mod):
    """mode='NORMAL' ise kriz kategorileri seçilmez. 'CRISIS' ise hepsi serbest: deprem günü de "yolda çukur var"
    yazılabilir; normal kategoriler yasakken bu mesaj YANGIN'a atanıyordu."""
    return mod == "CRISIS" or KATEGORILER.get(kategori, {}).get("mod", "NORMAL") != "KRIZ"
