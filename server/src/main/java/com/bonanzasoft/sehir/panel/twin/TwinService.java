package com.bonanzasoft.sehir.panel.twin;

import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.AssemblyRow;
import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.ReportRow;
import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.SafetyRow;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.AssemblyDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.HelpPointDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.MapLayers;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.NeighborhoodDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.PublicReportDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.ReportDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RoadCondition;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RoadDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.SummaryDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.TrafficLevel;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.TwinSnapshot;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.WeatherDto;
import com.bonanzasoft.sehir.panel.twin.TwinGeoData.Neighborhood;
import com.bonanzasoft.sehir.panel.twin.TwinGeoData.Road;
import com.bonanzasoft.sehir.panel.twin.TwinWeather.RoadWeather;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

/**
 * Erzincan dijital ikizi: şehrin anlık durumu tek bir yapıda. Veri üretmez; yolları, mahalleleri, havayı,
 * ihbarları, güvenlik bildirimlerini ve toplanma alanlarını birleştirip kurallarla ({@link TwinRules}) yorumlar.
 */
@Service
public class TwinService {

    static final ZoneId ZONE = ZoneId.of("Europe/Istanbul");
    private static final java.time.format.DateTimeFormatter TIME =
            java.time.format.DateTimeFormatter.ofPattern("dd.MM HH:mm").withZone(ZONE);

    private final TwinGeoData geo;
    private final TwinWeather weather;
    private final TwinDataRepository repo;
    private final CityModeService cityMode;
    private final Clock clock;
    private final RoadMarkRepository marks;

    @Autowired
    public TwinService(TwinGeoData geo, TwinWeather weather, TwinDataRepository repo, CityModeService cityMode,
                       RoadMarkRepository marks) {
        this(geo, weather, repo, cityMode, marks, Clock.systemUTC());
    }

    TwinService(TwinGeoData geo, TwinWeather weather, TwinDataRepository repo, CityModeService cityMode,
                RoadMarkRepository marks, Clock clock) {
        this.marks = marks;
        this.geo = geo;
        this.weather = weather;
        this.repo = repo;
        this.cityMode = cityMode;
        this.clock = clock;
    }

    /** Panel: tam ikiz. {@code at} null ise şimdi. */
    public TwinSnapshot snapshot(Instant atOrNull) {
        Instant now = clock.instant();
        Instant at = atOrNull == null || atOrNull.isAfter(now) ? now : atOrNull;
        boolean live = atOrNull == null;
        String mode = live ? mode() : "UNKNOWN";
        boolean crisis = "CRISIS".equals(mode);
        RoadWeather w = live ? weather.current() : RoadWeather.unavailable("HISTORY_UNAVAILABLE", null, null);
        List<ReportRow> reports = live ? repo.reports(at)
                : repo.reports(at).stream().map(r -> r.asOf(at)).toList();
        List<SafetyRow> safety = repo.latestSafetyChecks(at);
        List<AssemblyRow> assembly = repo.assemblyPoints();
        List<RoadDto> roads = roads(at, w, reports, crisis);

        List<NeighborhoodDto> hoods = neighborhoods(reports, safety, assembly, roads, crisis);
        List<ReportDto> reportDtos = reports.stream().filter(TwinRules::isOpen)
                .map(r -> new ReportDto(r.id(), r.type(), r.category(), r.description(), r.urgency(), r.status(),
                        r.lat(), r.lng(), r.neighborhood(), r.supportCount(), r.createdAt()))
                .toList();
        List<HelpPointDto> help = safety.stream()
                .filter(s -> "NEED_HELP".equals(s.status()) && s.lat() != null && s.lng() != null)
                .map(s -> new HelpPointDto(s.lat(), s.lng(), s.needs(), s.createdAt())).toList();

        SummaryDto summary = new SummaryDto(
                reportDtos.size(),
                (int) reportDtos.stream().filter(r -> r.urgency() >= 4).count(),
                help.size(),
                (int) safety.stream().filter(s -> "SAFE".equals(s.status())).count(),
                (int) roads.stream().filter(r -> isIcy(r.condition())).count(),
                (int) roads.stream().filter(r -> isHeavy(r.traffic())).count(),
                (int) hoods.stream().filter(h -> h.riskLevel() == TwinDtos.RiskLevel.HIGH).count(),
                (int) roads.stream().filter(r -> r.condition() == RoadCondition.CLOSED).count());

        List<String> notes = new ArrayList<>(baseNotes(w));
        if (!live) {
            notes.add("Geçmiş kayıt görünümü: hava, trafik ve şehir modu arşivlenmediği için bilinmiyor. "
                    + "Sonradan güncellenmiş ihbarın o andaki durumu UNKNOWN; sayılar açık veya durumu bilinmeyen kayıtları içerir.");
        }
        return new TwinSnapshot(at, live, mode, weatherDto(w), summary, hoods, roads, reportDtos, help,
                assembly.stream().map(TwinService::assemblyDto).toList(), notes);
    }

