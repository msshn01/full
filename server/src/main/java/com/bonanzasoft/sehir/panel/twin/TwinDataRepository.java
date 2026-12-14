package com.bonanzasoft.sehir.panel.twin;

import java.sql.Array;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Dijital ikizin veritabanından SADECE OKUDUĞU yer (db/schema.sql tabloları: reports, safety_checks,
 * assembly_points). Okuma başarısızsa 503 döner; veri yokluğu sıfır kayıt olarak yorumlanmaz.
 */
@Repository
public class TwinDataRepository {

    public record ReportRow(long id, String type, String category, String description, double lat, double lng,
                            String neighborhood, int urgency, String status, int supportCount, Instant createdAt,
                            Instant updatedAt) {

        /**
         * Geçmiş bir andaki durum. Durum geçmişi tutulmuyor: ihbar {@code at} anından sonra güncellendiyse o anda
         * durumu bilinmiyor olarak işaretlenir.
         */
        public ReportRow asOf(Instant at) {
            if (updatedAt == null || !updatedAt.isAfter(at)) {
                return this;
            }
            return new ReportRow(id, type, category, description, lat, lng, neighborhood, urgency, "UNKNOWN",
                    supportCount, createdAt, updatedAt);
        }
    }

    public record SafetyRow(String deviceId, String status, Double lat, Double lng, List<String> needs,
                            Instant createdAt) {
    }

    public record AssemblyRow(long id, String name, String neighborhood, double lat, double lng, Integer capacity) {
    }

    private static final Logger log = LoggerFactory.getLogger(TwinDataRepository.class);

    private final NamedParameterJdbcTemplate jdbc;

    public TwinDataRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** {@code at} anına kadar oluşturulmuş ihbarlar (son 30 gün). */
    public List<ReportRow> reports(Instant at) {
        try {
            return jdbc.query("""
                            SELECT id, type, category, description, lat, lng, neighborhood, urgency, status,
                                   support_count, created_at, updated_at
                            FROM reports WHERE created_at <= :at AND created_at >= :from
                            ORDER BY created_at DESC LIMIT 2000""",
                    new MapSqlParameterSource().addValue("at", Timestamp.from(at))
                            .addValue("from", Timestamp.from(at.minusSeconds(30L * 24 * 3600))),
                    (rs, i) -> new ReportRow(rs.getLong("id"), rs.getString("type"), rs.getString("category"),
                            rs.getString("description"), rs.getDouble("lat"), rs.getDouble("lng"),
                            rs.getString("neighborhood"), rs.getInt("urgency"), rs.getString("status"),
                            rs.getInt("support_count"), instant(rs, "created_at"), instant(rs, "updated_at")));
        } catch (RuntimeException e) {
            log.warn("İkiz: ihbarlar okunamadı: {}", e.getMessage());
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                    "Dijital ikiz veri kaynağı okunamadı; sıfır kayıt olarak yorumlanamaz.", e);
        }
    }

    /** Her cihazın {@code at} anındaki son güvenlik bildirimi (son 48 saat). */
    public List<SafetyRow> latestSafetyChecks(Instant at) {
        try {
            List<SafetyRow> rows = jdbc.query("""
                            SELECT device_id, status, lat, lng, needs, created_at FROM safety_checks
                            WHERE created_at <= :at AND created_at >= :from
                            ORDER BY created_at DESC LIMIT 20000""",
                    new MapSqlParameterSource().addValue("at", Timestamp.from(at))
                            .addValue("from", Timestamp.from(at.minusSeconds(48L * 3600))),
                    (rs, i) -> new SafetyRow(rs.getString("device_id"), rs.getString("status"),
                            (Double) rs.getObject("lat", Double.class), (Double) rs.getObject("lng", Double.class),
                            needs(rs), instant(rs, "created_at")));
            Map<String, SafetyRow> latest = new LinkedHashMap<>();
            for (SafetyRow r : rows) {
                latest.putIfAbsent(r.deviceId(), r);
            }
            return new ArrayList<>(latest.values());
        } catch (RuntimeException e) {
            log.warn("İkiz: güvenlik bildirimleri okunamadı: {}", e.getMessage());
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                    "Dijital ikiz veri kaynağı okunamadı; sıfır kayıt olarak yorumlanamaz.", e);
        }
    }

    /** {@code from} (hariç) ile {@code to} arasındaki bütün güvenlik bildirimleri (zaman çizelgesi için). */
    public List<SafetyRow> safetyChecksBetween(Instant from, Instant to) {
        try {
            return jdbc.query("""
                            SELECT device_id, status, lat, lng, needs, created_at FROM safety_checks
                            WHERE created_at > :from AND created_at <= :to ORDER BY created_at LIMIT 50000""",
                    new MapSqlParameterSource().addValue("from", Timestamp.from(from))
                            .addValue("to", Timestamp.from(to)),
                    (rs, i) -> new SafetyRow(rs.getString("device_id"), rs.getString("status"),
                            (Double) rs.getObject("lat", Double.class), (Double) rs.getObject("lng", Double.class),
                            needs(rs), instant(rs, "created_at")));
        } catch (RuntimeException e) {
            log.warn("İkiz: güvenlik bildirimleri okunamadı: {}", e.getMessage());
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                    "Dijital ikiz veri kaynağı okunamadı; sıfır kayıt olarak yorumlanamaz.", e);
        }
    }

    public List<AssemblyRow> assemblyPoints() {
        try {
            return jdbc.query("SELECT id, name, neighborhood, lat, lng, capacity FROM assembly_points ORDER BY id",
                    new MapSqlParameterSource(), (rs, i) -> new AssemblyRow(rs.getLong("id"), rs.getString("name"),
                            rs.getString("neighborhood"), rs.getDouble("lat"), rs.getDouble("lng"),
                            (Integer) rs.getObject("capacity", Integer.class)));
        } catch (RuntimeException e) {
            log.warn("İkiz: toplanma alanları okunamadı: {}", e.getMessage());
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                    "Dijital ikiz veri kaynağı okunamadı; sıfır kayıt olarak yorumlanamaz.", e);
        }
    }

    private static List<String> needs(ResultSet rs) throws SQLException {
        Object raw = rs.getObject("needs");
        Object[] values = null;
        if (raw instanceof Array arr) {
            values = (Object[]) arr.getArray();
        } else if (raw instanceof Object[] objs) {
            values = objs;
        }
        List<String> out = new ArrayList<>();
        if (values != null) {
            for (Object v : values) {
                if (v != null) {
                    out.add(v.toString());
                }
            }
        }
        return out;
    }

    private static Instant instant(ResultSet rs, String column) throws SQLException {
        Timestamp ts = rs.getTimestamp(column);
        return ts == null ? null : ts.toInstant();
    }
}
