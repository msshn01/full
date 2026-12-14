package com.bonanzasoft.sehir.assistant.tools;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.MapLayers;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RoadCondition;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RoadDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.TrafficLevel;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.WeatherDto;
import com.bonanzasoft.sehir.panel.twin.TwinService;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;

/**
 * Şehir içi yolların durumu (dijital ikizden): kapalı, buzlu, karlı, buzlanma riski, tahmini trafik.
 * Kişisel veri yok ({@link TwinService#publicLayers()} kullanılır). İstek başına yeni örnek.
 */
public class RoadTools {

    private static final DateTimeFormatter DATE =
            DateTimeFormatter.ofPattern("dd.MM.yyyy HH:mm").withZone(ZoneId.of("Europe/Istanbul"));
    private static final Locale TR = Locale.forLanguageTag("tr");
    /** OSM'de adı olmayan yol parçalarına verilen genel adlar. */
    private static final Set<String> GENERIC = Set.of("Ana yol", "Birincil yol", "İkincil yol", "Bağlantı yolu");
    private static final Map<RoadCondition, String> CONDITION_TR = Map.of(
            RoadCondition.NORMAL, "normal", RoadCondition.WET, "ıslak", RoadCondition.SNOW, "karlı",
            RoadCondition.ICE_RISK, "buzlanma riski", RoadCondition.ICE, "yetkili tarafından buzlu işaretlendi", RoadCondition.CLOSED, "kapalı",
            RoadCondition.ICE_REPORTED, "buzlanma bildirildi; doğrulanmadı", RoadCondition.UNKNOWN, "bilinmiyor");
    private static final Map<TrafficLevel, String> TRAFFIC_TR = Map.of(
            TrafficLevel.FREE, "akıcı", TrafficLevel.MODERATE, "orta", TrafficLevel.HEAVY, "yoğun",
            TrafficLevel.JAM, "tıkalı", TrafficLevel.CLOSED, "yol kapalı", TrafficLevel.UNKNOWN, "bilinmiyor");

    private final TwinService twin;
    private final Map<String, Source> sources = new LinkedHashMap<>();

    public RoadTools(TwinService twin) {
        this.twin = twin;
    }

    public List<Source> sources() {
        return List.copyOf(sources.values());
    }

    public record RoadInfo(String name, String condition, String traffic, List<String> reasons) {
    }

    public record RoadConditions(String weather, List<RoadInfo> closed, List<RoadInfo> icyOrSnowy,
                                 List<String> heavyTraffic, List<RoadInfo> matching, int unnamedProblemSegments,
                                 List<String> notes) {
    }

