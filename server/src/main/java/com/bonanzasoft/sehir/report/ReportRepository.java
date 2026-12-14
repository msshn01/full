package com.bonanzasoft.sehir.report;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.stereotype.Repository;

/** {@code reports} tablosu. Sade JDBC: tablo şemadaki haliyle kullanılır. */
@Repository
public class ReportRepository {

    /** deviceId yalnızca sahiplik kontrolü içindir, dışarı verilmez. */
    public record Row(ReportDto report, String deviceId) {
    }

    /** Boş bırakılan alan filtrelenmez. box: yakınlık aramasında kaba ön eleme. */
    public record Filter(String deviceId, String type, String status, String category, Box box) {
    }

    public record Box(double minLat, double maxLat, double minLng, double maxLng) {
    }

    private final NamedParameterJdbcTemplate jdbc;

    public ReportRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** En yeni önce. */
    public List<Row> find(Filter f, int limit) {
        StringBuilder sql = new StringBuilder("SELECT * FROM reports WHERE 1 = 1");
        MapSqlParameterSource p = new MapSqlParameterSource("limit", limit);
        eq(sql, p, "device_id", f.deviceId());
        eq(sql, p, "type", f.type());
        eq(sql, p, "status", f.status());
        eq(sql, p, "category", f.category());
        if (f.box() != null) {
            sql.append(" AND lat BETWEEN :minLat AND :maxLat AND lng BETWEEN :minLng AND :maxLng");
            p.addValue("minLat", f.box().minLat()).addValue("maxLat", f.box().maxLat())
                    .addValue("minLng", f.box().minLng()).addValue("maxLng", f.box().maxLng());
        }
        sql.append(" ORDER BY created_at DESC, id DESC LIMIT :limit");
        return jdbc.query(sql.toString(), p, (rs, i) -> map(rs));
    }

    public Optional<Row> findById(long id) {
        return jdbc.query("SELECT * FROM reports WHERE id = :id", new MapSqlParameterSource("id", id),
                (rs, i) -> map(rs)).stream().findFirst();
    }

    /** {@code r.id()} yok sayılır, veritabanı verir. */
    public ReportDto insert(ReportDto r, String deviceId) {
        KeyHolder keys = new GeneratedKeyHolder();
        jdbc.update("INSERT INTO reports (type, category, description, photo_url, lat, lng, neighborhood, urgency, "
                        + "department, status, support_count, confidence, classification_source, device_id, "
                        + "created_at, updated_at) VALUES (:type, :category, :description, :photoUrl, :lat, :lng, "
                        + ":neighborhood, :urgency, :department, :status, :supportCount, :confidence, :source, "
                        + ":deviceId, :createdAt, :updatedAt)",
                new MapSqlParameterSource()
                        .addValue("type", r.type())
                        .addValue("category", r.category())
                        .addValue("description", r.description())
                        .addValue("photoUrl", r.photoUrl())
                        .addValue("lat", r.lat())
                        .addValue("lng", r.lng())
                        .addValue("neighborhood", r.neighborhood())
                        .addValue("urgency", r.urgency())
                        .addValue("department", r.department())
                        .addValue("status", r.status())
                        .addValue("supportCount", r.supportCount())
                        .addValue("confidence", r.confidence())
                        .addValue("source", r.classificationSource())
                        .addValue("deviceId", deviceId)
                        .addValue("createdAt", Timestamp.from(r.createdAt()))
                        .addValue("updatedAt", Timestamp.from(r.updatedAt())),
                keys, new String[] {"id"});
        Number id = keys.getKey();
        return findById(id == null ? 0 : id.longValue()).orElseThrow().report();
    }

    public boolean updateStatus(long id, String status) {
        return jdbc.update("UPDATE reports SET status = :status, updated_at = :now WHERE id = :id",
                new MapSqlParameterSource("status", status).addValue("id", id)
                        .addValue("now", Timestamp.from(Instant.now()))) > 0;
    }

    public void incrementSupport(long id) {
        jdbc.update("UPDATE reports SET support_count = support_count + 1 WHERE id = :id",
                new MapSqlParameterSource("id", id));
    }

    private static void eq(StringBuilder sql, MapSqlParameterSource p, String column, String value) {
        if (value != null) {
            sql.append(" AND ").append(column).append(" = :").append(column);
            p.addValue(column, value);
        }
    }

    private static Row map(ResultSet rs) throws SQLException {
        float confidence = rs.getFloat("confidence");
        // REAL sütunu: 0.85, double'a çevrilince 0.8500000238 olmasın
        Double conf = rs.wasNull() ? null : Double.valueOf(Float.toString(confidence));
        return new Row(new ReportDto(rs.getLong("id"), rs.getString("type"), rs.getString("category"),
                rs.getString("description"), rs.getString("photo_url"), rs.getDouble("lat"), rs.getDouble("lng"),
                rs.getString("neighborhood"), rs.getInt("urgency"), rs.getString("department"),
                rs.getString("status"), rs.getInt("support_count"), conf, rs.getString("classification_source"),
                rs.getTimestamp("created_at").toInstant(), rs.getTimestamp("updated_at").toInstant()),
                rs.getString("device_id"));
    }
}
