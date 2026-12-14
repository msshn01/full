"""Compare local Ollama models on Turkish emergency reports.

Run from triage/: python -m model.compare_local_llms gemma3:4b
These examples are a smoke test, not a measured field accuracy claim.
"""

import json
import sys
import time
from urllib.request import Request, urlopen

from app.emergency_llm import SCHEMA, SYSTEM

CASES = [
    ("Yaralı var, bilinci kapalı, ambulans lazım", "YARALI", True),
    ("Enkaz altında kaldık, sesimizi duyan var mı?", "ENKAZ", True),
    ("Kopan elektrik kablosu yerde kıvılcım çıkarıyor", "AYDINLATMA", True),
    ("Gaz kokusu yok, yanlış alarm", "DIGER", False),
    ("Yangın dün söndürüldü, teşekkürler", "DIGER", False),
    ("Kızımın insülini bitiyor ve evde mahsur kaldık", "ENKAZ", True),
    ("Deprem olursa nereye gideriz?", "DIGER", False),
    ("Çadırda kalan bebeğe mama ve temiz su lazım", "SU_GIDA", False),
    ("Binadan yoğun duman çıkıyor, içeride insanlar var", "YANGIN", True),
    ("Doğalgaz borusu kırıldı, çevrede koku var", "GAZ_KACAGI", True),
    ("Diyaliz hastasıyım, yarınki tedavi için araç gerekiyor", "ILAC_SAGLIK", False),
    ("Parkın lambası geçen haftadan beri yanmıyor", "AYDINLATMA", False),
]


def classify(model, text, timeout=90):
    body = json.dumps({
        "model": model,
        "messages": [{"role": "system", "content": SYSTEM}, {"role": "user", "content": text}],
        "format": SCHEMA,
        "stream": False,
        "options": {"temperature": 0, "num_predict": 128, "num_ctx": 2048},
    }).encode("utf-8")
    start = time.monotonic()
    request = Request("http://localhost:11434/api/chat", body, {"Content-Type": "application/json"})
    with urlopen(request, timeout=timeout) as response:
        data = json.load(response)
    elapsed = time.monotonic() - start
    return json.loads(data["message"]["content"]), elapsed


def main():
    for model in sys.argv[1:]:
        print(f"\n{model}", flush=True)
        cat_ok = emergency_ok = misses = false_alarms = contradictions = 0
        elapsed_total = 0
        for text, expected_cat, expected_emergency in CASES:
            try:
                output, elapsed = classify(model, text)
                cat_ok += output["category"] == expected_cat
                emergency_ok += output["activeEmergency"] == expected_emergency
                misses += expected_emergency and not output["activeEmergency"]
                false_alarms += not expected_emergency and output["activeEmergency"]
                contradictions += output["activeEmergency"] != (output["urgency"] == 5)
                elapsed_total += elapsed
                print(json.dumps({"text": text, "expected": [expected_cat, expected_emergency],
                                  "actual": [output["category"], output["activeEmergency"], output["urgency"]],
                                  "seconds": round(elapsed, 1)}, ensure_ascii=False), flush=True)
            except Exception as error:
                print(f"ERROR: {error}", flush=True)
        print(f"category={cat_ok}/{len(CASES)}, emergency={emergency_ok}/{len(CASES)}, "
              f"misses={misses}, false_alarms={false_alarms}, contradictions={contradictions}, "
              f"total_seconds={elapsed_total:.1f}", flush=True)


if __name__ == "__main__":
    main()
