package com.bonanzasoft.sehir.report;

import java.util.Locale;
import java.util.Optional;

/**
 * Sabit kategori listesi (CLAUDE.md) ve sorumlu birimler.
 * Python tarafındaki karşılığı: {@code triage/model/kategoriler.py}. İkisi aynı olmalı.
 */
public enum ReportCategory {
    ALTYAPI_YOL(Scope.NORMAL, 3, "Belediye - Fen İşleri", "yolda çukur, bozuk asfalt, kırık kaldırım, yol çökmesi"),
    AYDINLATMA(Scope.NORMAL, 2, "Aras EDAŞ (Alo 186)", "yanmayan sokak lambası, sarkan veya kopmuş elektrik kablosu"),
    SU_KANALIZASYON(Scope.NORMAL, 3, "Belediye - Su ve Kanalizasyon", "su kesintisi, boru patlaması, kanalizasyon taşması, açık rögar, su baskını"),
    COP_CEVRE(Scope.NORMAL, 2, "Belediye - Temizlik İşleri", "toplanmayan çöp, moloz, kötü koku, çevre kirliliği"),
    TRAFIK(Scope.NORMAL, 3, "Belediye - Ulaşım Hizmetleri", "arızalı trafik ışığı, tehlikeli kavşak, durak sorunu"),
    PARK_BAHCE(Scope.NORMAL, 1, "Belediye - Park ve Bahçeler", "kırık oyun parkı, devrilen ağaç, budanmamış dal"),
    GURULTU(Scope.NORMAL, 1, "Belediye - Zabıta", "gece gürültüsü, yüksek sesli müzik, inşaat gürültüsü"),
    GUVENLIK(Scope.NORMAL, 3, "Zabıta / Emniyet (155)", "kavga, hırsızlık, saldırgan köpek, tehlikeli bina, düşmek üzere olan balkon"),
    CEVRE_DUZENI(Scope.NORMAL, 2, "Belediye - Zabıta", "kaldırım işgali, seyyar satıcı, izinsiz afiş, terk edilmiş hurda araç"),
    KAR_BUZLANMA(Scope.NORMAL, 3, "Belediye - Fen İşleri (Karla Mücadele)", "küremesi yapılmamış yol, buzlanma, saçak buzu"),
    SOSYAL_YARDIM(Scope.NORMAL, 3, "Belediye - Sosyal Yardım İşleri", "yaşlıya alışveriş, ihtiyaç sahibi aile"),
    DIGER(Scope.NORMAL, 2, "Beyaz Masa (Alo 153)", "başka kategoriye girmeyen mesaj"),

    GAZ_KACAGI(Scope.BOTH, 5, "Doğalgaz Acil (187)", "gaz kokusu, gaz kaçağı"),
    YANGIN(Scope.BOTH, 5, "İtfaiye (112)", "yangın, duman, alev"),

    ENKAZ(Scope.CRISIS, 5, "AFAD - Arama Kurtarma", "enkaz altında kalanlar, çöken yapı, mahsur kalanlar"),
    YARALI(Scope.CRISIS, 5, "112 Acil Sağlık", "yaralı, kanaması olan, bilinci kapalı kişi"),
    SU_GIDA(Scope.CRISIS, 4, "AFAD / Kızılay", "afet sonrası su, gıda, mama ihtiyacı"),
    BARINMA(Scope.CRISIS, 4, "AFAD - Barınma", "çadır, battaniye, ısınma ihtiyacı"),
    ILAC_SAGLIK(Scope.CRISIS, 4, "İl Sağlık Müdürlüğü / 112", "kronik hasta ilacı, diyaliz, hamile, oksijen");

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

    /** Normal modda kriz kategorisi, kriz modunda normal kategori seçilmez. Yangın ve gaz her ikisinde de var. */
    public boolean allowedIn(boolean crisis) {
        return scope == Scope.BOTH || (scope == Scope.CRISIS) == crisis;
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
