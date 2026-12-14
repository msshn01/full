package com.bonanzasoft.sehir.assistant.briefing;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** Ana sayfadaki "Günaydın" kartı (Emircan kullanır). Sahibi: Temel. */
@RestController
public class BriefingController {

    private final BriefingService service;

    public BriefingController(BriefingService service) {
        this.service = service;
    }

    /** { greeting, summary, highlights[{kind, text}], mode, source: LLM|RULES, sources[], generatedAt } */
    @GetMapping("/api/daily/briefing")
    public BriefingDto briefing() {
        return service.today();
    }
}
