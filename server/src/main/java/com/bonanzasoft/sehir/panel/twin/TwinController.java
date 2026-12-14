package com.bonanzasoft.sehir.panel.twin;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.MapLayers;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.TwinSnapshot;
import java.time.Instant;
import java.time.format.DateTimeParseException;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

/** Dijital ikiz uçları. */
@RestController
public class TwinController {

    private final TwinService service;

    public TwinController(TwinService service) {
        this.service = service;
    }

    /** Panel: şehrin tam ikizi. {@code at}: ISO-8601 an (ör. 2026-12-14T10:00:00Z), boşsa şimdi. */
    @AdminOnly
    @GetMapping("/api/panel/twin")
    public TwinSnapshot twin(@RequestParam(required = false) String at) {
        Instant instant = null;
        if (at != null && !at.isBlank()) {
            try {
                instant = Instant.parse(at.strip());
            } catch (DateTimeParseException e) {
                throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "at ISO-8601 olmalı, ör. 2026-12-14T10:00:00Z");
            }
        }
        return service.snapshot(instant);
    }

    /** Herkese açık: yollar (durum + tahmini trafik), ihbar noktaları, toplanma alanları. Kişisel veri yok. */
    @GetMapping("/api/map/layers")
    public MapLayers layers() {
        return service.publicLayers();
    }
}
