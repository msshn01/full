"""Triyaj sınıflandırıcısı (sahibi: İzzet): iki modelin ortak kararı.

1. Harf/kelime modeli: TF-IDF + LogisticRegression. Yazım hatasına dayanıklı ("yanmiyo", "cukurr").
2. Anlam modeli: intfloat/multilingual-e5-base cümle vektörü + bizim eğittiğimiz LogisticRegression.
   "Telefonumu kapıp kaçtı" ile "hırsızlık" arasındaki anlam yakınlığını yakalar.
Sonuç: iki olasılığın geometrik ortalaması.

Dil modeli bilgisayarda çalışır, veri dışarı çıkmaz. Bir kez indirilir (~1,1 GB), repoya konmaz:
    python -m model.hibrit
İndirilmemişse servis çökmez, yalnızca harf/kelime modeliyle devam eder.
"""
import logging
import os

import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.pipeline import make_pipeline, make_union
from sklearn.preprocessing import StandardScaler

from model.cogalt import cogalt

DIL_MODELI = "intfloat/multilingual-e5-base"
_kodlayici = None
_kodlayici_error = None


def kodlayici_yukle(indir=False):
    global _kodlayici, _kodlayici_error
    if _kodlayici is None:
        if _kodlayici_error is not None and not indir:
            raise _kodlayici_error
        try:
            if not indir:
                os.environ.setdefault("HF_HUB_OFFLINE", "1")
                from huggingface_hub import try_to_load_from_cache
                if not isinstance(try_to_load_from_cache(DIL_MODELI, "config.json"), str):
                    raise FileNotFoundError(f"{DIL_MODELI} yerel önbellekte yok")
            from sentence_transformers import SentenceTransformer
            _kodlayici = SentenceTransformer(DIL_MODELI, device="cpu", local_files_only=not indir)
        except Exception as error:
            _kodlayici_error = error
            raise
    return _kodlayici


def vektorler(metinler):
    return kodlayici_yukle().encode([f"query: {m}" for m in metinler], normalize_embeddings=True)


def sade(metin):
    return metin.replace("İ", "i").replace("I", "ı").lower().translate(str.maketrans("çğıöşüâî", "cgiosuai"))


class HibritModel:
    def fit(self, metinler, etiketler, vektor=None):
        """vektor: önceden hesaplanmış cümle vektörleri (çapraz doğrulamada zaman kazandırır)."""
        vektor = vektorler(metinler) if vektor is None else vektor
        self.anlam = make_pipeline(
            StandardScaler(), LogisticRegression(max_iter=3000, C=0.003, class_weight="balanced"))
        self.anlam.fit(vektor, etiketler)
        # Veri çoğaltma (yazım hatası, kısaltma) yalnızca harf modeline gerekir
        self.harf = make_pipeline(
            make_union(
                TfidfVectorizer(preprocessor=sade, analyzer="char_wb", ngram_range=(2, 5), sublinear_tf=True, min_df=2),
                TfidfVectorizer(preprocessor=sade, ngram_range=(1, 2), sublinear_tf=True)),
            LogisticRegression(max_iter=3000, C=5, class_weight="balanced"))
        self.harf.fit(*cogalt(metinler, etiketler))
        self.classes_ = self.harf.classes_
        return self

    def predict_proba(self, metinler, vektor=None):
        harf = self.harf.predict_proba(metinler)
        try:
            vektor = vektorler(metinler) if vektor is None else vektor
        except Exception as hata:  # dil modeli yok ya da açılamadı: demo çökmesin
            logging.warning("Dil modeli kullanılamıyor, yalnızca harf modeli çalışıyor: %s", hata)
            return harf
        p = np.sqrt(harf * self.anlam.predict_proba(vektor))
        return p / p.sum(axis=1, keepdims=True)


if __name__ == "__main__":
    kodlayici_yukle(indir=True)
    print(f"{DIL_MODELI} hazır, artık internetsiz çalışır.")
