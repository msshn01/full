"""Aciliyet kuralı testleri. Çalıştır (triage klasöründen): python -m unittest discover tests"""

import unittest
from pathlib import Path

from app.rules import TEHLIKE_OLAYLARI, rule_urgency
from model.kategoriler import moda_uygun

YEDEK_KURALLAR = (Path(__file__).resolve().parents[2]
                  / "server/src/main/java/com/bonanzasoft/sehir/report/TriageRules.java")


def aciliyet(metin, kategori="DIGER"):
    return rule_urgency(metin, kategori)[0]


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


class TehlikeOlaylari(unittest.TestCase):
    def test_olay_kategorinin_dusuk_tabanini_yukseltir(self):
        for metin, kategori, en_az in [
            ("Elektrik direği devrildi teller yerde", "AYDINLATMA", 5),
            ("Fırtınada ağaç devrildi arabanın üstüne düştü", "PARK_BAHCE", 4),
            ("Asansörde kaldık kimse gelmiyor", "GUVENLIK", 4),
            ("Çocuk kuyuya düştü", "DIGER", 5),
            ("İnşaatın iskelesi çöktü", "GUVENLIK", 4),
            ("Yol çöktü ambulans geçemiyor", "ALTYAPI_YOL", 5),
        ]:
            with self.subTest(metin):
                self.assertGreaterEqual(aciliyet(metin, kategori), en_az)

    def test_benzer_siradan_mesaj_yukselmez(self):
        for metin, kategori, beklenen in [
            ("Ağaçtan yapraklar düşüyor", "PARK_BAHCE", 1),
            ("Toz toprak içinde kaldık", "COP_CEVRE", 2),
            ("Bu ay üçüncü kaza oldu, ışık istiyoruz", "TRAFIK", 3),
            ("Asansör çalışmıyor", "DIGER", 2),
            ("Yolda çukur var", "ALTYAPI_YOL", 3),
            ("Bankın tahtası çökmüş", "PARK_BAHCE", 1),
        ]:
            with self.subTest(metin):
                self.assertEqual(aciliyet(metin, kategori), beklenen)

    def test_sunucudaki_yedek_kurallar_ayni(self):
        java = YEDEK_KURALLAR.read_text(encoding="utf-8")
        for ad, en_az, desen in TEHLIKE_OLAYLARI:
            with self.subTest(ad):
                self.assertIn(f'new Danger("{ad}", {en_az}, Pattern.compile(', java)
                self.assertIn('"' + desen.replace("\\", "\\\\") + '"', java)


class KrizModu(unittest.TestCase):
    def test_kriz_modunda_siradan_ihbar_da_secilebilir(self):
        self.assertTrue(moda_uygun("ALTYAPI_YOL", "CRISIS"))
        self.assertTrue(moda_uygun("ENKAZ", "CRISIS"))
        self.assertFalse(moda_uygun("ENKAZ", "NORMAL"))


if __name__ == "__main__":
    unittest.main()
