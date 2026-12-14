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
    /** Olay tarifleri: triage/app/rules.py → TEHLIKE_OLAYLARI ile AYNI (triage testleri karşılaştırır). */
    private record Danger(String label, int minUrgency, Pattern pattern) {
    }

    private static final List<Danger> DANGER_EVENTS = List.of(
            new Danger("elektrik hattı", 5, Pattern.compile(
                    "\\b(elektrik tel\\w*|teller\\w*|kablo(?!suz)\\w*|elektrik dire[kg]\\w*|gerilim hatti|trafo\\w*)( \\w+){0,3} (yerde|kop(tu|mus|uk)|sark\\w*|devril(di|mis)|patla\\w*|duman\\w*)\\b")),
            new Danger("elektrik hattı", 5, Pattern.compile(
                    "\\b(kopan|kopmus|kopuk|sarkan|devrilen) (elektrik|teller|kablo(?!suz))")),
            new Danger("insan/araç üstüne düşme", 4, Pattern.compile(
                    "\\b(ustune|uzerine|basina|kafasina|basimiza|kafamiza)( \\w+){0,1} (dus(tu|uyor|ecek|mus)|devril(di|iyor|ecek|mis)|yikil(di|iyor|acak)|coktu|uctu)\\b")),
            new Danger("suya/boşluğa düşme", 5, Pattern.compile(
                    "\\b(kuyu(ya|suna)|kanal(a|ina)|rogar\\w*|dere(ye|sine)|gol(e|ete|une)|goletine|bosluga|boslugu?na|menfeze)( \\w+){0,3} (dustu|dusmus)\\b")),
            new Danger("boğulma", 5, Pattern.compile(
                    "(?<!kokudan )(?<!tozdan )(?<!dumandan )\\bbogul(uyor|du|mus|mak uzere)\\b")),
            new Danger("asansörde kalma", 4, Pattern.compile(
                    "\\basansor(de|un icinde|umuzde)( \\w+){0,2} (kald(i|ik|im|ilar)|mahsur\\w*|sikis\\w*)\\b")),
            new Danger("içeride/altında kalma", 5, Pattern.compile(
                    "(?<!karanlik )(?<!koku )(?<!cop )(?<!toz )(?<!toprak )(?<!camur )(?<!pislik )(?<!risk )\\b(iceride|icinde|altinda)( \\w+){0,2} (kald(i|ik|im|ilar)|sikis(ti|tik|tim|mis))\\b")),
            new Danger("yol çökmesi", 4, Pattern.compile(
                    "\\b(yol( \\w+)? (coktu|yarildi|goctu)|obruk)\\b")),
            new Danger("yapı çökmesi", 4, Pattern.compile(
                    "\\b(bina|duvar|iskele|kopru|apartman|cati|balkon|vinc|tavan|merdiven|minare)\\w*( \\w+){0,1} (coktu|cokuyor|goctu|yikil(di|iyor)|devril(di|iyor)|uctu|yan yatti)\\b")),
            new Danger("acil araç geçemiyor", 5, Pattern.compile(
                    "\\b(ambulans|itfaiye|kurtarma ekib\\w*)( \\w+){0,4} (gecemiyor|giremiyor|ulasamiyor|gelemiyor)\\b")),
            new Danger("trafik kazası", 4, Pattern.compile(
                    "^(?![\\s\\S]*\\b(bu ay|son \\w+ (ay|hafta|yil)|her gun|surekli))[\\s\\S]*\\b(kaza(si)? (oldu|var|yapti)|takla att?(i|mis)|zincirleme kaza)\\b")),
            new Danger("yaralı var", 5, Pattern.compile(
                    "\\byarali(lar|yiz|yim)?\\b(?! (kedi|kopek|kus|hayvan))")),
            new Danger("hayati sağlık durumu", 5, Pattern.compile(
                    "\\b(baygin(?! numara)|bayildi|kalp krizi|nefes al(a)?m(iyor|adi)|zehirlen(di|diler|dik)|(basini|kafasini)( \\w+)? (vurdu|yardi|carpti))\\b")),
            new Danger("hayvan saldırısı", 4, Pattern.compile(
                    "\\bkope[kg]\\w*( \\w+){0,4} (saldir(di|iyor|dilar|iyorlar)|isir(di|mis|iyor))\\b")),
            new Danger("su baskını", 4, Pattern.compile(
                    "\\b(su bas(ti|iyor|mis)|sel (geldi|basti|aldi)|ev\\w*( \\w+)? su (giriyor|doluyor|doldu)|dere( \\w+)? (tasti|tasiyor))\\b")),
            new Danger("patlama", 5, Pattern.compile(
                    "\\bpatlama (oldu|sesi)\\b")));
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
        int urgency = urgency(text, best, reasons);
        double confidence = bestHits.isEmpty() ? 0.2 : Math.min(30 + 10 * bestHits.size(), 55) / 100.0;
        return new Classification(best, urgency, best.department(), confidence, Classification.Source.RULES,
                List.copyOf(reasons));
    }

    /** Kategorisi belli bir ihbarın aciliyeti; nedenleri {@code reasons} listesine ekler. */
    static int urgency(String text, ReportCategory category, List<String> reasons) {
        String t = fold(text);
        int urgency = category.baseUrgency();
        reasons.add("Kategori taban aciliyeti: " + urgency);
        List<String> danger = new ArrayList<>(hits(DANGER, t));
        if (!danger.isEmpty()) {
            urgency = 5;
        }
        for (Danger d : DANGER_EVENTS) {
            if (d.pattern().matcher(t).find()) {
                urgency = Math.max(urgency, d.minUrgency());
                if (!danger.contains(d.label())) {
                    danger.add(d.label());
                }
            }
        }
        if (!danger.isEmpty()) {
            reasons.add("Hayati tehlike: " + String.join(", ", danger));
        }
        List<String> risk = hits(RISK, t);
        if (!risk.isEmpty()) {
            urgency++;
            reasons.add("Risk kelimeleri: " + String.join(", ", risk) + " (+1)");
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
