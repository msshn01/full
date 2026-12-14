package com.bonanzasoft.sehir.assistant.briefing;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import java.time.Instant;
import java.util.List;

/**
 * {@code GET /api/daily/briefing} cevabı.
 *
 * @param greeting    saate göre selam: "Günaydın", "İyi günler", "İyi akşamlar", "İyi geceler"
 * @param summary     2-3 cümlelik özet (LLM veya kural tabanlı)
 * @param highlights  özette geçen bilgiler, önem sırasına göre (en fazla 4)
 * @param mode        NORMAL | CRISIS
 * @param source      LLM | RULES (özeti kim yazdı)
 * @param generatedAt özetin üretildiği an
 */
public record BriefingDto(String greeting, String summary, List<Highlight> highlights, String mode, String source,
                          List<Source> sources, Instant generatedAt) {

    public record Highlight(String kind, String text) {
    }
}
