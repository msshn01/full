"""Aciliyet kuralı testleri. Çalıştır (triage klasöründen): python -m unittest discover tests"""

import unittest

from app.rules import rule_urgency


def aciliyet(metin, kategori="DIGER", mod="NORMAL"):
    return rule_urgency(metin, kategori, mod)[0]


class YanlisEslesme(unittest.TestCase):
    def test_baska_kelimenin_icindeki_ifade_sayilmaz(self):
        for metin, kategori, beklenen in [
            ("parktaki çimler bakımsız", "PARK_BAHCE", 1),
            ("aracımın ön takımı dağıldı", "ALTYAPI_YOL", 3),
            ("kanalizasyon kokuyor", "SU_KANALIZASYON", 3),
            ("sulama kanalı tıkanmış", "SU_KANALIZASYON", 3),
            ("dükkanların önü pis", "COP_CEVRE", 2),
            ("çöp kapağı açılmıyor", "COP_CEVRE", 2),
            ("molozlar dokuluyor", "COP_CEVRE", 2),
            ("parkta kablosuz internet yok", "PARK_BAHCE", 1),
        ]:
            with self.subTest(metin):
                self.assertEqual(aciliyet(metin, kategori), beklenen)


class GercekTehlike(unittest.TestCase):
    def test_hayati_tehlike_en_az_5(self):
        for metin in [
            "direkten kablo sarkıyor", "DİREKTEN KABLO SARKIYOR", "direkten kablo sarkiyor",
            "direkte elektrik akımı var", "binada doğalgaz kokusu var", "gaz kacagi var",
            "balkon düşmek üzere", "konteynerden alevler çıkıyor",
            "parkta bıçaklı kavga var", "silah sesi duyduk", "sokakta ates ediyorlar",
        ]:
            with self.subTest(metin):
                self.assertEqual(aciliyet(metin), 5)

    def test_risk_kelimesi_bir_artirir(self):
        for metin in ["her yerde kan var", "başı kanıyor", "kanaması durmuyor", "ACİL gelin", "acilen gelin", "annemi acile kaldırdık",
                      "çocuğum düştü", "cocuk dustu", "okulun önü"]:
            with self.subTest(metin):
                self.assertEqual(aciliyet(metin), 3)


if __name__ == "__main__":
    unittest.main()
