package com.bonanzasoft.sehir.emergency.safety;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.web.server.ResponseStatusException;

/**
 * Güvendeyim / yardım bildirimleri. İki kaynaktan gelir:
 * <ul>
 *   <li>Mobil uygulama (internet varken), {@code X-Device-Id} = uygulamanın UUID'si.</li>
 *   <li>LoRa ağının MERKEZ kartı (Wi-Fi ile), {@code X-Device-Id} = {@code mesh-<kişi kimliği>}.
 *       Kişiler arası sohbet mesajları kart tarafından hiçbir zaman gönderilmez; sadece durum kaydı gelir.</li>
 * </ul>
 */
@Service
public class SafetyCheckService {

    /** Kartın ihtiyaç adları → ortak kriz kategorileri (CLAUDE.md "Kategoriler"). Listede olmayanlar olduğu gibi kalır. */
    static final Map<String, String> NEED_ALIASES = Map.ofEntries(
            Map.entry("MAHSUR", "ENKAZ"),
            Map.entry("COKME", "ENKAZ"),
            Map.entry("YANIMDA_YARALI", "YARALI"),
            Map.entry("SU", "SU_GIDA"),
            Map.entry("GIDA", "SU_GIDA"),
            Map.entry("ILAC", "ILAC_SAGLIK"),
            Map.entry("SAGLIK", "ILAC_SAGLIK"),
            Map.entry("GAZ", "GAZ_KACAGI"));

    static final int MAX_NEEDS = 16;
    static final int SUMMARY_ROWS = 5000;
    static final int MAX_HELP_POINTS = 500;
    /** Toplanma alanına bundan uzak bildirimler "Diğer" bölgesine düşer. */
    static final double REGION_RADIUS_KM = 5.0;
    static final String OTHER_REGION = "Diğer";
    static final String NO_LOCATION_REGION = "Konum yok";

    private final SafetyCheckRepository repository;

    public SafetyCheckService(SafetyCheckRepository repository) {
        this.repository = repository;
    }

