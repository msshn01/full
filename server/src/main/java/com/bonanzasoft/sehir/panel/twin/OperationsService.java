package com.bonanzasoft.sehir.panel.twin;

import java.time.*;
import java.util.*;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.*;
import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.ReportRow;
import com.bonanzasoft.sehir.panel.twin.OperationsRules.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;
import static org.springframework.http.HttpStatus.*;

/** Decisions are session-local. Fleet is always simulated; operational data stays read-only. */
@Service
public class OperationsService {
    public record Count(int people, String source, Instant observedAt) {}
    public record Stop(String id, String name, String line, double lat, double lng, Integer waiting,
                       String countSource, Instant observedAt, int regularSeats, int regularEta,
                       int capacityGap, String busId, Integer extraEta, String status,
                       Forecast forecast, List<String> reasons) {}
    public record Bus(String id, int seats, boolean driverAvailable, String assignedStop,
                      double lat, double lng) {}
    public record Transit(String source, List<Stop> stops, List<Bus> buses, List<String> notes) {}
    public record Dashboard(Instant generatedAt, boolean demo, Transit transit, List<SaltTask> salting,
                             AssemblyPlan assembly, List<Incident> incidents, List<String> notes) {}
    public record Dispatch(String id, String stopId, String busId, int etaMinutes, Instant approvedAt,
                           String source) {}
    private record StopSpec(String id, String name, double lat, double lng, int regularSeats, int regularEta) {}
    private static final List<StopSpec> STOPS = List.of(
            new StopSpec("university", "Üniversite · demo durağı", 39.772, 39.485, 12, 8),
            new StopSpec("center", "Merkez · demo durağı", 39.750, 39.492, 18, 6),
            new StopSpec("hospital", "Hastane · demo durağı", 39.735, 39.505, 10, 10));
    private final TwinService twin;
    private final TwinDataRepository repo;
    private final Clock clock;
    private final Map<String, Count> observations = new HashMap<>();
    private final Map<Long, Occupancy> occupancy = new HashMap<>();
    private final Map<Long, Occupancy> demoOccupancy = new HashMap<>();
    private final Map<String, Dispatch> dispatches = new HashMap<>();
    private final Map<String, Count> demoCounts = new HashMap<>();
    private final Map<String, Count> approvedCounts = new HashMap<>();
    private long revision;

    @Autowired
    public OperationsService(TwinService twin, TwinDataRepository repo) { this(twin, repo, Clock.systemUTC()); }
    OperationsService(TwinService twin, TwinDataRepository repo, Clock clock) {
        this.twin = twin; this.repo = repo; this.clock = clock; resetDemo();
    }

    public synchronized Map<String, Object> resetDemo() {
        Instant now = clock.instant();
        demoCounts.clear(); demoOccupancy.clear();
        demoCounts.put("university", new Count(45, "DEMO", now));
        demoCounts.put("center", new Count(22, "DEMO", now));
        demoCounts.put("hospital", new Count(16, "DEMO", now));
        demoOccupancy.put(9001L, new Occupancy(160, now));
        demoOccupancy.put(9002L, new Occupancy(35, now));
        demoOccupancy.put(9003L, new Occupancy(70, now));
        dispatches.keySet().removeIf(k -> k.startsWith("demo:"));
        approvedCounts.keySet().removeIf(k -> k.startsWith("demo:"));
        revision++;
        return Map.of("status", "RESET", "source", "DEMO");
    }