    /** Herkese açık harita katmanları: kişisel veri yok (açıklama, cihaz, yardım konumu verilmez). */
    /**
     * Panel: son {@code hours} saatin özeti (zaman çubuğunun altındaki grafik). Dilim: 6 saate kadar 15 dk,
     * 48 saate kadar 1 saat, üstü 3 saat.
     */
    public TwinDtos.Timeline timeline(int hours) {
        int h = Math.max(1, Math.min(168, hours));
        int bucket = h <= 6 ? 15 : h <= 48 ? 60 : 180;
        Instant to = clock.instant();
        Instant from = to.minus(Duration.ofHours(h));
        long bucketSec = bucket * 60L;
        int n = (int) Math.ceil(h * 3600.0 / bucketSec);
        int[][] counts = new int[n][4]; // yeni, acil, yardım, güvende
        List<TwinDtos.TimelineEvent> events = new ArrayList<>();
        for (ReportRow r : repo.reports(to)) {
            if (r.createdAt() == null || !r.createdAt().isAfter(from)) {
                continue;
            }
            int i = index(from, r.createdAt(), bucketSec, n);
            counts[i][0]++;
            if (r.urgency() >= 4) {
                counts[i][1]++;
                events.add(new TwinDtos.TimelineEvent(r.createdAt(), r.id(), r.category(), r.urgency()));
            }
        }
        for (SafetyRow s : repo.safetyChecksBetween(from, to)) {
            if (s.createdAt() != null) {
                counts[index(from, s.createdAt(), bucketSec, n)]["NEED_HELP".equals(s.status()) ? 2 : 3]++;
            }
        }
        List<TwinDtos.TimelineBucket> buckets = new ArrayList<>(n);
        for (int i = 0; i < n; i++) {
            buckets.add(new TwinDtos.TimelineBucket(from.plusSeconds(i * bucketSec), counts[i][0], counts[i][1],
                    counts[i][2], counts[i][3]));
        }
        events.sort(Comparator.comparing(TwinDtos.TimelineEvent::at));
        return new TwinDtos.Timeline(from, to, bucket, buckets, events, List.of(
                "Geçmiş hava, trafik ve şehir modu arşivlenmemiştir. Sonradan güncellenmiş ihbarların geçmiş durumu bilinmiyor."));
    }

    private static int index(Instant from, Instant t, long bucketSec, int n) {
        long i = Duration.between(from, t).getSeconds() / bucketSec;
        return (int) Math.max(0, Math.min(n - 1, i));
    }

    public MapLayers publicLayers() {
        Instant now = clock.instant();
        String mode = mode();
        RoadWeather w = weather.current();
        List<ReportRow> reports = repo.reports(now);
        List<RoadDto> roads = roads(now, w, reports, "CRISIS".equals(mode));
        List<PublicReportDto> pub = reports.stream().filter(TwinRules::isOpen)
                .map(r -> new PublicReportDto(r.id(), r.type(), r.category(), r.urgency(), r.status(), r.lat(),
                        r.lng(), r.createdAt()))
                .toList();
        return new MapLayers(now, mode, weatherDto(w), roads, pub,
                repo.assemblyPoints().stream().map(TwinService::assemblyDto).toList(), baseNotes(w));
    }

