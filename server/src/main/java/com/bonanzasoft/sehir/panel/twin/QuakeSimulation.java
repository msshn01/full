package com.bonanzasoft.sehir.panel.twin;

import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.AssemblyRow;
import com.bonanzasoft.sehir.panel.twin.TwinGeoData.Neighborhood;
import com.bonanzasoft.sehir.panel.twin.TwinGeoData.Road;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import org.springframework.stereotype.Service;

/**
 * Dijital ikizde deprem senaryosu: "şu büyüklükte deprem şurada olursa şehir ne durumda olur?". Veritabanına
 * hiçbir şey yazmaz; mahalleleri, yolları ve toplanma alanlarını {@link QuakeModel} ile yorumlar.
 */
@Service
public class QuakeSimulation {

    public record Preset(String id, String label, String description, double lat, double lng, double magnitude,
                         double depthKm, int localHour) {
    }

    /** Boş alanlar hazır senaryodan (yoksa 1992) gelir. */
    public record Request(String preset, Double lat, Double lng, Double magnitude, Double depthKm,
                          Integer localHour) {
    }

    public record Scenario(String preset, String label, double lat, double lng, double magnitude, double depthKm,
                           int localHour, double cityCenterMmi, String cityCenterRoman) {
    }

    public record Totals(int population, int trapped, int injured, int needShelter, int severeNeighborhoods,
                         int roadsHighRisk, Integer shelterCapacity, Integer shelterGap,
                         int knownAssemblyCapacity, boolean assemblyCapacityComplete) {
    }

    /** severity: LOW, MEDIUM, HIGH, SEVERE (şiddet VI altı, VI-VII, VII-VIII, VIII üstü). */
    public record HoodImpact(String id, String name, double[] center, int population, double mmi, String mmiRoman,
                             double distanceKm, double heavyDamageShare, double moderateDamageShare, int trapped,
                             int injured, int needShelter, String assignedAssembly, String severity, int rank) {
    }

    /** risk: LOW, MEDIUM, HIGH. */
    public record RoadImpact(String id, double mmi, String risk, String reason) {
    }

    public record AssemblyLoad(long id, String name, double lat, double lng, Integer capacity, int demand,
                               Double loadRatio) {
    }

    public record Result(Scenario scenario, Totals totals, List<HoodImpact> neighborhoods, List<RoadImpact> roads,
                         List<AssemblyLoad> assemblyPoints, List<String> priorities, List<String> notes,
                         String modelStatus) {
    }

    public static final List<Preset> PRESETS = List.of(
            new Preset("ERZINCAN_1992", "1992 konum/büyüklük girdili temsili senaryo",
                    "13 Mart 1992, 19:18. Kuzey Anadolu Fayı, şehrin güneydoğusu. Merkez üssü kaynaklara göre yaklaşık.",
                    39.71, 39.63, 6.8, 10, 19),
            new Preset("NAF_72_NIGHT", "Şehrin altında M7.2, gece (varsayımsal)",
                    "Varsayımsal merkez ve büyüklük; bir en kötü durum sınırı veya fay modeli değildir. Saat 03:00.",
                    39.745, 39.50, 7.2, 12, 3),
            new Preset("MODERATE_58", "Batıda M5.8, gündüz (varsayımsal)",
                    "Orta büyüklükte deprem, şehrin ~17 km batısında, saat 14:00.",
                    39.78, 39.30, 5.8, 8, 14));

    /** OSM'de adı olmayan yollara verilen genel adlar (öncelik listesinde anlamsız). */
    private static final java.util.Set<String> GENERIC_ROAD_NAMES =
            java.util.Set.of("Ana yol", "Birincil yol", "İkincil yol", "Bağlantı yolu");

    private static final double CITY_LAT = 39.7500;
    private static final double CITY_LNG = 39.4920;

    private final TwinGeoData geo;
    private final TwinDataRepository repo;