    public Dashboard dashboard(boolean demo) {
        // External weather/DB calls deliberately occur outside the state lock.
        var snapshot = demo ? null : twin.snapshot(null);
        Instant now = clock.instant();
        var roads = demo ? demoRoads() : snapshot.roads();
        var reports = demo ? demoReports(now) : repo.reports(now);
        var areas = demo ? demoAreas() : snapshot.assemblyPoints();
        Map<Long, Occupancy> counts;
        synchronized (this) { counts = new HashMap<>(demo ? demoOccupancy : occupancy); }
        List<String> notes = new ArrayList<>(List.of(demo ? "SUNUM SENARYOSU: bu ekrandaki yol, ihbar ve kapasite kayıtları sentetiktir."
                : "Mevcut dijital ikiz ve son 30 günün en fazla 2000 ihbar kaydı kullanılır. Eksik kayıt kesin yokluk değildir.",
                "Ulaşım filosu her zaman simülasyondur. Onaylar gerçek sefer çıkarmaz.",
                "Sayım ve simülasyon onayları sunucu belleğinde tutulur; yeniden başlatmada sıfırlanır.",
                "Tuzlama listesi öncelik sırasıdır; ekip rotası veya otomatik görev ataması değildir."));
        if (!demo) notes.addAll(snapshot.notes());
        return new Dashboard(now, demo, transit(demo, roads), OperationsRules.salt(roads, reports),
                OperationsRules.assembly(areas, counts, roads, now), OperationsRules.incidents(reports, now),
                notes);
    }

    private List<RoadDto> roadInputs(boolean demo) {
        if (demo) return demoRoads();
        var layers = twin.publicLayers();
        return layers == null ? List.of() : layers.roads();
    }

    public Transit transit(boolean demo) { return transit(demo, roadInputs(demo)); }

    private synchronized Transit transit(boolean demo, List<RoadDto> roads) {
        Instant now = clock.instant();
        String prefix = demo ? "demo:" : "observed:";
        List<Bus> buses = buses(prefix);
        List<Stop> stops = new ArrayList<>();
        for (var s : STOPS) {
            String key = prefix + s.id();
            Count current = (demo ? demoCounts : observations).get(s.id());
            Dispatch dispatched = dispatches.get(key);
            Count count = dispatched == null ? current : approvedCounts.get(key);
            boolean fresh = count != null && (demo || dispatched != null || count.observedAt().isAfter(now.minusSeconds(120)));
            Integer waiting = fresh ? count.people() : null;
            int gap = waiting == null ? 0 : Math.max(0, waiting - s.regularSeats());
            Bus bus = dispatched == null ? buses.stream().filter(b -> b.driverAvailable() && b.assignedStop() == null)
                    .filter(b -> OperationsRules.approachDelay(b.lat(), b.lng(), s.lat(), s.lng(), roads) >= 0)
                    .findFirst().orElse(null) : buses.stream().filter(b -> b.id().equals(dispatched.busId())).findFirst().orElse(null);
            int delay = bus == null ? 0 : OperationsRules.approachDelay(bus.lat(), bus.lng(), s.lat(), s.lng(), roads);
            int eta = dispatched != null ? dispatched.etaMinutes() : bus == null ? 0 : ("DEMO-01".equals(bus.id()) ? 4 : 6) + Math.max(0, delay);
            String status = dispatched != null ? "APPROVED" : waiting == null ? "NO_DATA" : gap == 0 ? "BALANCED"
                    : bus == null ? (buses.stream().anyMatch(b -> b.assignedStop() == null && b.driverAvailable()) ? "ROAD_BLOCKED" : "NO_VEHICLE") : "PROPOSED";
            Forecast forecast = waiting == null ? null : OperationsRules.forecast(waiting, 2, s.regularSeats(),
                    s.regularEta(), gap > 0 && bus != null ? bus.seats() : 0, Math.max(1, eta));
            List<String> reasons = new ArrayList<>();
            if (waiting == null) reasons.add("Güncel sayım yok; 2 dakikadan eski ölçüm kullanılmaz.");
            else {
                reasons.add(waiting + " bekleyen / yaklaşan araçta " + s.regularSeats() + " örnek boş yer");
                reasons.add("İlk araç için kapasite açığı: " + gap + " kişi");
                if (bus != null && gap > 0) reasons.add(bus.id() + ": uygun örnek şoför, " + bus.seats() + " koltuk, " + eta + " dk örnek varış");
                if (bus == null && gap > 0) reasons.add("ROAD_BLOCKED".equals(status) ? "Örnek yaklaşım koridorunda kapalı veya durumu bilinmeyen yol var; saha incelemesi gerekiyor." : "Uygun boş araç kalmadı; yeni atama yapılamaz.");
                if (delay > 0) reasons.add("Yaklaşım koridorunda buz/kar riski: örnek varış süresine " + delay + " dk eklendi.");
                if (delay < 0) reasons.add("Onaydan sonra yaklaşım koridorunda kapanma görüldü; plan yeniden incelenmeli.");
                if (roads.isEmpty()) reasons.add("Yol verisi yok; yaklaşım koşulları değerlendirilemedi.");
                if (dispatched != null) reasons.add("Onay anındaki sayım sabitlendi; sonraki kamera ölçümleri bu karşılaştırmayı değiştirmez.");
            }
            stops.add(new Stop(s.id(), s.name(), "D1 (tek hat varsayımı)", s.lat(), s.lng(), waiting,
                    count == null ? "NONE" : count.source(), count == null ? null : count.observedAt(),
                    s.regularSeats(), s.regularEta(), gap, gap > 0 && bus != null ? bus.id() : null,
                    gap > 0 && bus != null ? eta : null, status, forecast, reasons));
        }
        return new Transit("SIMULATED_FLEET", stops, buses, List.of(
                "Durak koordinatları, hat, araç, boş yer ve varış süreleri örnektir; gerçek belediye entegrasyonu yoktur.",
                "30 dakika, dakikada 2 yeni yolcu, 12 dakika sefer aralığı. İki senaryoda talep aynıdır.",
                "Ortalama bekleme: 30 dakikada biriken yolcu-dakika / toplam talep; tamamlanmış yolculuk ortalaması değildir.",
                "Kamera durak alanında kalan kişileri sayar; hangi hatta binecekleri bilinmez. Tek hatlı durak varsayılmıştır."));
    }