    // ---------------------------------------------------------------------------------------------

    private List<RoadDto> roads(Instant at, RoadWeather w, List<ReportRow> reports, boolean crisis) {
        Instant icyFrom = at.minus(Duration.ofHours(12));
        Instant trafficFrom = at.minus(Duration.ofHours(3));
        List<ReportRow> icy = reports.stream().filter(r -> TwinRules.isOpen(r)
                && "KAR_BUZLANMA".equals(r.category()) && after(r, icyFrom)).toList();
        List<ReportRow> traffic = reports.stream().filter(r -> TwinRules.isOpen(r)
                && "TRAFIK".equals(r.category()) && after(r, trafficFrom)).toList();
        LocalDateTime local = LocalDateTime.ofInstant(at, ZONE);
        Map<String, RoadMarkRepository.RoadMark> markBy = new HashMap<>();
        for (RoadMarkRepository.RoadMark m : marks.activeAt(at)) {
            markBy.putIfAbsent(m.roadId(), m); // en yeni önce geliyor
        }

        List<RoadDto> out = new ArrayList<>(geo.roads().size());
        for (Road road : geo.roads()) {
            int icyNear = countNear(road, icy);
            var auto = TwinRules.roadCondition(w, icyNear);
            RoadMarkRepository.RoadMark m = markBy.get(road.id());
            RoadCondition condition = auto.value();
            List<String> condReasons = new ArrayList<>(auto.reasons());
            if (m != null) {
                // Belediyenin elle koyduğu işaret otomatik tahminden önce gelir.
                condition = RoadCondition.valueOf(m.kind());
                condReasons.add(0, markReason(m));
            }
            TrafficLevel trafficLevel;
            List<String> trReasons;
            if (condition == RoadCondition.CLOSED) {
                trafficLevel = TrafficLevel.CLOSED;
                trReasons = List.of("Yol kapalı");
            } else if ("HISTORY_UNAVAILABLE".equals(w.source())) {
                trafficLevel = TrafficLevel.UNKNOWN;
                trReasons = List.of("Geçmiş trafik verisi arşivlenmedi");
            } else {
                var tr = TwinRules.traffic(road.roadClass(), local, condition, countNear(road, traffic), crisis);
                trafficLevel = tr.value();
                trReasons = new ArrayList<>(tr.reasons());
                trReasons.add("Tahmini (canlı trafik verisi yok)");
            }
            out.add(new RoadDto(road.id(), road.name(), road.roadClass(), road.points(), condition, condReasons,
                    trafficLevel, trReasons, m == null ? null : markDto(m)));
        }
        return out;
    }

    private static String markReason(RoadMarkRepository.RoadMark m) {
        String what = switch (m.kind()) {
            case "CLOSED" -> "kapattı";
            case "ICE" -> "buzlu olarak işaretledi";
            default -> "karlı olarak işaretledi";
        };
        String when = m.createdAt() == null ? "" : " (" + TIME.format(m.createdAt()) + ")";
        String note = m.note() == null || m.note().isBlank() ? "" : ": " + m.note().strip();
        return "Belediye " + what + when + note;
    }

    static TwinDtos.RoadMarkDto markDto(RoadMarkRepository.RoadMark m) {
        return new TwinDtos.RoadMarkDto(m.id(), m.roadId(), m.roadName(), m.kind(), m.note(), m.createdAt(),
                m.expiresAt());
    }

    // ---------------------------------------------------------------- Elle yol işaretleme

    public static final java.util.Set<String> MARK_KINDS = java.util.Set.of("CLOSED", "ICE", "SNOW");