    public QuakeSimulation(TwinGeoData geo, TwinDataRepository repo) {
        this.geo = geo;
        this.repo = repo;
    }

    public Result run(Request req) {
        Preset base = PRESETS.stream().filter(p -> req != null && p.id().equals(req.preset())).findFirst()
                .orElse(PRESETS.get(0));
        double lat = pick(req == null ? null : req.lat(), base.lat());
        double lng = pick(req == null ? null : req.lng(), base.lng());
        double mag = pick(req == null ? null : req.magnitude(), base.magnitude());
        double depth = pick(req == null ? null : req.depthKm(), base.depthKm());
        int hour = req == null || req.localHour() == null ? base.localHour() : req.localHour();
        validate(lat, lng, mag, depth, hour);

        boolean matchesPreset = lat == base.lat() && lng == base.lng() && mag == base.magnitude()
                && depth == base.depthKm() && hour == base.localHour();
        String presetId = matchesPreset ? base.id() : "CUSTOM";
        String label = presetId.equals("CUSTOM")
                ? String.format(Locale.ROOT, "Özel senaryo: M%.1f, %d km derinlik, saat %02d:00", mag,
                        Math.round(depth), hour)
                : base.label();

        // ---- mahalleler
        List<AssemblyRow> assembly = repo.assemblyPoints();
        Map<Long, Integer> demand = new LinkedHashMap<>();
        List<HoodImpact> hoods = new ArrayList<>();
        int pop = 0;
        int trapped = 0;
        int injured = 0;
        int shelter = 0;
        for (Neighborhood n : geo.neighborhoods()) {
            double km = Geo.distanceM(lat, lng, n.centerLat(), n.centerLng()) / 1000;
            double mmi = QuakeModel.mmi(mag, km, depth);
            int t = QuakeModel.trapped(n.population(), mmi, hour);
            int i = QuakeModel.injured(n.population(), mmi, hour);
            int s = QuakeModel.needShelter(n.population(), mmi);
            AssemblyRow nearest = assembly.stream().min(Comparator.comparingDouble(
                    a -> Geo.distanceM(n.centerLat(), n.centerLng(), a.lat(), a.lng()))).orElse(null);
            if (nearest != null) {
                demand.merge(nearest.id(), s, Integer::sum);
            }
            pop += n.population();
            trapped += t;
            injured += i;
            shelter += s;
            hoods.add(new HoodImpact(n.id(), n.name(), new double[] {n.centerLat(), n.centerLng()}, n.population(),
                    round1(mmi), QuakeModel.roman(mmi), round1(km), round3(QuakeModel.heavyDamageShare(mmi)),
                    round3(QuakeModel.moderateDamageShare(mmi)), t, i, s,
                    nearest == null ? null : nearest.name(), severity(mmi), 0));
        }
        hoods.sort(Comparator.comparingInt(HoodImpact::trapped).reversed()
                .thenComparing(Comparator.comparingDouble(HoodImpact::mmi).reversed()));
        List<HoodImpact> ranked = new ArrayList<>(hoods.size());
        for (int k = 0; k < hoods.size(); k++) {
            HoodImpact h = hoods.get(k);
            ranked.add(new HoodImpact(h.id(), h.name(), h.center(), h.population(), h.mmi(), h.mmiRoman(),
                    h.distanceKm(), h.heavyDamageShare(), h.moderateDamageShare(), h.trapped(), h.injured(),
                    h.needShelter(), h.assignedAssembly(), h.severity(), k + 1));
        }

        // ---- yollar
        List<RoadImpact> roads = new ArrayList<>();
        List<Road> highRoads = new ArrayList<>();
        for (Road r : geo.roads()) {
            double[] mid = r.points().get(r.points().size() / 2);
            double mmi = QuakeModel.mmi(mag, Geo.distanceM(lat, lng, mid[0], mid[1]) / 1000, depth);
            String risk = mmi >= 8.5 ? "HIGH" : mmi >= 7.5 ? "MEDIUM" : "LOW";
            String reason = switch (risk) {
                case "HIGH" -> "Temsili gösterge " + QuakeModel.roman(mmi) + ": yol/bina envanteri olmadan kapanma tahmini yapılamaz; inceleme adayı";
                case "MEDIUM" -> "Temsili gösterge " + QuakeModel.roman(mmi) + ": yolun geçilebilirliği bilinmiyor";
                default -> "Temsili gösterge " + QuakeModel.roman(mmi) + ": düşük gösterge yolun açık olduğunu kanıtlamaz";
            };
            if ("HIGH".equals(risk)) {
                highRoads.add(r);
            }
            roads.add(new RoadImpact(r.id(), round1(mmi), risk, reason));
        }

        // ---- toplanma alanları
        List<AssemblyLoad> loads = new ArrayList<>();
        int capacity = 0;
        for (AssemblyRow a : assembly) {
            int d = demand.getOrDefault(a.id(), 0);
            capacity += a.capacity() == null ? 0 : Math.max(0, a.capacity());
            loads.add(new AssemblyLoad(a.id(), a.name(), a.lat(), a.lng(), a.capacity(), d,
                    a.capacity() == null || a.capacity() <= 0 ? null : round2(d / (double) a.capacity())));
        }
        loads.sort(Comparator.comparing((AssemblyLoad l) -> l.loadRatio() == null ? 0 : l.loadRatio()).reversed());

        double centerMmi = QuakeModel.mmi(mag, Geo.distanceM(lat, lng, CITY_LAT, CITY_LNG) / 1000, depth);
        int severe = (int) ranked.stream().filter(h -> "SEVERE".equals(h.severity())).count();
        Totals totals = new Totals(pop, trapped, injured, shelter, severe, highRoads.size(), null, null, capacity,
                !assembly.isEmpty() && assembly.stream().allMatch(a -> a.capacity() != null && a.capacity() > 0));
        Scenario scenario = new Scenario(presetId, label, lat, lng, mag, depth, hour, round1(centerMmi),
                QuakeModel.roman(centerMmi));
        return new Result(scenario, totals, ranked, roads, loads, priorities(ranked, loads, totals, highRoads, hour),
                notes(), "ILLUSTRATIVE_UNVALIDATED");
    }

