package com.bonanzasoft.sehir.panel.twin;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.stereotype.Repository;

/** Panelden elle işaretlenen yol durumları ({@code road_marks}). Okuma hatası bilinmeyen yol durumunu açık yol olarak göstermemek için 503 döner. */
@Repository
public class RoadMarkRepository {

    /** kind: CLOSED, ICE, SNOW. */
    public record RoadMark(long id, String roadId, String roadName, String kind, String note, Instant createdAt,
                           Instant expiresAt, Instant clearedAt) {
    }

    private static final Logger log = LoggerFactory.getLogger(RoadMarkRepository.class);
    private static final String COLUMNS = "id, road_id, road_name, kind, note, created_at, expires_at, cleared_at";

    private final NamedParameterJdbcTemplate jdbc;

    public RoadMarkRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** {@code at} anında geçerli işaretler, en yeni önce. */
    public List<RoadMark> activeAt(Instant at) {
        try {
            return jdbc.query("SELECT " + COLUMNS + " FROM road_marks WHERE created_at <= :at"
                            + " AND (cleared_at IS NULL OR cleared_at > :at)"
                            + " AND (expires_at IS NULL OR expires_at > :at)"
                            + " ORDER BY created_at DESC LIMIT 1000",
                    new MapSqlParameterSource("at", Timestamp.from(at)), (rs, i) -> map(rs));
        } catch (RuntimeException e) {
            log.warn("İkiz: yol işaretleri okunamadı: {}", e.getMessage());
            throw new org.springframework.web.server.ResponseStatusException(
                    org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE,
                    "Yol işaretleri okunamadı; yolların açık olduğu varsayılamaz.", e);
        }
    }

    public RoadMark insert(String roadId, String roadName, String kind, String note, Instant expiresAt) {
        GeneratedKeyHolder keys = new GeneratedKeyHolder();
        jdbc.update("INSERT INTO road_marks (road_id, road_name, kind, note, expires_at)"
                        + " VALUES (:roadId, :roadName, :kind, :note, :expiresAt)",
                new MapSqlParameterSource().addValue("roadId", roadId).addValue("roadName", roadName)
                        .addValue("kind", kind).addValue("note", note)
                        .addValue("expiresAt", expiresAt == null ? null : Timestamp.from(expiresAt)),
                keys, new String[] {"id"});
        Number id = keys.getKey();
        return jdbc.queryForObject("SELECT " + COLUMNS + " FROM road_marks WHERE id = :id",
                new MapSqlParameterSource("id", id == null ? -1 : id.longValue()), (rs, i) -> map(rs));
    }

    /** @return kaldırıldıysa true (zaten kaldırılmış ya da yoksa false) */
    public boolean clear(long id) {
        return jdbc.update("UPDATE road_marks SET cleared_at = :now WHERE id = :id AND cleared_at IS NULL",
                new MapSqlParameterSource().addValue("id", id).addValue("now", Timestamp.from(Instant.now()))) > 0;
    }

    private static RoadMark map(ResultSet rs) throws SQLException {
        return new RoadMark(rs.getLong("id"), rs.getString("road_id"), rs.getString("road_name"),
                rs.getString("kind"), rs.getString("note"), instant(rs, "created_at"), instant(rs, "expires_at"),
                instant(rs, "cleared_at"));
    }

    private static Instant instant(ResultSet rs, String column) throws SQLException {
        Timestamp ts = rs.getTimestamp(column);
        return ts == null ? null : ts.toInstant();
    }
}
