package com.bonanzasoft.sehir.emergency.assembly;

import com.bonanzasoft.sehir.emergency.safety.SafetyCheckService;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/** En yakın acil toplanma alanları ({@code assembly_points}). Asistan aynı tabloyu kendi aracıyla okur. */
@Service
public class AssemblyPointService {

    static final int MAX_LIMIT = 50;

    private final JdbcTemplate jdbc;

    public AssemblyPointService(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * @param lat, lng kullanıcının konumu; ikisi de yoksa tüm alanlar mesafesiz, ada göre döner
     * @param limit    en fazla kaç alan (1-50)
     */
    public List<AssemblyPointDto> findNearest(Double lat, Double lng, int limit) {
        int max = Math.max(1, Math.min(limit, MAX_LIMIT));
        boolean located = lat != null && lng != null && Math.abs(lat) <= 90 && Math.abs(lng) <= 180;
        List<AssemblyPointDto> all = jdbc.query(
                "SELECT id, name, neighborhood, lat, lng, capacity FROM assembly_points ORDER BY name",
                (rs, i) -> {
                    double pLat = rs.getDouble("lat");
                    double pLng = rs.getDouble("lng");
                    int cap = rs.getInt("capacity");
                    Integer capacity = rs.wasNull() ? null : cap;
                    Double km = located
                            ? Math.round(SafetyCheckService.distanceKm(lat, lng, pLat, pLng) * 100) / 100.0
                            : null;
                    return new AssemblyPointDto(rs.getLong("id"), rs.getString("name"), rs.getString("neighborhood"),
                            pLat, pLng, capacity, km, directionsUrl(pLat, pLng));
                });
        if (!located) return all.stream().limit(max).toList();
        return all.stream().sorted(Comparator.comparingDouble(AssemblyPointDto::distanceKm)).limit(max).toList();
    }

    static String directionsUrl(double lat, double lng) {
        return String.format(Locale.ROOT,
                "https://www.google.com/maps/dir/?api=1&destination=%.6f,%.6f&travelmode=walking", lat, lng);
    }
}