    /**
     * Panel: yolu elle işaretle. {@code hours}: kaç saat geçerli (0 = elle kaldırılana kadar, en çok 168).
     *
     * @throws IllegalArgumentException geçersiz yol, tür, süre ya da çok uzun not
     */
    public TwinDtos.RoadMarkDto mark(String roadId, String kind, String note, Integer hours) {
        Road road = geo.roads().stream().filter(r -> r.id().equals(roadId)).findFirst()
                .orElseThrow(() -> new IllegalArgumentException("Yol bulunamadı: " + roadId));
        String k = kind == null ? "" : kind.strip().toUpperCase(java.util.Locale.ROOT);
        if (!MARK_KINDS.contains(k)) {
            throw new IllegalArgumentException("kind CLOSED, ICE ya da SNOW olmalı");
        }
        String n = note == null || note.isBlank() ? null : note.strip();
        if (n != null && n.length() > 200) {
            throw new IllegalArgumentException("Not en fazla 200 karakter olabilir");
        }
        int h = hours == null ? 12 : hours;
        if (h < 0 || h > 168) {
            throw new IllegalArgumentException("Süre 0 ile 168 saat arasında olmalı (0: süresiz)");
        }
        Instant expires = h == 0 ? null : clock.instant().plus(Duration.ofHours(h));
        return markDto(marks.insert(road.id(), road.name(), k, n, expires));
    }

    public boolean clearMark(long id) {
        return marks.clear(id);
    }

    public List<TwinDtos.RoadMarkDto> activeMarks() {
        return marks.activeAt(clock.instant()).stream().map(TwinService::markDto).toList();
    }

    private List<NeighborhoodDto> neighborhoods(List<ReportRow> reports, List<SafetyRow> safety,
                                                List<AssemblyRow> assembly, List<RoadDto> roads, boolean crisis) {
        Map<String, List<ReportRow>> openBy = new HashMap<>();
        for (ReportRow r : reports) {
            if (!TwinRules.isOpen(r)) {
                continue;
            }
            Neighborhood n = geo.neighborhoodAt(r.lat(), r.lng());
            if (n != null) {
                openBy.computeIfAbsent(n.id(), k -> new ArrayList<>()).add(r);
            }
        }
        Map<String, int[]> safetyBy = new HashMap<>(); // [safe, needHelp]
        for (SafetyRow s : safety) {
            if (s.lat() == null || s.lng() == null) {
                continue;
            }
            Neighborhood n = geo.neighborhoodAt(s.lat(), s.lng());
            if (n != null) {
                int[] c = safetyBy.computeIfAbsent(n.id(), k -> new int[2]);
                c["NEED_HELP".equals(s.status()) ? 1 : 0]++;
            }
        }
        Map<String, int[]> roadsBy = new HashMap<>(); // [icy (doğrulanmış), heavy]
        for (RoadDto r : roads) {
            double[] mid = r.points().get(r.points().size() / 2);
            Neighborhood n = geo.neighborhoodAt(mid[0], mid[1]);
            if (n == null) {
                continue;
            }
            int[] c = roadsBy.computeIfAbsent(n.id(), k -> new int[2]);
            if (r.condition() == RoadCondition.ICE || r.condition() == RoadCondition.ICE_REPORTED) {
                c[0]++;
            }
            if (isHeavy(r.traffic())) {
                c[1]++;
            }
        }

        List<NeighborhoodDto> out = new ArrayList<>();
        for (Neighborhood n : geo.neighborhoods()) {
            List<ReportRow> open = openBy.getOrDefault(n.id(), List.of());
            int urgent = (int) open.stream().filter(r -> r.urgency() >= 4).count();
            double avg = open.stream().mapToInt(ReportRow::urgency).average().orElse(0);
            int[] sc = safetyBy.getOrDefault(n.id(), new int[2]);
            int[] rc = roadsBy.getOrDefault(n.id(), new int[2]);

            AssemblyRow nearest = assembly.stream().min(Comparator.comparingDouble(
                    a -> Geo.distanceM(n.centerLat(), n.centerLng(), a.lat(), a.lng()))).orElse(null);
            Double km = nearest == null ? null
                    : Math.round(Geo.distanceM(n.centerLat(), n.centerLng(), nearest.lat(), nearest.lng()) / 100.0)
                            / 10.0;
            Double ratio = nearest == null || nearest.capacity() == null || n.population() <= 0 ? null
                    : Math.round(nearest.capacity() * 100.0 / n.population()) / 100.0;

            var risk = TwinRules.riskScore(new TwinRules.RiskInput(open.size(), urgent, avg, sc[1], rc[0], ratio,
                    crisis));
            out.add(new NeighborhoodDto(n.id(), n.name(), new double[] {n.centerLat(), n.centerLng()},
                    n.polygons(), n.population(), n.populationSource(), open.size(), urgent,
                    Math.round(avg * 10) / 10.0, sc[1], sc[0], rc[0], rc[1],
                    nearest == null ? null : nearest.name(), km, ratio,
                    risk.value(), TwinRules.riskLevel(risk.value()), risk.reasons()));
        }
        out.sort(Comparator.comparingInt(NeighborhoodDto::riskScore).reversed()
                .thenComparing(NeighborhoodDto::name));
        return out;
    }

