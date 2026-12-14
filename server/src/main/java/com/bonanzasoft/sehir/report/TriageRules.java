package com.bonanzasoft.sehir.report;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.regex.Pattern;

/**
 * Zincirin son halkası: Python ve LLM yokken anahtar kelime kuralları. Dış bağımlılığı yoktur, her zaman cevap verir.
 * Desenler Türkçe karaktersiz küçük harfli metinde, kelime başından aranır ("kanalizasyon" içinde "kan" bulunmaz).
 */
final class TriageRules {

    private static final Map<ReportCategory, Pattern> KEYWORDS = new LinkedHashMap<>();

    static {
        // Eşitlikte önce yazılan kazanır: tehlikeli olanlar üstte.
        put(ReportCategory.YANGIN, "yangin|alev|duman|yaniyor");
        put(ReportCategory.GAZ_KACAGI, "gaz\\b|gaz kacagi|dogalgaz");
        put(ReportCategory.ENKAZ, "enkaz|gocuk|mahsur|yikil|altinda");
        put(ReportCategory.YARALI, "yarali|kaniyor|kanama|kirik|bilinc|nefes");
        put(ReportCategory.ILAC_SAGLIK, "ilac|insulin|hasta|doktor|diyaliz|hamile|oksijen");
        put(ReportCategory.BARINMA, "cadir|barinma|battaniye|soguk|evsiz|disarida");
        put(ReportCategory.SU_GIDA, "su\\b|suyu|susuz|gida|yemek|aciz|mama|ekmek");
        put(ReportCategory.KAR_BUZLANMA, "kar\\b|kardan|buz|kaygan|tuzlama");
        put(ReportCategory.AYDINLATMA, "lamba|aydinlatma|karanlik|yanmiyor|kablo|kivilcim|elektrik|direk|direg");
        put(ReportCategory.SU_KANALIZASYON, "su\\b|suyu|sular|boru|kanalizasyon|patla|taskin|tikan|rogar|mazgal");
        put(ReportCategory.COP_CEVRE, "cop\\b|copl|copu|copler|konteyner|pis|koku|atik|moloz");
        put(ReportCategory.TRAFIK, "trafik|kaza|sinyal|otobus|kavsak|durak|durag");
        put(ReportCategory.GUVENLIK, "kavga|hirsiz|supheli|tehlike|catlak|balkon|metruk|silah|bicak|kopek");
        put(ReportCategory.CEVRE_DUZENI, "isgal|masa|tezgah|seyyar|afis|hurda");
        put(ReportCategory.PARK_BAHCE, "park\\b|parkta|agac|bank\\b|salincak|cim\\b");
        put(ReportCategory.GURULTU, "gurultu|ses\\b|sesli|muzik|bagir");
        put(ReportCategory.SOSYAL_YARDIM, "yasli|yardim|engelli|market|muhtac");
        put(ReportCategory.ALTYAPI_YOL, "cukur|asfalt|yol|kaldirim|cokme|coktu");
    }

    /** Can tehlikesi: kategori ne olursa olsun aciliyet 5 (triage/app/rules.py ile aynı mantık). */
    private static final Pattern DANGER = pattern("sarkiyor|sarkan|kivilcim|elektrik carp|kablo kop|(?:dogal)?gaz kokusu"
            + "|(?:dogal)?gaz kacagi|yangin|alev|balkon dus|dusmek uzere|cokmek uzere|mahsur|silah|bicak|kursun"
            + "|ates ed|ates acil");
    private static final Pattern RISK = pattern("cocu[kg]|bebek|yasli|kan\\b|kaniyor|kanama|nefes|bilinc|acil\\b"
            + "|catlak|okul|carpti");

    private TriageRules() {
    }

    static Classification classify(String text, boolean crisis) {
        String t = fold(text);
        ReportCategory best = null;
        List<String> bestHits = List.of();
        for (Map.Entry<ReportCategory, Pattern> e : KEYWORDS.entrySet()) {
            if (!e.getKey().allowedIn(crisis)) {
                continue;
            }
            List<String> hits = hits(e.getValue(), t);
            if (hits.size() > bestHits.size()) {
                best = e.getKey();
                bestHits = hits;
            }
        }
        List<String> reasons = new ArrayList<>();
        if (best == null) {
            best = ReportCategory.DIGER;
            reasons.add("Kural: eşleşen anahtar kelime yok");
        } else {
            reasons.add("Kural: " + String.join(", ", bestHits) + " → " + best);
        }
        int urgency = urgency(text, best, crisis, reasons);
        double confidence = bestHits.isEmpty() ? 0.2 : Math.min(30 + 10 * bestHits.size(), 55) / 100.0;
        return new Classification(best, urgency, best.department(), confidence, Classification.Source.RULES,
                List.copyOf(reasons));
    }

    /** Kategorisi belli bir ihbarın aciliyeti; nedenleri {@code reasons} listesine ekler. */
    static int urgency(String text, ReportCategory category, boolean crisis, List<String> reasons) {
        String t = fold(text);
        int urgency = category.baseUrgency();
        reasons.add("Kategori taban aciliyeti: " + urgency);
        List<String> danger = hits(DANGER, t);
        if (!danger.isEmpty()) {
            urgency = 5;
            reasons.add("Hayati tehlike: " + String.join(", ", danger));
        }
        List<String> risk = hits(RISK, t);
        if (!risk.isEmpty()) {
            urgency++;
            reasons.add("Risk kelimeleri: " + String.join(", ", risk) + " (+1)");
        }
        if (crisis && urgency < 4) {
            urgency++;
            reasons.add("Kriz modu (+1)");
        }
        return Math.min(5, urgency);
    }

    private static List<String> hits(Pattern p, String folded) {
        return p.matcher(folded).results().map(r -> r.group()).distinct().toList();
    }

    private static void put(ReportCategory c, String alternatives) {
        KEYWORDS.put(c, pattern(alternatives));
    }

    private static Pattern pattern(String alternatives) {
        return Pattern.compile("\\b(?:" + alternatives + ")");
    }

    /** "ACİL Çukur" → "acil cukur" */
    static String fold(String text) {
        StringBuilder sb = new StringBuilder();
        for (char c : (text == null ? "" : text).toCharArray()) {
            sb.append(switch (c) {
                case 'ç', 'Ç' -> 'c';
                case 'ğ', 'Ğ' -> 'g';
                case 'ı', 'İ', 'I' -> 'i';
                case 'ö', 'Ö' -> 'o';
                case 'ş', 'Ş' -> 's';
                case 'ü', 'Ü' -> 'u';
                default -> Character.toLowerCase(c);
            });
        }
        return sb.toString();
    }
}
