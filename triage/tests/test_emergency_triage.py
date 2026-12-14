"""Safety-critical routing and fallback behavior; no Ollama server required."""

import unittest
from unittest.mock import patch

from app.emergency_llm import EmergencyDecision
from app.main import TriageRequest, triage


class EmergencyTriageTest(unittest.TestCase):
    def test_normal_mode_does_not_hide_injury(self):
        decision = EmergencyDecision("YARALI", 5, True, "Bilinci kapalı", "test-model")
        with patch("app.main.llm_classify", return_value=decision):
            result = triage(TriageRequest(text="Bilinci kapalı yaralı var, ambulans lazım"))
        self.assertEqual((result.category, result.urgency, result.source), ("YARALI", 5, "LLM"))
        self.assertTrue(result.reviewRequired)

    def test_negated_hazard_can_be_dismissed(self):
        decision = EmergencyDecision("GAZ_KACAGI", 2, False, "Gaz kokusu olmadığı bildiriliyor", "test-model")
        with patch("app.main.llm_classify", return_value=decision):
            result = triage(TriageRequest(text="Gaz kokusu yok, yanlış alarm", mode="CRISIS"))
        self.assertEqual((result.category, result.urgency), ("DIGER", 1))
        self.assertFalse(result.reviewRequired)

    def test_model_failure_returns_reviewable_rules_result(self):
        with patch("app.main.llm_classify", side_effect=TimeoutError("offline")):
            result = triage(TriageRequest(text="Yaralı var, ambulans lazım", mode="NORMAL"))
        self.assertEqual(result.source, "RULES")
        self.assertEqual(result.category, "YARALI")
        self.assertTrue(result.reviewRequired)

    def test_pure_hypothetical_question_never_reaches_llm(self):
        with patch("app.main.llm_classify") as llm:
            result = triage(TriageRequest(text="Deprem olursa nereye gideriz?", mode="CRISIS"))
        llm.assert_not_called()
        self.assertEqual((result.category, result.urgency), ("DIGER", 1))


if __name__ == "__main__":
    unittest.main()