    private static List<String> priorities(List<HoodImpact> hoods, List<AssemblyLoad> loads, Totals totals,
                                           List<Road> highRoads, int hour) {
        List<String> out = new ArrayList<>();
        List<HoodImpact> sar = hoods.stream().filter(h -> h.trapped() > 0).limit(3).toList();
        if (!sar.isEmpty()) {
            out.add("Temsili senaryoda inceleme sırası: " + String.join(", ", sar.stream()
                    .map(h -> h.name() + " (≈" + approx(h.trapped()) + " demo kişi, temsili gösterge " + h.mmiRoman() + ")")
                    .toList()) + ".");
        }
        out.add("Barınma kapasitesi ve açığı bilinmiyor: geçici barınma tesislerinin doğrulanmış envanteri yok. "
                + "Toplanma alanı kapasitesi barınma kapasitesi yerine kullanılamaz.");
        out.add("Bilinen toplanma alanı kapasitesi: " + totals.knownAssemblyCapacity() + " kişi. "
                + (totals.assemblyCapacityComplete() ? "" : "Kapasite envanteri eksik. ")
                + "Alan yükleri, senaryo sayısının en yakın alana dağıtıldığı temsili bir denemedir; gerçek tahliye planı değildir.");
        List<AssemblyLoad> over = loads.stream().filter(l -> l.loadRatio() != null && l.loadRatio() > 1).limit(2)
                .toList();
        for (AssemblyLoad l : over) {
            out.add(l.name() + " kapasitesinin %" + Math.round(l.loadRatio() * 100)
                    + "'i kadar temsili yük: alternatif kapasite ve erişim sahada incelenmeli.");
        }
        if (!highRoads.isEmpty()) {
            List<String> names = highRoads.stream()
                    .sorted(Comparator.comparingInt(QuakeSimulation::classRank).reversed())
                    .map(Road::name).filter(n -> !GENERIC_ROAD_NAMES.contains(n)).distinct().limit(3).toList();
            out.add(highRoads.size() + " yol parçası temsili senaryoda inceleme adayı; gerçek hasar veya geçiş durumu bilinmiyor."
                    + (names.isEmpty() ? "" : " Önce kontrol edilecek ana yollar: " + String.join(", ", names) + "."));
        }
        if (QuakeModel.indoorShare(hour) >= 0.85) {
            out.add("Gece senaryosunda içeride bulunma oranı varsayımsal olarak artırılmıştır; gerçek kişi dağılımı bilinmiyor.");
        }
        if (sar.isEmpty()) {
            out.add("Temsili hesap düşük çıktı; gerçek hasar yokluğu veya müdahalenin yeterli olduğu sonucu çıkarılamaz.");
        }
        return out;
    }

