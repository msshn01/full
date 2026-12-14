"""Kural tabanlı sınıflandırma ve aciliyet (model yokken ve yedek olarak).

Kategori değerleri CLAUDE.md'deki sabit listeyle AYNI olmalı.
"""

from __future__ import annotations

import re

# Kategori -> birim (tek kaynak: model/kategoriler.py)
from model.kategoriler import DEPARTMENTS, moda_uygun  # noqa: E402

# Kategori -> anahtar kelimeler (küçük harf, Türkçe)
KEYWORDS: dict[str, list[str]] = {
    "ALTYAPI_YOL": ["çukur", "asfalt", "yol", "kaldırım", "rögar", "bozuk"],
    "AYDINLATMA": ["lamba", "aydınlatma", "karanlık", "ışık", "yanmıyor", "kablo", "kıvılcım", "elektrik", "direk"],
    "SU_KANALIZASYON": ["su", "boru", "kanalizasyon", "patla", "taşkın", "tıkan"],
    "COP_CEVRE": ["çöp", "konteyner", "pis", "koku", "atık"],
    "TRAFIK": ["trafik", "kaza", "sinyal", "park", "araç", "otobüs"],
    "PARK_BAHCE": ["park", "ağaç", "bank", "oyun alanı", "çim"],
    "GURULTU": ["gürültü", "ses", "müzik", "bağır"],
    "GUVENLIK": ["kavga", "hırsız", "şüpheli", "tehlike", "çatlak", "balkon", "metruk", "silah", "bıçak"],
    "CEVRE_DUZENI": ["işgal", "masa", "tezg", "seyyar", "tabela", "afiş", "hurda"],
    "KAR_BUZLANMA": ["kar", "buz", "buzlanma", "kaygan", "tuz"],
    "SOSYAL_YARDIM": ["yaşlı", "yardım", "engelli", "market", "muhtaç"],
    "ENKAZ": ["enkaz", "göçük", "mahsur", "yıkıl", "altında"],
    "YARALI": ["yaralı", "kan", "kırık", "bilinç", "nefes"],
    "SU_GIDA": ["su", "gıda", "yemek", "aç", "susuz"],
    "BARINMA": ["çadır", "barınma", "battaniye", "soğuk", "evsiz"],
    "ILAC_SAGLIK": ["ilaç", "insülin", "hasta", "doktor", "sağlık"],
    "YANGIN": ["yangın", "duman", "alev", "yanıyor"],
    "GAZ_KACAGI": ["gaz", "doğalgaz", "koku"],
}

CRISIS_CATEGORIES = {"ENKAZ", "YARALI", "SU_GIDA", "BARINMA", "ILAC_SAGLIK", "YANGIN", "GAZ_KACAGI"}
# Not: kriz modunda normal kategoriler de seçilebilir (bkz. model/kategoriler.py -> moda_uygun)

# Aciliyeti yükselten risk kelimeleri
RISK_WORDS = ["çocuk", "bebek", "yaşlı", "kan", "mahsur", "gaz kokusu", "yangın", "nefes", "bilinç", "acil",
              "kıvılcım", "sarkıyor", "kablo", "yağmur", "çarptı", "düşmek üzere", "çatlak", "okul"]

BASE_URGENCY = {
    "ENKAZ": 5, "YARALI": 5, "YANGIN": 5, "GAZ_KACAGI": 5,
    "ILAC_SAGLIK": 4, "SU_GIDA": 4, "BARINMA": 4,
    "SU_KANALIZASYON": 3, "KAR_BUZLANMA": 3, "GUVENLIK": 3, "CEVRE_DUZENI": 2, "ALTYAPI_YOL": 3, "TRAFIK": 3,
    "SOSYAL_YARDIM": 3, "AYDINLATMA": 2, "COP_CEVRE": 2, "PARK_BAHCE": 1, "GURULTU": 1, "DIGER": 2,
}


