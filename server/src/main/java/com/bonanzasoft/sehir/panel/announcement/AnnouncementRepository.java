package com.bonanzasoft.sehir.panel.announcement;

import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.support.GeneratedKeyHolder;
import org.springframework.jdbc.support.KeyHolder;
import org.springframework.stereotype.Repository;

/** {@code announcements} tablosu. Sade JDBC: tablo şemadaki haliyle kullanılır. */
@Repository
public class AnnouncementRepository {

    private final NamedParameterJdbcTemplate jdbc;

    public AnnouncementRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** En yeni önce. */
    public List<AnnouncementDto> findLatest(int limit) {
        return jdbc.query("SELECT id, title, body, level, image_url, created_at FROM announcements "
                        + "ORDER BY created_at DESC, id DESC LIMIT :limit",
                new MapSqlParameterSource("limit", limit), (rs, i) -> map(rs));
    }

    public AnnouncementDto insert(String title, String body, AnnouncementLevel level, String imageUrl) {
        Instant now = Instant.now();
        KeyHolder keys = new GeneratedKeyHolder();
        jdbc.update("INSERT INTO announcements (title, body, level, image_url, created_at) "
                        + "VALUES (:title, :body, :level, :imageUrl, :createdAt)",
                new MapSqlParameterSource()
                        .addValue("title", title)
                        .addValue("body", body)
                        .addValue("level", level.name())
                        .addValue("imageUrl", imageUrl)
                        .addValue("createdAt", Timestamp.from(now)),
                keys, new String[] {"id"});
        Number id = keys.getKey();
        return new AnnouncementDto(id == null ? 0 : id.longValue(), title, body, level.name(), imageUrl, now);
    }

    private static AnnouncementDto map(ResultSet rs) throws SQLException {
        Timestamp ts = rs.getTimestamp("created_at");
        return new AnnouncementDto(rs.getLong("id"), rs.getString("title"), rs.getString("body"),
                rs.getString("level"), rs.getString("image_url"), ts == null ? null : ts.toInstant());
    }
}