    private List<Bus> buses(String prefix) {
        List<Bus> result = new ArrayList<>();
        for (int i = 1; i <= 2; i++) {
            String id = "DEMO-0" + i;
            String assigned = dispatches.entrySet().stream().filter(e -> e.getKey().startsWith(prefix)
                    && e.getValue().busId().equals(id)).map(e -> e.getValue().stopId()).findFirst().orElse(null);
            result.add(new Bus(id, i == 1 ? 35 : 25, true, assigned, 39.746, 39.479 + i * .002));
        }
        return result;
    }

    public Dispatch approve(String stopId, boolean demo, String expectedBus) {
        var roads = roadInputs(demo);
        synchronized (this) {
        requireStop(stopId);
        String key = (demo ? "demo:" : "observed:") + stopId;
        if (dispatches.containsKey(key)) return dispatches.get(key); // repeat click is idempotent
        Stop stop = transit(demo, roads).stops().stream().filter(s -> s.id().equals(stopId)).findFirst().orElseThrow();
        if (!"PROPOSED".equals(stop.status()) || !Objects.equals(stop.busId(), expectedBus))
            throw new ResponseStatusException(CONFLICT, "Öneri değişti veya uygun araç/sayım yok. Ekranı yenileyin.");
        Dispatch result = new Dispatch("SIM-" + (++revision), stopId, stop.busId(), stop.extraEta(), clock.instant(), "SIMULATION");
        dispatches.put(key, result);
        approvedCounts.put(key, (demo ? demoCounts : observations).get(stopId));
        return result;
        }
    }