    private static int countNear(Road road, List<ReportRow> reports) {
        int n = 0;
        for (ReportRow r : reports) {
            if (Geo.distanceToLineM(r.lat(), r.lng(), road.points()) <= TwinRules.NEAR_ROAD_M) {
                n++;
            }
        }
        return n;
    }

    private String mode() {
        try {
            return cityMode.current().mode().name();
        } catch (RuntimeException e) {
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE, "Şehir modu okunamadı; normal durum varsayılamaz.", e);
        }
    }

    private static List<String> baseNotes(RoadWeather w) {
        List<String> notes = new ArrayList<>();
        notes.add("Trafik tahminidir: saat, yol sınıfı, hava, trafik ihbarları ve kriz modundan hesaplanır.");
        notes.add("Mahalle sınırları yaklaşıktır, nüfuslar tahminidir (OSM mahalle noktaları).");
        notes.add("0–100 puan, kayıtlara dayalı operasyon önceliğidir; deprem tehlikesi, yapı dayanımı veya olasılık ölçüsü değildir.");
        notes.add("İhbar, yetkili yol işaretlemesi ve hava modelinden çıkarım ayrı kanıtlardır. Hava tek şehir noktası içindir; yol sensörü değildir.");
        if ("DEMO".equals(w.source())) {
            notes.add("Hava: sunum için demo senaryosu (app.twin.demo-weather), gerçek ölçüm değil.");
        } else if (!w.known()) {
            notes.add("Güncel hava verisi kullanılamıyor (" + w.source() + "). Bildirim veya yetkili işareti olmayan yollar bilinmiyor.");
        }
        return notes;
    }

    private static WeatherDto weatherDto(RoadWeather w) {
        return new WeatherDto(w.airTempC(), w.surfaceTempC(), w.humidity(), w.known() ? round1(w.precip6hMm()) : null,
                w.known() ? round1(w.snow6hCm()) : null, w.fetchedAt(), w.source(), w.observedAt());
    }

    private static AssemblyDto assemblyDto(AssemblyRow a) {
        return new AssemblyDto(a.id(), a.name(), a.neighborhood(), a.lat(), a.lng(), a.capacity());
    }

    private static boolean after(ReportRow r, Instant from) {
        return r.createdAt() != null && !r.createdAt().isBefore(from);
    }

    private static boolean isIcy(RoadCondition c) {
        return c == RoadCondition.ICE || c == RoadCondition.ICE_REPORTED || c == RoadCondition.ICE_RISK;
    }

    private static boolean isHeavy(TrafficLevel t) {
        return t == TrafficLevel.HEAVY || t == TrafficLevel.JAM;
    }

    private static double round1(double v) {
        return Math.round(v * 10) / 10.0;
    }
}
