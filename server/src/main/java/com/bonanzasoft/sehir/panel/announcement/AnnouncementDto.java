package com.bonanzasoft.sehir.panel.announcement;

import java.time.Instant;

/**
 * {@code GET/POST /api/announcements} cevabı. level: INFO | WARNING | EMERGENCY.
 * imageUrl: isteğe bağlı fotoğraf, sunucu adresine göre göreli ({@code /api/announcements/images/...}).
 */
public record AnnouncementDto(long id, String title, String body, String level, String imageUrl, Instant createdAt) {
}
