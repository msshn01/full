"""Kural tabanlı sınıflandırma ve aciliyet (model yokken ve yedek olarak).

Kategori değerleri CLAUDE.md'deki sabit listeyle AYNI olmalı.
"""

from __future__ import annotations

# Kategori -> birim
DEPARTMENTS: dict[str, str] = {
    "ALTYAPI_YOL": "Fen İşleri",
    "AYDINLATMA": "Elektrik İşleri",
    "SU_KANALIZASYON": "Su ve Kanalizasyon",
    "COP_CEVRE": "Temizlik İşleri",
    "TRAFIK": "Ulaşım / Trafik",
    "PARK_BAHCE": "Park ve Bahçeler",
    "GURULTU": "Zabıta",
    "GUVENLIK": "Zabıta / Emniyet",
    "KAR_BUZLANMA": "Fen İşleri (Karla Mücadele)",
    "SOSYAL_YARDIM": "Sosyal Yardım İşleri",
    "DIGER": "Bilgi İşlem / Yönlendirme",
    "ENKAZ": "AFAD Arama Kurtarma",
    "YARALI": "112 Acil / AFAD",
    "SU_GIDA": "AFAD Lojistik",
    "BARINMA": "AFAD Barınma",
    "ILAC_SAGLIK": "Sağlık Müdürlüğü",
    "YANGIN": "İtfaiye",
    "GAZ_KACAGI": "İtfaiye / Doğalgaz Acil",
}

# Kategori -> anahtar kelimeler (küçük harf, Türkçe)
KEYWORDS: dict[str, list[str]] = {
    "ALTYAPI_YOL": ["çukur", "asfalt", "yol", "kaldırım", "rögar", "bozuk"],
    "AYDINLATMA": ["lamba", "aydınlatma", "karanlık", "direk", "ışık"],
    "SU_KANALIZASYON": ["su", "boru", "kanalizasyon", "patla", "taşkın", "tıkan"],
    "COP_CEVRE": ["çöp", "konteyner", "pis", "koku", "atık"],
    "TRAFIK": ["trafik", "kaza", "sinyal", "park", "araç", "otobüs"],
    "PARK_BAHCE": ["park", "ağaç", "bank", "oyun alanı", "çim"],
    "GURULTU": ["gürültü", "ses", "müzik", "bağır"],
    "GUVENLIK": ["kavga", "hırsız", "şüpheli", "tehlike"],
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

# Aciliyeti yükselten risk kelimeleri
RISK_WORDS = ["çocuk", "bebek", "yaşlı", "kan", "mahsur", "gaz kokusu", "yangın", "nefes", "bilinç", "acil"]

BASE_URGENCY = {
    "ENKAZ": 5, "YARALI": 5, "YANGIN": 5, "GAZ_KACAGI": 5,
    "ILAC_SAGLIK": 4, "SU_GIDA": 4, "BARINMA": 4,
    "SU_KANALIZASYON": 3, "KAR_BUZLANMA": 3, "GUVENLIK": 3, "ALTYAPI_YOL": 3, "TRAFIK": 3,
    "SOSYAL_YARDIM": 3, "AYDINLATMA": 2, "COP_CEVRE": 2, "PARK_BAHCE": 1, "GURULTU": 1, "DIGER": 2,
}


def rule_category(text: str, mode: str) -> tuple[str, float, list[str]]:
    t = text.lower()
    allowed = CRISIS_CATEGORIES if mode == "CRISIS" else set(KEYWORDS) - CRISIS_CATEGORIES
    scores = {cat: sum(1 for kw in KEYWORDS[cat] if kw in t) for cat in allowed}
    best = max(scores, key=scores.get) if scores else "DIGER"
    if scores.get(best, 0) == 0:
        return "DIGER", 0.2, ["Kural: eşleşen anahtar kelime yok"]
    hits = [kw for kw in KEYWORDS[best] if kw in t]
    confidence = min(0.4 + 0.15 * len(hits), 0.85)
    return best, confidence, [f"Kural: '{', '.join(hits)}' kelimeleri -> {best}"]


def rule_urgency(text: str, category: str, mode: str) -> tuple[int, list[str]]:
    t = text.lower()
    urgency = BASE_URGENCY.get(category, 2)
    reasons = [f"Kategori taban aciliyeti: {urgency}"]
    risks = [w for w in RISK_WORDS if w in t]
    if risks:
        urgency += 1
        reasons.append(f"Risk kelimeleri: {', '.join(risks)} (+1)")
    if mode == "CRISIS" and urgency < 4:
        urgency += 1
        reasons.append("Kriz modu (+1)")
    return max(1, min(urgency, 5)), reasons
