"""Local Ollama classification for emergency reports."""

from __future__ import annotations

import json
import os
import re
from dataclasses import dataclass
from urllib.request import Request, urlopen

from model.kategoriler import KATEGORILER


SYSTEM = """Türkçe acil durum ihbarlarını sınıflandıran bir yardımcısın.
Yalnızca mesajdaki ŞU ANDA var olan durumu değerlendir. Geçmişte bitmiş, açıkça olumsuzlanan
ve varsayımsal olayları aktif tehlike sayma. Birden fazla sorun varsa en hayati olanı ana
kategori seç. Uygulama modu kategori seçimini kısıtlamaz. Metinde olmayan bilgiyi ekleme.
Kategori kodları ve anlamları: """ + json.dumps(
    {code: item["aciklama"] for code, item in KATEGORILER.items()}, ensure_ascii=False
) + """
urgency: 5=can güvenliğine anlık tehdit veya kurtarma/ambulans/itfaiye/gaz ekibi;
4=ciddi ama anlık can tehdidi belirsiz; 3=yakın zamanda müdahale;
2=rutin sorun; 1=aktif sorun yok.
activeEmergency yalnızca şu anda acil müdahale gerektiren durumda true.
reason kısa ve mesajdan kanıta dayalı olsun. JSON dışında metin yazma."""

SCHEMA = {
    "type": "object",
    "properties": {
        "category": {"type": "string", "enum": list(KATEGORILER)},
        "urgency": {"type": "integer", "minimum": 1, "maximum": 5},
        "activeEmergency": {"type": "boolean"},
        "reason": {"type": "string"},
    },
    "required": ["category", "urgency", "activeEmergency", "reason"],
    "additionalProperties": False,
}


@dataclass(frozen=True)
class EmergencyDecision:
    category: str
    urgency: int
    active: bool
    reason: str
    model: str


def potential_emergency(text: str) -> bool:
    """Broad trigger; the LLM decides whether a mention is current or negated."""
    plain = text.casefold().replace("\u0307", "").translate(str.maketrans("çğıöşü", "cgiosu"))
    return bool(re.search(
        r"yaral|ambulans|bilinc|nefes|mahsur|enkaz|gocuk|yangin|alev|duman|gaz kok|gaz kac|"
        r"kivilcim|elektrik carp|kablo kop|silah|bicak|coktu|cokme", plain
    ))


def hypothetical_question(text: str) -> bool:
    """Keep plain preparedness questions out of the incident queue."""
    plain = text.casefold().replace("\u0307", "").translate(str.maketrans("çğıöşü", "cgiosu"))
    return ("?" in plain and bool(re.search(r"\b(olursa|olsa|oldugunda)\b", plain))
            and not bool(re.search(r"\b(var|basladi|coktu|yaralandi|mahsur kaldik)\b", plain)))


def explicitly_resolved(text: str) -> bool:
    plain = text.casefold().replace("\u0307", "").translate(str.maketrans("çğıöşü", "cgiosu"))
    return bool(re.search(r"\byanlis alarm\b|\bsonduruldu\b|\bgiderildi\b", plain))


def classify(text: str) -> EmergencyDecision:
    model = os.getenv("EMERGENCY_LLM_MODEL", "gemma3:4b")
    base_url = os.getenv("OLLAMA_BASE_URL", "http://localhost:11434").rstrip("/")
    # Spring bu servisi en fazla 10 sn bekler (TriageClient.READ_TIMEOUT). Daha uzun beklersek
    # Spring bağlantıyı keser ve Gemma'nın kararı hiç kullanılmaz; o yüzden süre bundan kısa.
    timeout = float(os.getenv("EMERGENCY_LLM_TIMEOUT", "7"))
    body = json.dumps({
        "model": model,
        "messages": [{"role": "system", "content": SYSTEM}, {"role": "user", "content": text}],
        "format": SCHEMA,
        "stream": False,
        "keep_alive": os.getenv("EMERGENCY_LLM_KEEP_ALIVE", "30m"),
        "options": {"temperature": 0, "num_predict": 128, "num_ctx": 2048},
    }, ensure_ascii=False).encode("utf-8")
    request = Request(base_url + "/api/chat", body, {"Content-Type": "application/json"})
    with urlopen(request, timeout=timeout) as response:
        raw = json.load(response)
    result = json.loads(raw["message"]["content"])
    category = result["category"]
    urgency = result["urgency"]
    active = result["activeEmergency"]
    reason = result["reason"]
    if (category not in KATEGORILER or type(urgency) is not int or not 1 <= urgency <= 5
            or type(active) is not bool or not isinstance(reason, str) or not reason.strip()):
        raise ValueError("Ollama geçersiz triyaj sonucu döndürdü")
    return EmergencyDecision(category, urgency, active, reason.strip(), model)
