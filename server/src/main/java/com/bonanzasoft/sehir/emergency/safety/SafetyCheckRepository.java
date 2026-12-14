package com.bonanzasoft.sehir.emergency.safety;

import java.sql.Array;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.sql.Types;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.stereotype.Repository;

/** {@code safety_checks} ve {@code assembly_points} tabloları. Sade JDBC, şemadaki haliyle. */
@Repository
public class SafetyCheckRepository {

    /** Özet için okunan satır. */
    public record Row(long id, String deviceId, String status, Double lat, Double lng, List<String> needs,
                      Instant createdAt) {
    }

    public record Point(String neighborhood, double lat, double lng) {
    }

    private final JdbcTemplate jdbc;

    public SafetyCheckRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public SafetyCheckDto insert(String deviceId, SafetyStatus status, Double lat, Double lng, List<String> needs) {
        Instant now = Instant.now();
        KeyHolder keys = new GeneratedKeyHolder();
        jdbc.update(con -> {
            PreparedStatement ps = con.prepareStatement("INSERT INTO safety_checks "
                    + "(device_id, status, lat, lng, needs, created_at) VALUES (?, ?, ?, ?, ?, ?)", new String[] {"id"});
            ps.setString(1, deviceId);
            ps.setString(2, status.name());
            setDouble(ps, 3, lat);
            setDouble(ps, 4, lng);
            ps.setArray(5, con.createArrayOf("text", needs.toArray()));
            ps.setTimestamp(6, Timestamp.from(now));
            return ps;
        }, keys);
        Number id = keys.getKey();
        return new SafetyCheckDto(id == null ? 0 : id.longValue(), status.name(), lat, lng, needs, now);
    }

    /** En yeni önce. */
    public List<Row> findLatest(int limit) {
        return jdbc.query("SELECT id, device_id, status, lat, lng, needs, created_at FROM safety_checks "
                + "ORDER BY created_at DESC, id DESC LIMIT ?", (rs, i) -> map(rs), limit);
    }

    public List<Point> assemblyPoints() {
        return jdbc.query("SELECT neighborhood, lat, lng FROM assembly_points WHERE neighborhood IS NOT NULL",
                (rs, i) -> new Point(rs.getString("neighborhood"), rs.getDouble("lat"), rs.getDouble("lng")));
    }

    private static void setDouble(PreparedStatement ps, int index, Double value) throws SQLException {
        if (value == null) {
            ps.setNull(index, Types.DOUBLE);
        } else {
            ps.setDouble(index, value);
        }
    }

    private static Row map(ResultSet rs) throws SQLException {
        double lat = rs.getDouble("lat");
        Double latOrNull = rs.wasNull() ? null : lat;
        double lng = rs.getDouble("lng");
        Double lngOrNull = rs.wasNull() ? null : lng;
        Timestamp ts = rs.getTimestamp("created_at");
        return new Row(rs.getLong("id"), rs.getString("device_id"), rs.getString("status"), latOrNull, lngOrNull,
                needs(rs.getArray("needs")), ts == null ? null : ts.toInstant());
    }

    private static List<String> needs(Array array) throws SQLException {
        List<String> out = new ArrayList<>();
        if (array == null) return out;
        Object raw = array.getArray();
        if (raw instanceof Object[] items) {
            for (Object item : items) {
                if (item != null) out.add(item.toString());
            }
        }
        return out;
    }
}