def rule_category(text: str, mode: str) -> tuple[str, float, list[str]]:
    t = text.lower()
    allowed = [cat for cat in KEYWORDS if mode == "ANY" or moda_uygun(cat, mode)]
    if mode == "ANY":
        allowed.sort(key=lambda cat: -BASE_URGENCY.get(cat, 2))
    scores = {cat: sum(1 for kw in KEYWORDS[cat] if kw in t) for cat in allowed}
    best = max(scores, key=scores.get) if scores else "DIGER"
    if scores.get(best, 0) == 0:
        return "DIGER", 0.2, ["Kural: eşleşen anahtar kelime yok"]
    hits = [kw for kw in KEYWORDS[best] if kw in t]
    confidence = min(0.4 + 0.15 * len(hits), 0.85)
    return best, confidence, [f"Kural: '{', '.join(hits)}' kelimeleri -> {best}"]


# Hayati tehlike ifadeleri: kategori ne olursa olsun aciliyet EN AZ bu değer olur
# (ör. İzmir'de yağmurda sarkan/kaçak elektrik kablosu yüzünden 2 kişi öldü)
HAYATI_TEHLIKE: dict[str, int] = {
    "sarkıyor": 5, "sarkan": 5, "kıvılcım": 5, "elektrik çarp": 5, "akım": 5, "kablo kop": 5,
    "gaz kokusu": 5, "gaz kaçağı": 5, "yangın": 5, "alev": 5,
    "balkon düş": 5, "düşmek üzere": 5, "çökmek üzere": 5, "çatlak": 4, "devrilecek": 4,
    "açık rögar": 4, "rögar kapağı": 4, "mahsur": 5,
    "silah": 5, "bıçak": 5, "kurşun": 5, "ateş ed": 5, "ateş açıl": 5,
}


# Olay tarifleri: tek kelime değil, "ne + ne oldu" birlikte aranır ("ağaç üstüne düştü" evet, "yaprak düşüyor" hayır).
# (görünen ad, en az aciliyet, sade metinde desen). Sunucudaki yedek (TriageRules.java) AYNI desenleri kullanır;
# tests/test_rules.py ikisinin aynı kaldığını kontrol eder.
TEHLIKE_OLAYLARI: list[tuple[str, int, str]] = [
    ("elektrik hattı", 5, r"\b(elektrik tel\w*|teller\w*|kablo(?!suz)\w*|elektrik dire[kg]\w*|gerilim hatti|trafo\w*)( \w+){0,3} (yerde|kop(tu|mus|uk)|sark\w*|devril(di|mis)|patla\w*|duman\w*)\b"),
    ("elektrik hattı", 5, r"\b(kopan|kopmus|kopuk|sarkan|devrilen) (elektrik|teller|kablo(?!suz))"),
    ("insan/araç üstüne düşme", 4, r"\b(ustune|uzerine|basina|kafasina|basimiza|kafamiza)( \w+){0,1} (dus(tu|uyor|ecek|mus)|devril(di|iyor|ecek|mis)|yikil(di|iyor|acak)|coktu|uctu)\b"),
    ("suya/boşluğa düşme", 5, r"\b(kuyu(ya|suna)|kanal(a|ina)|rogar\w*|dere(ye|sine)|gol(e|ete|une)|goletine|bosluga|boslugu?na|menfeze)( \w+){0,3} (dustu|dusmus)\b"),
    ("boğulma", 5, r"(?<!kokudan )(?<!tozdan )(?<!dumandan )\bbogul(uyor|du|mus|mak uzere)\b"),
    ("asansörde kalma", 4, r"\basansor(de|un icinde|umuzde)( \w+){0,2} (kald(i|ik|im|ilar)|mahsur\w*|sikis\w*)\b"),
    ("içeride/altında kalma", 5, r"(?<!karanlik )(?<!koku )(?<!cop )(?<!toz )(?<!toprak )(?<!camur )(?<!pislik )(?<!risk )\b(iceride|icinde|altinda)( \w+){0,2} (kald(i|ik|im|ilar)|sikis(ti|tik|tim|mis))\b"),
    ("yol çökmesi", 4, r"\b(yol( \w+)? (coktu|yarildi|goctu)|obruk)\b"),
    ("yapı çökmesi", 4, r"\b(bina|duvar|iskele|kopru|apartman|cati|balkon|vinc|tavan|merdiven|minare)\w*( \w+){0,1} (coktu|cokuyor|goctu|yikil(di|iyor)|devril(di|iyor)|uctu|yan yatti)\b"),
    ("acil araç geçemiyor", 5, r"\b(ambulans|itfaiye|kurtarma ekib\w*)( \w+){0,4} (gecemiyor|giremiyor|ulasamiyor|gelemiyor)\b"),
    ("trafik kazası", 4, r"^(?![\s\S]*\b(bu ay|son \w+ (ay|hafta|yil)|her gun|surekli))[\s\S]*\b(kaza(si)? (oldu|var|yapti)|takla att?(i|mis)|zincirleme kaza)\b"),
    ("yaralı var", 5, r"\byarali(lar|yiz|yim)?\b(?! (kedi|kopek|kus|hayvan))"),
    ("hayati sağlık durumu", 5, r"\b(baygin(?! numara)|bayildi|kalp krizi|nefes al(a)?m(iyor|adi)|zehirlen(di|diler|dik)|(basini|kafasini)( \w+)? (vurdu|yardi|carpti))\b"),
    ("hayvan saldırısı", 4, r"\bkope[kg]\w*( \w+){0,4} (saldir(di|iyor|dilar|iyorlar)|isir(di|mis|iyor))\b"),
    ("su baskını", 4, r"\b(su bas(ti|iyor|mis)|sel (geldi|basti|aldi)|ev\w*( \w+)? su (giriyor|doluyor|doldu)|dere( \w+)? (tasti|tasiyor))\b"),
    ("patlama", 5, r"\bpatlama (oldu|sesi)\b"),
]


