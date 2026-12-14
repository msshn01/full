package com.bonanzasoft.sehir.report;

import java.util.Locale;
import java.util.Optional;

/**
 * Sabit kategori listesi (CLAUDE.md) ve sorumlu birimler.
 * Python tarafındaki karşılığı: {@code triage/model/kategoriler.py}. İkisi aynı olmalı.
 */
public enum ReportCategory {
    ALTYAPI_YOL(Scope.NORMAL, 3, "Belediye - Fen İşleri",
            "Yolda çukur, bozuk asfalt, kırık kaldırım, yol çökmesi, engelli rampası sorunu"),
    AYDINLATMA(Scope.NORMAL, 2, "Aras EDAŞ (Alo 186)",
            "Yanmayan sokak lambası, karanlık sokak; ayrıca sarkan veya kopmuş elektrik kablosu, kapağı açık direk, kıvılcım"),
    SU_KANALIZASYON(Scope.NORMAL, 3, "Belediye - Su ve Kanalizasyon",
            "Su kesintisi, boru patlaması, kanalizasyon taşması, tıkalı mazgal, açık rögar, su baskını"),
    COP_CEVRE(Scope.NORMAL, 2, "Belediye - Temizlik İşleri",
            "Toplanmayan çöp, taşan konteyner, moloz ve hafriyat dökülmesi, kötü koku, çevre kirliliği"),
    TRAFIK(Scope.NORMAL, 3, "Belediye - Ulaşım Hizmetleri",
            "Arızalı trafik ışığı, devrilmiş tabela, silinmiş yaya geçidi, tehlikeli kavşak, durak sorunu"),
    PARK_BAHCE(Scope.NORMAL, 1, "Belediye - Park ve Bahçeler",
            "Kırık oyun parkı, devrilmek üzere olan ağaç, budanmamış dal, bakımsız yeşil alan"),
    GURULTU(Scope.NORMAL, 1, "Belediye - Zabıta",
            "Gece gürültüsü, yüksek sesli müzik, inşaat gürültüsü"),
    GUVENLIK(Scope.NORMAL, 3, "Zabıta / Emniyet (155)",
            "Şüpheli kişi, kavga, hırsızlık, saldırgan köpek sürüsü, terk edilmiş tehlikeli bina, çatlak duvar, düşmek üzere olan balkon"),
    CEVRE_DUZENI(Scope.NORMAL, 2, "Belediye - Zabıta",
            "Kaldırım işgali (masa, tezgâh, tabela), seyyar satıcı, izinsiz afiş veya büfe, terk edilmiş hurda araç"),
    KAR_BUZLANMA(Scope.NORMAL, 3, "Belediye - Fen İşleri (Karla Mücadele)",
            "Kar küremesi yapılmamış yol, buzlanma, tuzlama ihtiyacı, kardan kapanan sokak"),
    SOSYAL_YARDIM(Scope.NORMAL, 3, "Belediye - Sosyal Yardım İşleri",
            "Yaşlıya market alışverişi, yalnız yaşayan hasta, ihtiyaç sahibi aile, kapı önü kar küreme yardımı"),
    DIGER(Scope.NORMAL, 2, "Beyaz Masa (Alo 153)",
            "Şikayet olmayan ya da başka kategoriye girmeyen mesaj: teşekkür, soru, reklam, anlamsız metin"),

    GAZ_KACAGI(Scope.BOTH, 5, "Doğalgaz Acil (187)",
            "Gaz kokusu, gaz kaçağı, hasarlı doğalgaz borusu veya kutusu"),
    YANGIN(Scope.BOTH, 5, "İtfaiye (112)",
            "Yangın, duman, konteyner yanması, bacadan alev"),

    ENKAZ(Scope.CRISIS, 5, "AFAD - Arama Kurtarma",
            "Enkaz altında kalan insanlar, ses gelen bina, çöken yapı, mahsur kalanlar"),
    YARALI(Scope.CRISIS, 5, "112 Acil Sağlık",
            "Yaralı, kanaması olan, kırığı olan, bilinci kapalı kişi"),
    SU_GIDA(Scope.CRISIS, 4, "AFAD / Kızılay",
            "Afet sonrası su, gıda, bebek maması ihtiyacı"),
    BARINMA(Scope.CRISIS, 4, "AFAD - Barınma",
            "Afet sonrası çadır, battaniye, ısınma, sokakta kalma"),
    ILAC_SAGLIK(Scope.CRISIS, 4, "İl Sağlık Müdürlüğü / 112",
            "Afet sonrası kronik hasta ilacı (insülin, kalp), diyaliz, hamile, oksijen ihtiyacı");

    private enum Scope { NORMAL, CRISIS, BOTH }

    private final Scope scope;
    private final int baseUrgency;
    private final String department;
    private final String hint;

    ReportCategory(Scope scope, int baseUrgency, String department, String hint) {
        this.scope = scope;
        this.baseUrgency = baseUrgency;
        this.department = department;
        this.hint = hint;
    }

    public int baseUrgency() {
        return baseUrgency;
    }

    public String department() {
        return department;
    }

    /** LLM'e verilen kısa tanım. */
    public String hint() {
        return hint;
    }

    /** Normal modda kriz kategorisi seçilmez. Kriz modunda hepsi serbest: deprem günü de çukur ihbarı gelebilir. */
    public boolean allowedIn(boolean crisis) {
        return crisis || scope != Scope.CRISIS;
    }

    /** Can güvenliğiyle ilgili kategori (kriz kategorileri, yangın, gaz). */
    public boolean critical() {
        return scope != Scope.NORMAL;
    }

    public static Optional<ReportCategory> parse(String value) {
        if (value == null || value.isBlank()) {
            return Optional.empty();
        }
        try {
            return Optional.of(valueOf(value.strip().toUpperCase(Locale.ROOT)));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
    }
}
