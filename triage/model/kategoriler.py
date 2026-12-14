"""İhbar kategorileri, hangi modda geçerli oldukları ve sorumlu birimleri.

Kategori adları CLAUDE.md'deki sabit listeyle AYNIDIR (Flutter, Spring ve Python ortak kullanır).
⭐ ile işaretli olanlar ekibe ÖNERİLEN eklemelerdir; onaylanmazsa silinebilir.

Model SADECE kategoriyi tahmin eder. Birim bu tablodan bulunur.
"""

KATEGORILER = {
    # ---------------- Normal mod ----------------
    "ALTYAPI_YOL": {"mod": "NORMAL", "birim": "Belediye - Fen İşleri",
        "aciklama": "Yolda çukur, bozuk asfalt, kırık kaldırım, yol çökmesi, engelli rampası sorunu"},
    "AYDINLATMA": {"mod": "NORMAL", "birim": "Aras EDAŞ (Alo 186)",
        "aciklama": "Yanmayan sokak lambası, karanlık sokak, yanıp sönen lamba (tehlike yok, sadece ışık yok)"},
    "ELEKTRIK_TEHLIKE": {"mod": "NORMAL", "birim": "Aras EDAŞ (Alo 186)",  # ⭐ önerilen
        "aciklama": "Sarkan veya kopmuş kablo, açık elektrik panosu, kıvılcım, eğilmiş direk, suda elektrik kaçağı"},
    "SU_KANALIZASYON": {"mod": "NORMAL", "birim": "Belediye - Su ve Kanalizasyon",
        "aciklama": "Su kesintisi, boru patlaması, kanalizasyon taşması, tıkalı mazgal, açık rögar, su baskını"},
    "COP_CEVRE": {"mod": "NORMAL", "birim": "Belediye - Temizlik İşleri",
        "aciklama": "Toplanmayan çöp, taşan konteyner, moloz ve hafriyat dökülmesi, kötü koku, çevre kirliliği"},
    "TRAFIK": {"mod": "NORMAL", "birim": "Belediye - Ulaşım Hizmetleri",
        "aciklama": "Arızalı trafik ışığı, devrilmiş tabela, silinmiş yaya geçidi, tehlikeli kavşak, durak sorunu"},
    "PARK_BAHCE": {"mod": "NORMAL", "birim": "Belediye - Park ve Bahçeler",
        "aciklama": "Kırık oyun parkı, devrilmek üzere olan ağaç, budanmamış dal, bakımsız yeşil alan"},
    "GURULTU": {"mod": "NORMAL", "birim": "Belediye - Zabıta",
        "aciklama": "Gece gürültüsü, yüksek sesli müzik, inşaat gürültüsü, kaldırım işgali, seyyar satıcı"},
    "GUVENLIK": {"mod": "NORMAL", "birim": "Emniyet (155)",
        "aciklama": "Şüpheli kişi veya araç, kavga, hırsızlık, saldırgan sokak köpeği sürüsü"},
    "KAR_BUZLANMA": {"mod": "NORMAL", "birim": "Belediye - Fen İşleri (Karla Mücadele)",
        "aciklama": "Kar küremesi yapılmamış yol, buzlanma, tuzlama ihtiyacı, kardan kapanan sokak"},
    "SOSYAL_YARDIM": {"mod": "NORMAL", "birim": "Belediye - Sosyal Yardım İşleri",
        "aciklama": "Yaşlıya market alışverişi, yalnız yaşayan hasta, ihtiyaç sahibi aile, kapı önü kar küreme yardımı"},
    "YAPI_TEHLIKE": {"mod": "NORMAL", "birim": "Belediye - İmar ve Şehircilik / AFAD",  # ⭐ önerilen
        "aciklama": "Çatlak duvar, düşmek üzere olan balkon veya cephe, metruk bina, istinat duvarı kayması"},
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
    """mode='NORMAL' ise kriz kategorileri seçilmez, 'CRISIS' ise normal kategoriler seçilmez."""
    m = KATEGORILER.get(kategori, {}).get("mod", "NORMAL")
    return m == "HER_IKISI" or (m == "NORMAL") == (mod == "NORMAL")
