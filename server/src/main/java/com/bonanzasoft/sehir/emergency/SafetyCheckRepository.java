package com.bonanzasoft.sehir.emergency;

import java.sql.Array;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.Arrays;
import java.util.List;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Repository;

@Repository("panelSafetyCheckRepository")
public class SafetyCheckRepository {
    public record SafetyCheck(long id, String deviceId, String status, Double lat, Double lng,
                              List<String> needs, Instant createdAt) {
        public List<EmergencyCategory> getCategories() {
            return EmergencyCategory.classify(status, needs);
        }
    }

    private final JdbcTemplate jdbc;

    public SafetyCheckRepository(JdbcTemplate jdbc) { this.jdbc = jdbc; }

    public SafetyCheck insert(String deviceId, String status, Double lat, Double lng, List<String> needs) {
        var keys = new GeneratedKeyHolder();
        Instant now = Instant.now();
        jdbc.update(connection -> {
            var ps = connection.prepareStatement("""
                    INSERT INTO safety_checks (device_id, status, lat, lng, needs, created_at)
                    VALUES (?, ?, ?, ?, ?, ?)
                    """, new String[]{"id"});
            ps.setString(1, deviceId);
            ps.setString(2, status);
            ps.setObject(3, lat);
            ps.setObject(4, lng);
            ps.setArray(5, connection.createArrayOf("text", needs.toArray(String[]::new)));
            ps.setTimestamp(6, Timestamp.from(now));
            return ps;
        }, keys);
        return new SafetyCheck(keys.getKey().longValue(), deviceId, status, lat, lng, needs, now);
    }

    // Önce cihazın son bildirimi seçilir; SAFE olan bir cihaz eski yardım çağrısıyla tekrar görünmez.
    private static final String CURRENT = """
            SELECT * FROM (
                SELECT s.*, ROW_NUMBER() OVER (PARTITION BY device_id ORDER BY created_at DESC, id DESC) AS rn
                FROM safety_checks s
            ) latest WHERE rn = 1
            """;

    public List<SafetyCheck> list(String status, int limit, int offset) {
        String filter = status == null ? "" : " AND status = ?";
        String sql = CURRENT + filter + " ORDER BY created_at DESC, id DESC LIMIT ? OFFSET ?";
        return status == null ? jdbc.query(sql, (rs, i) -> map(rs), limit, offset)
                : jdbc.query(sql, (rs, i) -> map(rs), status, limit, offset);
    }

    public List<SafetyCheck> current() {
        return jdbc.query(CURRENT + " ORDER BY created_at DESC, id DESC", (rs, i) -> map(rs));
    }

    private static SafetyCheck map(ResultSet rs) throws SQLException {
        Array array = rs.getArray("needs");
        List<String> needs = List.of();
        if (array != null) {
            try { needs = Arrays.stream((Object[]) array.getArray()).map(Object::toString).toList(); }
            finally { array.free(); }
        }
        return new SafetyCheck(rs.getLong("id"), rs.getString("device_id"), rs.getString("status"),
                rs.getObject("lat", Double.class), rs.getObject("lng", Double.class), needs,
                rs.getTimestamp("created_at").toInstant());
    }
}
