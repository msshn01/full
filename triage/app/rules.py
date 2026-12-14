"""Kural tabanlı sınıflandırma ve aciliyet (model yokken ve yedek olarak).

Kategori değerleri CLAUDE.md'deki sabit listeyle AYNI olmalı.
"""

from __future__ import annotations

# Kategori -> birim (tek kaynak: model/kategoriler.py)
from model.kategoriler import DEPARTMENTS, moda_uygun  # noqa: E402

# Kategori -> anahtar kelimeler (küçük harf, Türkçe)
KEYWORDS: dict[str, list[str]] = {
    "ALTYAPI_YOL": ["çukur", "asfalt", "yol", "kaldırım", "rögar", "bozuk"],
    "AYDINLATMA": ["lamba", "aydınlatma", "karanlık", "ışık", "yanmıyor"],
    "ELEKTRIK_TEHLIKE": ["kablo", "sarkı", "kıvılcım", "elektrik", "pano", "çarp", "trafo", "direk"],
    "YAPI_TEHLIKE": ["çatlak", "balkon", "cephe", "metruk", "duvar", "sıva", "istinat"],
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
# Not: YANGIN ve GAZ_KACAGI her iki modda da seçilebilir (bkz. model/kategoriler.py -> moda_uygun)

# Aciliyeti yükselten risk kelimeleri
RISK_WORDS = ["çocuk", "bebek", "yaşlı", "kan", "mahsur", "gaz kokusu", "yangın", "nefes", "bilinç", "acil",
              "kıvılcım", "sarkıyor", "yağmur", "çarptı", "düşmek üzere", "okul"]

BASE_URGENCY = {
    "ENKAZ": 5, "YARALI": 5, "YANGIN": 5, "GAZ_KACAGI": 5,
    "ILAC_SAGLIK": 4, "SU_GIDA": 4, "BARINMA": 4,
    "SU_KANALIZASYON": 3, "KAR_BUZLANMA": 3, "GUVENLIK": 3, "ALTYAPI_YOL": 3, "TRAFIK": 3,
    "SOSYAL_YARDIM": 3, "AYDINLATMA": 2, "ELEKTRIK_TEHLIKE": 5, "YAPI_TEHLIKE": 4, "COP_CEVRE": 2, "PARK_BAHCE": 1, "GURULTU": 1, "DIGER": 2,
}


def rule_category(text: str, mode: str) -> tuple[str, float, list[str]]:
    t = text.lower()
    allowed = {cat for cat in KEYWORDS if moda_uygun(cat, mode)}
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