def _sade(metin: str) -> str:
    """Küçük harf + Türkçe karaktersiz ("ACİL" / "acıl" -> "acil"). U+0307: "İ".lower() artığı nokta."""
    return metin.lower().replace("\u0307", "").translate(str.maketrans("çğıöşü", "cgiosu"))


# İfadeler KELİME BAŞINDAN aranır, ekler serbesttir: "okul" -> "okulun" evet, "dokuluyor" hayır.
# Aşağıdakiler başka kelimelerle karıştığı için özel yazıldı (sade metin üzerinde).
OZEL_DESENLER: dict[str, str] = {
    "kan": r"\bkan(i|li|lar|iyor\w*|ama\w*|ayan\w*)?\b",   # kanalizasyon, kanal değil
    "akım": r"\bakim(i|a|in|lar\w*)?\b",                    # bakımsız, takım değil
    "acil": r"\bacil(e|en|dir)?\b",                           # açılmıyor değil
    "kablo": r"\bkablo(?!suz)",                              # kablosuz internet değil
    "çocuk": r"\bcocu[kg]",                                  # çocuğum da sayılır
    "gaz kokusu": r"\b(dogal)?gaz kokusu",
    "gaz kaçağı": r"\b(dogal)?gaz kacagi",
}


def _geciyor(ifade: str, sade_metin: str) -> bool:
    desen = OZEL_DESENLER.get(ifade) or r"\b" + re.escape(_sade(ifade))
    return re.search(desen, sade_metin) is not None


def rule_urgency(text: str, category: str) -> tuple[int, list[str]]:
    """Kriz modu ayrıca puan eklemez: kriz kategorilerinin tabanı zaten 4-5, sıradan ihbar onların altında kalmalı."""
    t = _sade(text)
    urgency = BASE_URGENCY.get(category, 2)
    reasons = [f"Kategori taban aciliyeti: {urgency}"]
    tehlikeler = [(ifade, taban) for ifade, taban in HAYATI_TEHLIKE.items() if _geciyor(ifade, t)]
    tehlikeler += [(ad, taban) for ad, taban, desen in TEHLIKE_OLAYLARI if re.search(desen, t)]
    if tehlikeler:
        en_yuksek = max(taban for _, taban in tehlikeler)
        if en_yuksek > urgency:
            urgency = en_yuksek
            reasons.append(f"Hayati tehlike: {', '.join(dict.fromkeys(i for i, _ in tehlikeler))} (en az {en_yuksek})")
    risks = [w for w in RISK_WORDS if _geciyor(w, t)]
    if risks:
        urgency += 1
        reasons.append(f"Risk kelimeleri: {', '.join(risks)} (+1)")
    return max(1, min(urgency, 5)), reasons
