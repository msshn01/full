"""İhbar triyaj servisi.

Sözleşme (bkz. CLAUDE.md -> "İhbar triyajı"):
    POST /triage  { text, imageUrl?, lat?, lng?, mode }  ->  { category, urgency, department, confidence, reasons[] }
    GET  /health  ->  { status: "ok", model: bool }

Kriz modu ve tehlike içeren mesajlar yerel Ollama modeline gider; normal ihbarlar
eğitilmiş sınıflandırıcıyı kullanır. Her iki yolun kurallı yedeği vardır.
"""

from __future__ import annotations

from pathlib import Path
from typing import Literal
import logging
import os

from fastapi import FastAPI
from pydantic import BaseModel, Field

from model.kategoriler import moda_uygun

from .emergency_llm import classify as llm_classify, explicitly_resolved, hypothetical_question, potential_emergency
from .rules import DEPARTMENTS, rule_category, rule_urgency

MODEL_PATH = Path(__file__).resolve().parent.parent / "model" / "triage_model.joblib"

app = FastAPI(title="ŞehirAsistan Triyaj Servisi", version="0.1.0")
log = logging.getLogger(__name__)


class TriageRequest(BaseModel):
    text: str = Field(..., min_length=1)
    imageUrl: str | None = None
    lat: float | None = None
    lng: float | None = None
    mode: Literal["NORMAL", "CRISIS"] = "NORMAL"
    emergency: bool = False


class TriageResponse(BaseModel):
    category: str
    urgency: int = Field(..., ge=1, le=5)
    department: str
    confidence: float = Field(..., ge=0.0, le=1.0)
    reasons: list[str]
    source: Literal["MODEL", "LLM", "RULES"]
    reviewRequired: bool = False


def _load_model():
    if not MODEL_PATH.exists():
        return None
    import joblib  # sadece model varsa gerekir

    try:
        model = joblib.load(MODEL_PATH)
        model.predict_proba(["ısınma"])  # ilk ihbar soğuk başlangıç beklemesin
        return model
    except Exception as error:
        log.warning("Triyaj modeli açılamadı, yedek akış kullanılacak: %s", error)
        return None


_model = _load_model()


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "model": _model is not None,
            "emergencyModel": os.getenv("EMERGENCY_LLM_MODEL", "gemma3:4b")}


@app.post("/triage", response_model=TriageResponse)
def triage(req: TriageRequest) -> TriageResponse:
    reasons: list[str] = []
    if hypothetical_question(req.text):
        return TriageResponse(category="DIGER", urgency=1, department=DEPARTMENTS["DIGER"],
                              confidence=0.0, reasons=["Varsayımsal bilgi sorusu; aktif olay bildirilmedi"],
                              source="RULES")
    emergency_path = req.mode == "CRISIS" or req.emergency or potential_emergency(req.text)

    if emergency_path:
        try:
            decision = llm_classify(req.text)
            cleared = not decision.active and decision.urgency <= 2 and explicitly_resolved(req.text)
            category = "DIGER" if cleared else decision.category
            urgency = max(decision.urgency, 4) if decision.active else decision.urgency
            if cleared:
                urgency = 1
            inconsistent = decision.active != (decision.urgency == 5)
            return TriageResponse(
                category=category,
                urgency=urgency,
                department=DEPARTMENTS[category],
                confidence=0.0,  # Üretici modelin olasılığı kalibre edilmemiştir.
                reasons=[f"Yerel model: {decision.model}", decision.reason,
                         *(["Olayın kapandığı açıkça bildirildi"] if cleared else []),
                         *(["Modelin aciliyet ve aktif olay kararları çelişti; insan kontrolü gerekli"]
                           if inconsistent else [])],
                source="LLM",
                reviewRequired=decision.active or urgency >= 4 or inconsistent,
            )
        except Exception as error:
            log.warning("Acil durum modeli kullanılamadı, kurallara geçiliyor: %s", error)
            category, confidence, rule_reasons = rule_category(req.text, "ANY")
            urgency, urgency_reasons = rule_urgency(req.text, category, req.mode)
            return TriageResponse(
                category=category,
                urgency=urgency,
                department=DEPARTMENTS.get(category, "Bilgi İşlem / Yönlendirme"),
                confidence=round(confidence, 3),
                reasons=["Yerel model kullanılamadı; insan kontrolü gerekli", *rule_reasons, *urgency_reasons],
                source="RULES",
                reviewRequired=True,
            )

    if _model is not None:
        probs = _model.predict_proba([req.text])[0]
        # Moda uymayan kategorileri ele (NORMAL modda ENKAZ seçilmesin, tersi de)
        uygun = [(float(p), str(c)) for p, c in zip(probs, _model.classes_) if moda_uygun(str(c), req.mode)]
        toplam = sum(p for p, _ in uygun) or 1.0
        confidence, category = max(uygun)
        confidence /= toplam
        reasons.append(f"Model tahmini: {category} (%{confidence * 100:.0f} güven)")
        source = "MODEL"
    else:
        category, confidence, rule_reasons = rule_category(req.text, req.mode)
        reasons.extend(rule_reasons)
        source = "RULES"

    urgency, urgency_reasons = rule_urgency(req.text, category, req.mode)
    reasons.extend(urgency_reasons)

    return TriageResponse(
        category=category,
        urgency=urgency,
        department=DEPARTMENTS.get(category, "Bilgi İşlem / Yönlendirme"),
        confidence=round(confidence, 3),
        reasons=reasons,
        source=source,
        reviewRequired=urgency >= 4,
    )
