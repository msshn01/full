package com.bonanzasoft.sehir.assistant.briefing;

import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository;
import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository.Announcement;
import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository.ReportSummary;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;
import org.springframework.stereotype.Component;

/** Veritabanındaki brifing bilgileri: son 48 saatin duyuruları ve açık ihbarların özeti. */
@Component
public class CityBriefingFacts implements BriefingFactSource {

    static final Duration ANNOUNCEMENT_WINDOW = Duration.ofHours(48);

    private static final Map<String, String> CATEGORY_TR = Map.ofEntries(
            Map.entry("ALTYAPI_YOL", "yol ve altyapı"), Map.entry("AYDINLATMA", "aydınlatma"),
            Map.entry("SU_KANALIZASYON", "su ve kanalizasyon"), Map.entry("COP_CEVRE", "çöp ve çevre"),
            Map.entry("TRAFIK", "trafik"), Map.entry("PARK_BAHCE", "park ve bahçe"), Map.entry("GURULTU", "gürültü"),
            Map.entry("GUVENLIK", "güvenlik"), Map.entry("KAR_BUZLANMA", "kar ve buzlanma"),
            Map.entry("SOSYAL_YARDIM", "sosyal yardım"), Map.entry("DIGER", "diğer"), Map.entry("ENKAZ", "enkaz"),
            Map.entry("YARALI", "yaralı"), Map.entry("SU_GIDA", "su ve gıda"), Map.entry("BARINMA", "barınma"),
            Map.entry("ILAC_SAGLIK", "ilaç ve sağlık"), Map.entry("YANGIN", "yangın"), Map.entry("GAZ_KACAGI", "gaz kaçağı"));

    private final AssistantDataRepository repository;

    public CityBriefingFacts(AssistantDataRepository repository) {
        this.repository = repository;
    }

    @Override
    public List<BriefingFact> facts() {
        List<BriefingFact> out = new ArrayList<>();
        Instant since = Instant.now().minus(ANNOUNCEMENT_WINDOW);
        for (Announcement a : repository.findAnnouncements(5)) {
            if (a.createdAt() != null && a.createdAt().isBefore(since)) {
                continue;
            }
            int priority = switch (a.level() == null ? "INFO" : a.level()) {
                case "EMERGENCY" -> 90;
                case "WARNING" -> 70;
                default -> 50;
            };
            out.add(new BriefingFact("ANNOUNCEMENT", shorten(a.title() + ": " + a.body(), 220), "Belediye duyuruları",
                    priority));
        }
        out.addAll(reportSummary(repository.findReports(null, null, true, 200)));
        return out;
    }

    static List<BriefingFact> reportSummary(List<ReportSummary> open) {
        if (open.isEmpty()) {
            return List.of();
        }
        long urgent = open.stream().filter(r -> r.urgency() >= 4).count();
        String top = open.stream()
                .collect(Collectors.groupingBy(ReportSummary::category, Collectors.counting()))
                .entrySet().stream()
                .filter(e -> e.getValue() >= 2) // tek ihbarlık konu "en çok bildirilen" sayılmaz
                .max(Map.Entry.comparingByValue())
                .map(e -> CATEGORY_TR.getOrDefault(e.getKey(), "diğer")).orElse(null);
        StringBuilder text = new StringBuilder("Şehirde çözüm bekleyen ").append(open.size()).append(" ihbar var");
        if (urgent > 0) {
            text.append(", ").append(urgent).append(" tanesi yüksek öncelikli");
        }
        if (top != null) {
            text.append("; en çok bildirilen konu ").append(top);
        }
        text.append('.');
        return List.of(new BriefingFact("REPORTS", text.toString(), "Belediye ihbar kayıtları", 20));
    }

    static String shorten(String s, int max) {
        String t = s.replaceAll("\\s+", " ").strip();
        return t.length() <= max ? t : t.substring(0, max - 1).strip() + "…";
    }
}
