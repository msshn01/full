package com.bonanzasoft.sehir.report;

import java.time.Instant;

/**
 * İhbar ({@code /api/reports} cevapları). Cihaz kimliği hiçbir cevapta dönmez.
 * {@code photoUrl} servis içinde göreli, HTTP cevabında tam adrestir.
 */
public record ReportDto(long id, String type, String category, String description, String photoUrl,
                        double lat, double lng, String neighborhood, int urgency, String department, String status,
                        int supportCount, Double confidence, String classificationSource,
                        Instant createdAt, Instant updatedAt) {

    /** Başka vatandaşların gördüğü hali: açıklama ve fotoğraf kişisel bilgi içerebilir (KVKK). */
    ReportDto withoutPersonalData() {
        return new ReportDto(id, type, category, null, null, lat, lng, neighborhood, urgency, department, status,
                supportCount, confidence, classificationSource, createdAt, updatedAt);
    }

    /** Görünen destek sayısı ve metin (aynı ihbarlar birleştirilince değişir, veritabanına yazılmaz). */
    ReportDto withSupport(int supporters, String text) {
        return new ReportDto(id, type, category, text, photoUrl, lat, lng, neighborhood, urgency, department, status,
                supporters, confidence, classificationSource, createdAt, updatedAt);
    }

    ReportDto withPhotoUrl(String url) {
        return new ReportDto(id, type, category, description, url, lat, lng, neighborhood, urgency, department, status,
                supportCount, confidence, classificationSource, createdAt, updatedAt);
    }
}
