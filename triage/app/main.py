"""İhbar triyaj servisi (sahibi: İzzet).

Sözleşme (bkz. CLAUDE.md -> "İhbar triyajı"):
    POST /triage  { text, imageUrl?, lat?, lng?, mode }  ->  { category, urgency, department, confidence, reasons[] }
    GET  /health  ->  { status: "ok", model: bool }

Şu an: model dosyası yoksa anahtar kelime kurallarıyla çalışır (iskelet / yedek).
Model eğitilince: model/train.py -> model/triage_model.joblib kaydedilir, burada otomatik yüklenir.
"""

from __future__ import annotations

from pathlib import Path
from typing import Literal

from fastapi import FastAPI
from pydantic import BaseModel, Field

from model.kategoriler import moda_uygun

from .rules import DEPARTMENTS, rule_category, rule_urgency

MODEL_PATH = Path(__file__).resolve().parent.parent / "model" / "triage_model.joblib"

app = FastAPI(title="ŞehirAsistan Triyaj Servisi", version="0.1.0")


class TriageRequest(BaseModel):
    text: str = Field(..., min_length=1)
    imageUrl: str | None = None
    lat: float | None = None
    lng: float | None = None
    mode: Literal["NORMAL", "CRISIS"] = "NORMAL"


class TriageResponse(BaseModel):
    category: str
    urgency: int = Field(..., ge=1, le=5)
    department: str
    confidence: float = Field(..., ge=0.0, le=1.0)
    reasons: list[str]


def _load_model():
    if not MODEL_PATH.exists():
        return None
    import joblib  # sadece model varsa gerekir

    model = joblib.load(MODEL_PATH)
    model.predict_proba(["ısınma"])  # dil modeli açılışta yüklensin, ilk ihbar beklemesin
    return model


_model = _load_model()


@app.get("/health")
def health() -> dict:
    return {"status": "ok", "model": _model is not None}


@app.post("/triage", response_model=TriageResponse)
def triage(req: TriageRequest) -> TriageResponse:
    reasons: list[str] = []

    if _model is not None:
        probs = _model.predict_proba([req.text])[0]
        # Moda uymayan kategorileri ele (NORMAL modda ENKAZ seçilmesin, tersi de)
        uygun = [(float(p), str(c)) for p, c in zip(probs, _model.classes_) if moda_uygun(str(c), req.mode)]
        toplam = sum(p for p, _ in uygun) or 1.0
        confidence, category = max(uygun)
        confidence /= toplam
        reasons.append(f"Model tahmini: {category} (%{confidence * 100:.0f} güven)")
    else:
        category, confidence, rule_reasons = rule_category(req.text, req.mode)
        reasons.extend(rule_reasons)

    urgency, urgency_reasons = rule_urgency(req.text, category, req.mode)
    reasons.extend(urgency_reasons)

    return TriageResponse(
        category=category,
        urgency=urgency,
        department=DEPARTMENTS.get(category, "Bilgi İşlem / Yönlendirme"),
        confidence=round(confidence, 3),
        reasons=reasons,
    )
