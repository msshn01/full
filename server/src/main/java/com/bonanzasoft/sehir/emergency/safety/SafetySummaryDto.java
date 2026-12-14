package com.bonanzasoft.sehir.emergency.safety;

import java.time.Instant;
import java.util.List;
import java.util.Map;

/**
 * {@code GET /api/safety-checks/summary}. Her cihazın yalnızca SON bildirimi sayılır: önce yardım isteyip
 * sonra "güvendeyim" diyen kişi güvende sayılır.
 */
public record SafetySummaryDto(int safe, int needHelp, int total, Map<String, Integer> needs,
                               List<Region> regions, List<HelpPoint> helpPoints, Instant updatedAt) {

    /** Mahalle: bildirimin en yakın toplanma alanının mahallesi. */
    public record Region(String name, int safe, int needHelp) {
    }

    /** Haritada gösterilecek yardım bekleyen nokta. */
    public record HelpPoint(double lat, double lng, List<String> needs, Instant createdAt, boolean mesh) {
    }
}