    public SafetyCheckDto record(String deviceId, String status, Double lat, Double lng, List<String> needs) {
        String device = deviceId == null ? "" : deviceId.trim();
        if (device.isEmpty() || device.length() > 64) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "X-Device-Id başlığı gerekli");
        }
        SafetyStatus parsed = parseStatus(status);
        if ((lat == null) != (lng == null) || (lat != null &&
                (!Double.isFinite(lat) || !Double.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180))) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Enlem/boylam birlikte ve geçerli aralıkta olmalıdır");
        }
        boolean hasLocation = validLocation(lat, lng);
        return repository.insert(device, parsed, hasLocation ? lat : null, hasLocation ? lng : null,
                parsed == SafetyStatus.SAFE ? List.of() : normalizeNeeds(needs));
    }

    public SafetySummaryDto summary() {
        // Her cihazın son bildirimi (satırlar en yeni önce gelir)
        Set<String> seen = new HashSet<>();
        List<SafetyCheckRepository.Row> latest = new ArrayList<>();
        for (SafetyCheckRepository.Row row : repository.findLatest(SUMMARY_ROWS)) {
            if (seen.add(row.deviceId())) latest.add(row);
        }

        List<SafetyCheckRepository.Point> points = repository.assemblyPoints();
        int safe = 0;
        int needHelp = 0;
        Map<String, Integer> needs = new LinkedHashMap<>();
        Map<String, int[]> regions = new HashMap<>();
        List<SafetySummaryDto.HelpPoint> helpPoints = new ArrayList<>();

        for (SafetyCheckRepository.Row row : latest) {
            boolean help = SafetyStatus.NEED_HELP.name().equals(row.status());
            if (help) {
                needHelp++;
                for (String need : row.needs()) needs.merge(need, 1, Integer::sum);
                if (row.lat() != null && row.lng() != null && helpPoints.size() < MAX_HELP_POINTS) {
                    helpPoints.add(new SafetySummaryDto.HelpPoint(row.lat(), row.lng(), row.needs(),
                            row.createdAt(), row.deviceId().startsWith("mesh-")));
                }
            } else {
                safe++;
            }
            int[] counts = regions.computeIfAbsent(regionOf(row, points), k -> new int[2]);
            counts[help ? 1 : 0]++;
        }

        List<SafetySummaryDto.Region> regionList = new ArrayList<>();
        regions.forEach((name, c) -> regionList.add(new SafetySummaryDto.Region(name, c[0], c[1])));
        regionList.sort(Comparator.comparingInt(SafetySummaryDto.Region::needHelp).reversed()
                .thenComparing(Comparator.comparingInt(SafetySummaryDto.Region::safe).reversed())
                .thenComparing(SafetySummaryDto.Region::name));

        Map<String, Integer> sortedNeeds = new LinkedHashMap<>();
        needs.entrySet().stream()
                .sorted(Map.Entry.<String, Integer>comparingByValue().reversed().thenComparing(Map.Entry.comparingByKey()))
                .forEach(e -> sortedNeeds.put(e.getKey(), e.getValue()));

        return new SafetySummaryDto(safe, needHelp, safe + needHelp, sortedNeeds, regionList, helpPoints,
                Instant.now());
    }

    /** Uygulama LoRa kişi kimliğini verdiyse kart kaydıyla aynı anahtar: {@code mesh-<KİŞİ>} (gateway.c ile aynı). */
    static String deviceKey(String deviceId, String meshId) {
        if (meshId != null && meshId.trim().matches("[0-9A-Fa-f]{8}")) {
            return "mesh-" + meshId.trim().toUpperCase(Locale.ROOT);
        }
        return deviceId;
    }

    static SafetyStatus parseStatus(String status) {
        if (status != null) {
            String s = status.trim().toUpperCase(Locale.ROOT);
            if (s.equals("SAFE") || s.equals("GUVENDE")) return SafetyStatus.SAFE;
            if (s.equals("NEED_HELP") || s.equals("YARDIM")) return SafetyStatus.NEED_HELP;
        }
        throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "status SAFE ya da NEED_HELP olmalı");
    }

    /** Kart konum yokken 0,0 gönderir; geçersiz koordinatlar "konum yok" sayılır. */
    static boolean validLocation(Double lat, Double lng) {
        if (lat == null || lng == null || lat.isNaN() || lng.isNaN()) return false;
        if (Math.abs(lat) > 90 || Math.abs(lng) > 180) return false;
        return !(Math.abs(lat) < 1e-6 && Math.abs(lng) < 1e-6);
    }

    static List<String> normalizeNeeds(List<String> needs) {
        Set<String> out = new LinkedHashSet<>();
        if (needs == null) return List.of();
        for (String raw : needs) {
            if (raw == null) continue;
            String key = raw.trim().toUpperCase(Locale.ROOT).replace(' ', '_');
            if (key.isEmpty() || key.length() > 32 || !key.matches("[A-Z0-9_]+")) continue;
            out.add(NEED_ALIASES.getOrDefault(key, key));
            if (out.size() >= MAX_NEEDS) break;
        }
        return List.copyOf(out);
    }

    static String regionOf(SafetyCheckRepository.Row row, List<SafetyCheckRepository.Point> points) {
        if (row.lat() == null || row.lng() == null) return NO_LOCATION_REGION;
        String best = null;
        double bestKm = Double.MAX_VALUE;
        for (SafetyCheckRepository.Point p : points) {
            double km = distanceKm(row.lat(), row.lng(), p.lat(), p.lng());
            if (km < bestKm) {
                bestKm = km;
                best = p.neighborhood();
            }
        }
        return best != null && bestKm <= REGION_RADIUS_KM ? best : OTHER_REGION;
    }

    /** Haversine, km. */
    public static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
        double dLat = Math.toRadians(lat2 - lat1);
        double dLng = Math.toRadians(lng2 - lng1);
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2) + Math.cos(Math.toRadians(lat1))
                * Math.cos(Math.toRadians(lat2)) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
        return 6371.0 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
    }
}