    private static List<String> notes() {
        return List.of(
                "TEMSİLİ SENARYO: gerçek deprem tahmini, hasar tespiti veya operasyon talimatı değildir.",
                "Model ILLUSTRATIVE_UNVALIDATED: katsayılar ve hasar/insan etkisi oranları doğrulanmamış demo varsayımlarıdır. Bilimsel kaynak veya 1992 kalibrasyonu iddiası yoktur.",
                "Bina stoku, yapım yılı, taşıyıcı sistem, malzeme, zemin etüdü ve mühendislik incelemesi yok; bina dayanıklılığı belirlenemez.",
                "Nüfuslar ve mahalle sınırları tahminidir. 1992 seçeneği yalnızca yaklaşık girdi örneğidir; geçmiş olayın yeniden üretimi değildir.",
                "Toplanma alanı ile geçici barınma tesisi farklıdır. Barınma kapasitesi/açığı hesaplanmamıştır.");
    }

    private static void validate(double lat, double lng, double mag, double depth, int hour) {
        if (!Double.isFinite(lat) || !Double.isFinite(lng) || lat < 39.3 || lat > 40.2 || lng < 38.9 || lng > 40.1) {
            throw new IllegalArgumentException("Merkez üssü Erzincan çevresinde olmalı (enlem 39.3-40.2, boylam 38.9-40.1)");
        }
        if (!Double.isFinite(mag) || mag < 4 || mag > 8) {
            throw new IllegalArgumentException("Büyüklük 4.0 ile 8.0 arasında olmalı");
        }
        if (!Double.isFinite(depth) || depth < 2 || depth > 50) {
            throw new IllegalArgumentException("Derinlik 2 ile 50 km arasında olmalı");
        }
        if (hour < 0 || hour > 23) {
            throw new IllegalArgumentException("Saat 0 ile 23 arasında olmalı");
        }
    }

    private static String severity(double mmi) {
        return mmi >= 8 ? "SEVERE" : mmi >= 7 ? "HIGH" : mmi >= 6 ? "MEDIUM" : "LOW";
    }

    private static int classRank(Road r) {
        return switch (r.roadClass() == null ? "" : r.roadClass()) {
            case "trunk" -> 3;
            case "primary" -> 2;
            case "secondary" -> 1;
            default -> 0;
        };
    }

    /** Sahte kesinlik olmasın: 50'den büyük sayılar 10'a yuvarlanır. */
    static String approx(int n) {
        return n > 50 ? String.valueOf(Math.round(n / 10.0) * 10) : String.valueOf(n);
    }

    private static double pick(Double v, double fallback) {
        return v == null ? fallback : v;
    }

    private static double round1(double v) {
        return Math.round(v * 10) / 10.0;
    }

    private static double round2(double v) {
        return Math.round(v * 100) / 100.0;
    }

    private static double round3(double v) {
        return Math.round(v * 1000) / 1000.0;
    }
}
