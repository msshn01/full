package com.bonanzasoft.sehir.panel.announcement;

import java.time.Instant;

/** {@code GET/POST /api/announcements} cevabı. level: INFO | WARNING | EMERGENCY */
public record AnnouncementDto(long id, String title, String body, String level, Instant createdAt) {
}