    @Tool(description = """
            Erzincan şehir içi ana yolların anlık durumunu getirir: belediyenin kapattığı yollar, buzlu / karlı \
            yollar, buzlanma riski ve tahmini trafik yoğunluğu (ör. "yollar buzlu mu", "X caddesi kapalı mı", \
            "trafik var mı", "işe arabayla gidebilir miyim"). Şehirlerarası geçitler (Sakaltutan, Kızıldağ) için \
            değildir. Trafik canlı ölçüm değil tahmindir; cevapta bunu belirt.""")
    public RoadConditions getRoadConditions(
            @ToolParam(required = false, description = "Belirli bir cadde / yol adı ya da bir parçası "
                    + "(ör. \"Fevzi Paşa\"); genel durum için boş bırak") String roadName) {
        MapLayers layers = twin.publicLayers();
        sources.putIfAbsent("roads", new Source("Dijital ikiz: Open-Meteo, vatandaş ihbarları, belediye işaretleri",
                null, DATE.format(layers.at() == null ? Instant.now() : layers.at())));

        Map<String, RoadInfo> closed = new LinkedHashMap<>();
        Map<String, RoadInfo> icy = new LinkedHashMap<>();
        Map<String, Boolean> heavy = new LinkedHashMap<>();
        Map<String, RoadInfo> matching = new LinkedHashMap<>();
        int unnamed = 0;
        String q = roadName == null || roadName.isBlank() ? null : roadName.strip().toLowerCase(TR);
        for (RoadDto r : layers.roads()) {
            boolean generic = GENERIC.contains(r.name());
            boolean problem = r.condition() == RoadCondition.CLOSED || r.condition() == RoadCondition.ICE || r.condition() == RoadCondition.ICE_REPORTED
                    || r.condition() == RoadCondition.SNOW || r.condition() == RoadCondition.ICE_RISK;
            if (q != null && r.name().toLowerCase(TR).contains(q)) {
                // aynı caddenin en kötü parçası
                RoadInfo prev = matching.get(r.name());
                if (prev == null || severity(r.condition()) > severityOf(prev.condition())) {
                    matching.put(r.name(), info(r));
                }
            }
            if (generic) {
                if (problem && r.condition() != RoadCondition.ICE_RISK) {
                    unnamed++;
                }
                continue;
            }
            if (r.condition() == RoadCondition.CLOSED) {
                closed.putIfAbsent(r.name(), info(r));
            } else if (r.condition() == RoadCondition.ICE || r.condition() == RoadCondition.ICE_REPORTED || r.condition() == RoadCondition.SNOW) {
                icy.putIfAbsent(r.name(), info(r));
            }
            if (r.traffic() == TrafficLevel.HEAVY || r.traffic() == TrafficLevel.JAM) {
                heavy.putIfAbsent(r.name(), true);
            }
        }
        icy.keySet().removeAll(closed.keySet()); // kapalı yol ayrıca buzlu diye tekrar sayılmasın
        List<String> notes = new ArrayList<>(layers.notes());
        long riskCount = layers.roads().stream().filter(r -> r.condition() == RoadCondition.ICE_RISK).count();
        if (riskCount > 0) {
            notes.add(riskCount + " yol parçasında hava koşulları nedeniyle buzlanma riski var (doğrulanmamış).");
        }
        return new RoadConditions(weather(layers.weather()), limit(closed), limit(icy),
                heavy.keySet().stream().limit(10).toList(), limit(matching), unnamed, notes);
    }

    private static List<RoadInfo> limit(Map<String, RoadInfo> m) {
        return m.values().stream().limit(10).toList();
    }

    private static RoadInfo info(RoadDto r) {
        List<String> reasons = new ArrayList<>(r.conditionReasons());
        if (r.traffic() != TrafficLevel.CLOSED) {
            reasons.addAll(r.trafficReasons());
        }
        return new RoadInfo(r.name(), CONDITION_TR.get(r.condition()), TRAFFIC_TR.get(r.traffic()), reasons);
    }

    private static int severity(RoadCondition c) {
        return switch (c) {
            case CLOSED -> 5;
            case ICE, ICE_REPORTED -> 4;
            case UNKNOWN -> 2;
            case SNOW -> 3;
            case ICE_RISK -> 2;
            case WET -> 1;
            default -> 0;
        };
    }

    private static int severityOf(String tr) {
        for (Map.Entry<RoadCondition, String> e : CONDITION_TR.entrySet()) {
            if (e.getValue().equals(tr)) {
                return severity(e.getKey());
            }
        }
        return 0;
    }

    private static String weather(WeatherDto w) {
        if (w == null || (w.airTempC() == null && w.surfaceTempC() == null)) {
            return "Hava verisi alınamadı";
        }
        StringBuilder s = new StringBuilder();
        if (w.airTempC() != null) {
            s.append(String.format(Locale.ROOT, "Hava %.1f°C", w.airTempC()));
        }
        if (w.surfaceTempC() != null) {
            s.append(String.format(Locale.ROOT, ", zemin %.1f°C", w.surfaceTempC()));
        }
        if (w.snow6hCm() != null && w.snow6hCm() > 0) {
            s.append(String.format(Locale.ROOT, ", son 6 saatte %.1f cm kar", w.snow6hCm()));
        } else if (w.precip6hMm() != null && w.precip6hMm() > 0) {
            s.append(String.format(Locale.ROOT, ", son 6 saatte %.1f mm yağış", w.precip6hMm()));
        }
        if ("DEMO".equals(w.source())) {
            s.append(" (sunum senaryosu)");
        }
        return s.toString();
    }
}
