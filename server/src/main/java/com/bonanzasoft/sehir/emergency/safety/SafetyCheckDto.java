package com.bonanzasoft.sehir.emergency.safety;

import java.time.Instant;
import java.util.List;

/** Kaydedilen bildirim. Cihaz kimliği dışarı verilmez. */
public record SafetyCheckDto(long id, String status, Double lat, Double lng, List<String> needs, Instant createdAt) {
    public List<com.bonanzasoft.sehir.emergency.EmergencyCategory> getCategories() {
        return com.bonanzasoft.sehir.emergency.EmergencyCategory.classify(status, needs);
    }
}
