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

    private final TwinGeoData geo;
    private final TwinWeather weather;
    private final TwinDataRepository repo;
    private final CityModeService cityMode;
    private final Clock clock;

    @Autowired
    public TwinService(TwinGeoData geo, TwinWeather weather, TwinDataRepository repo, CityModeService cityMode) {
        this(geo, weather, repo, cityMode, Clock.systemUTC());
    }

    TwinService(TwinGeoData geo, TwinWeather weather, TwinDataRepository repo, CityModeService cityMode,
                Clock clock) {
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
        boolean live = Duration.between(at, now).toMinutes() < 2;
        String mode = mode();
        boolean crisis = "CRISIS".equals(mode);
        RoadWeather w = weather.current();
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
                (int) hoods.stream().filter(h -> h.riskLevel() == TwinDtos.RiskLevel.HIGH).count());

        List<String> notes = new ArrayList<>(baseNotes(w));
        if (!live) {
            notes.add("Geçmiş an gösteriliyor: ihbar ve bildirimler o ana göre; hava ve şehir modu güncel değer. "
                    + "Durum geçmişi tutulmadığı için o andan sonra işleme alınan ihbarlar o anda \"Alındı\" sayılır.");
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
                "Geçmiş anlarda hava ve şehir modu güncel değerdir; ihbar durumları yaklaşıktır."));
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

        List<RoadDto> out = new ArrayList<>(geo.roads().size());
        for (Road road : geo.roads()) {
            int icyNear = countNear(road, icy);
            var cond = TwinRules.roadCondition(w, icyNear);
            var tr = TwinRules.traffic(road.roadClass(), local, cond.value(), countNear(road, traffic), crisis,
                    TwinRules.jitter(road.id()));
            List<String> trReasons = new ArrayList<>(tr.reasons());
            trReasons.add("Tahmini (canlı trafik verisi yok)");
            out.add(new RoadDto(road.id(), road.name(), road.roadClass(), road.points(), cond.value(),
                    cond.reasons(), tr.value(), trReasons));
        }
        return out;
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
            if (r.condition() == RoadCondition.ICE) {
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
            return "NORMAL";
        }
    }

    private static List<String> baseNotes(RoadWeather w) {
        List<String> notes = new ArrayList<>();
        notes.add("Trafik tahminidir: saat, yol sınıfı, hava, trafik ihbarları ve kriz modundan hesaplanır.");
        notes.add("Mahalle sınırları yaklaşıktır, nüfuslar tahminidir (OSM mahalle noktaları).");
        if ("DEMO".equals(w.source())) {
            notes.add("Hava: sunum için demo senaryosu (app.twin.demo-weather), gerçek ölçüm değil.");
        } else if (!w.known()) {
            notes.add("Hava verisi alınamadı: yol durumu yalnızca vatandaş bildirimlerinden.");
        }
        return notes;
    }

    private static WeatherDto weatherDto(RoadWeather w) {
        return new WeatherDto(w.airTempC(), w.surfaceTempC(), w.humidity(), round1(w.precip6hMm()),
                round1(w.snow6hCm()), w.fetchedAt(), w.source());
    }

    private static AssemblyDto assemblyDto(AssemblyRow a) {
        return new AssemblyDto(a.id(), a.name(), a.neighborhood(), a.lat(), a.lng(), a.capacity());
    }

    private static boolean after(ReportRow r, Instant from) {
        return r.createdAt() != null && !r.createdAt().isBefore(from);
    }

    private static boolean isIcy(RoadCondition c) {
        return c == RoadCondition.ICE || c == RoadCondition.ICE_RISK;
    }

    private static boolean isHeavy(TrafficLevel t) {
        return t == TrafficLevel.HEAVY || t == TrafficLevel.JAM;
    }

    private static double round1(double v) {
        return Math.round(v * 10) / 10.0;
    }
}