    public synchronized Count observe(String stopId, int people, String source, Instant observedAt) {
        requireStop(stopId);
        if (people < 0 || people > 1000 || source == null || !Set.of("CAMERA", "VIDEO", "MANUAL").contains(source))
            throw new ResponseStatusException(BAD_REQUEST, "Sayım 0–1000, kaynak CAMERA, VIDEO veya MANUAL olmalı.");
        Instant now = clock.instant();
        if (observedAt == null || observedAt.isAfter(now.plusSeconds(5)) || observedAt.isBefore(now.minusSeconds(120)))
            throw new ResponseStatusException(BAD_REQUEST, "Ölçüm zamanı son 2 dakika içinde olmalı.");
        Count previous = observations.get(stopId);
        if (previous != null && !observedAt.isAfter(previous.observedAt()))
            throw new ResponseStatusException(CONFLICT, "Eski veya tekrarlanan ölçüm.");
        Count count = new Count(people, source, observedAt);
        observations.put(stopId, count);
        return count;
    }

    public void setOccupancy(long areaId, int people, boolean demo) {
        if (people < 0 || people > 100000) throw new ResponseStatusException(BAD_REQUEST, "Sayım 0–100000 olmalı.");
        boolean exists = demo ? demoAreas().stream().anyMatch(a -> a.id() == areaId)
                : repo.assemblyPoints().stream().anyMatch(a -> a.id() == areaId);
        if (!exists) throw new ResponseStatusException(NOT_FOUND, "Toplanma alanı bulunamadı.");
        synchronized (this) { (demo ? demoOccupancy : occupancy).put(areaId, new Occupancy(people, clock.instant())); }
    }

    public synchronized Map<String, String> resetObservedSimulation() {
        dispatches.keySet().removeIf(k -> k.startsWith("observed:"));
        approvedCounts.keySet().removeIf(k -> k.startsWith("observed:"));
        return Map.of("status", "RESET");
    }

    private static void requireStop(String id) {
        if (STOPS.stream().noneMatch(s -> s.id().equals(id))) throw new ResponseStatusException(NOT_FOUND, "Durak bulunamadı.");
    }
    static List<AssemblyDto> demoAreas() {
        return List.of(new AssemblyDto(9001, "Merkez park · demo", "Merkez", 39.750, 39.490, 100),
                new AssemblyDto(9002, "Spor alanı · demo", "Merkez", 39.756, 39.493, 80),
                new AssemblyDto(9003, "Okul bahçesi · demo", "Merkez", 39.760, 39.497, 100));
    }
    static List<RoadDto> demoRoads() {
        return List.of(
                new RoadDto("demo-hospital", "Hastane bağlantısı · demo", "primary",
                        List.of(new double[]{39.735,39.502}, new double[]{39.738,39.506}), RoadCondition.ICE,
                        List.of("Demo: buzlanma bildirimi"), TrafficLevel.HEAVY, List.of("Demo trafik"), null),
                new RoadDto("demo-campus", "Kampüs yolu · demo", "secondary",
                        List.of(new double[]{39.768,39.482}, new double[]{39.774,39.485}), RoadCondition.SNOW,
                        List.of("Demo: kar yağışı"), TrafficLevel.MODERATE, List.of(), null),
                new RoadDto("demo-center", "Merkez bağlantısı · demo", "residential",
                        List.of(new double[]{39.742,39.481}, new double[]{39.745,39.485}), RoadCondition.ICE_RISK,
                        List.of("Demo: zemin sıcaklığı -2 °C"), TrafficLevel.FREE, List.of(), null));
    }
    static List<ReportRow> demoReports(Instant now) {
        List<ReportRow> reports = new ArrayList<>();
        for (int i = 0; i < 5; i++) reports.add(new ReportRow(9900+i, "IHBAR", "SU_KANALIZASYON", "Demo kayıt",
                39.751 + i*.0001, 39.494, "Merkez", 3, i < 2 ? "RESOLVED" : "RECEIVED", 0,
                now.minusSeconds((i+1)*86400L), now));
        reports.add(new ReportRow(9999, "IHBAR", "KAR_BUZLANMA", "Demo buzlanma",39.736,39.503,
                "Merkez",4,"RECEIVED",0,now.minusSeconds(3600),now));
        return reports;
    }
}
