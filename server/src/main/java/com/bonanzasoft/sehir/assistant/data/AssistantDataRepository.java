package com.bonanzasoft.sehir.assistant.data;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

/**
 * Asistanın veritabanından SADECE OKUMA yaptığı yer. Tablolar db/schema.sql sözleşmesine göre
 * doğrudan sorgulanır; böylece diğer alanların entity sınıflarına bağımlı kalınmaz.
 * Kişisel veri (device_id, tam koordinat) asistana verilmez.
 */
@Repository
public class AssistantDataRepository {

    public record ReportSummary(long id, String type, String category, String description, String neighborhood,
                                int urgency, String status, int supportCount, Instant createdAt) {
    }

    public record AssemblyPoint(long id, String name, String neighborhood, double lat, double lng, Integer capacity) {
    }

    public record Announcement(long id, String title, String body, String level, Instant createdAt) {
    }

    private final NamedParameterJdbcTemplate jdbc;

    public AssistantDataRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * @param neighborhood mahalle adının bir parçası (büyük/küçük harf duyarsız), null ise hepsi
     * @param category     kategori değeri (ör. AYDINLATMA), null ise hepsi
     * @param onlyOpen     true ise çözülmemiş ihbarlar
     */
    public List<ReportSummary> findReports(String neighborhood, String category, boolean onlyOpen, int limit) {
        StringBuilder sql = new StringBuilder("""
                SELECT id, type, category, description, neighborhood, urgency, status, support_count, created_at
                FROM reports WHERE 1 = 1""");
        MapSqlParameterSource params = new MapSqlParameterSource();
        if (neighborhood != null && !neighborhood.isBlank()) {
            sql.append(" AND LOWER(neighborhood) LIKE :neighborhood");
            params.addValue("neighborhood", "%" + neighborhood.strip().toLowerCase(Locale.forLanguageTag("tr")) + "%");
        }
        if (category != null && !category.isBlank()) {
            sql.append(" AND category = :category");
            params.addValue("category", category.strip().toUpperCase(Locale.ROOT));
        }
        if (onlyOpen) {
            sql.append(" AND status <> 'RESOLVED'");
        }
        sql.append(" ORDER BY created_at DESC, id DESC LIMIT :limit");
        params.addValue("limit", limit);
        return jdbc.query(sql.toString(), params, (rs, i) -> new ReportSummary(
                rs.getLong("id"), rs.getString("type"), rs.getString("category"), rs.getString("description"),
                rs.getString("neighborhood"), rs.getInt("urgency"), rs.getString("status"),
                rs.getInt("support_count"), instant(rs, "created_at")));
    }

    public List<AssemblyPoint> findAssemblyPoints() {
        return jdbc.query("SELECT id, name, neighborhood, lat, lng, capacity FROM assembly_points ORDER BY id",
                new MapSqlParameterSource(), (rs, i) -> new AssemblyPoint(
                        rs.getLong("id"), rs.getString("name"), rs.getString("neighborhood"),
                        rs.getDouble("lat"), rs.getDouble("lng"), (Integer) rs.getObject("capacity")));
    }

    public List<Announcement> findAnnouncements(int limit) {
        return jdbc.query("SELECT id, title, body, level, created_at FROM announcements "
                        + "ORDER BY created_at DESC, id DESC LIMIT :limit",
                new MapSqlParameterSource("limit", limit), (rs, i) -> new Announcement(
                        rs.getLong("id"), rs.getString("title"), rs.getString("body"),
                        rs.getString("level"), instant(rs, "created_at")));
    }

    private static Instant instant(ResultSet rs, String column) throws SQLException {
        Timestamp ts = rs.getTimestamp(column);
        return ts == null ? null : ts.toInstant();
    }
}
