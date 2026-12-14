package com.bonanzasoft.sehir.panel.twin;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.MapLayers;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.TwinSnapshot;
import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

/** Dijital ikiz uçları. */
@RestController
public class TwinController {

    private final TwinService service;
    private final QuakeSimulation quake;

    public TwinController(TwinService service, QuakeSimulation quake) {
        this.service = service;
        this.quake = quake;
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

    /** Panel: son {@code hours} saatte (1-168) gelen ihbar ve bildirimlerin zaman dilimlerine dağılımı. */
    @AdminOnly
    @GetMapping("/api/panel/twin/timeline")
    public TwinDtos.Timeline timeline(@RequestParam(defaultValue = "24") int hours) {
        return service.timeline(hours);
    }

    /** Elle yol işaretleme isteği. hours: 0 = süresiz, boşsa 12. */
    public record RoadMarkRequest(String roadId, String kind, String note, Integer hours) {
    }

    /** Panel: şu an geçerli elle işaretler. */
    @AdminOnly
    @GetMapping("/api/panel/twin/road-marks")
    public List<TwinDtos.RoadMarkDto> roadMarks() {
        return service.activeMarks();
    }

    /** Panel: yolu kapalı / buzlu / karlı olarak işaretle. Vatandaş haritasında ({@code /api/map/layers}) da görünür. */
    @AdminOnly
    @PostMapping("/api/panel/twin/road-marks")
    @org.springframework.web.bind.annotation.ResponseStatus(HttpStatus.CREATED)
    public TwinDtos.RoadMarkDto mark(@RequestBody RoadMarkRequest req) {
        try {
            return service.mark(req.roadId(), req.kind(), req.note(), req.hours());
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, e.getMessage());
        }
    }

    /** Panel: işareti kaldır (silinmez, {@code cleared_at} yazılır; geçmişi oynatmada görünür kalır). */
    @AdminOnly
    @org.springframework.web.bind.annotation.DeleteMapping("/api/panel/twin/road-marks/{id}")
    @org.springframework.web.bind.annotation.ResponseStatus(HttpStatus.NO_CONTENT)
    public void clearMark(@org.springframework.web.bind.annotation.PathVariable long id) {
        if (!service.clearMark(id)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "İşaret bulunamadı ya da zaten kaldırılmış");
        }
    }

    /** Panel: hazır deprem senaryoları. */
    @AdminOnly
    @GetMapping("/api/panel/twin/scenarios")
    public List<QuakeSimulation.Preset> scenarios() {
        return QuakeSimulation.PRESETS;
    }

    /**
     * Panel: deprem senaryosu. Gövde: {@code {preset?, lat?, lng?, magnitude?, depthKm?, localHour?}}; boş alanlar
     * hazır senaryodan gelir. Hiçbir şey kaydedilmez.
     */
    @AdminOnly
    @PostMapping("/api/panel/twin/simulate")
    public QuakeSimulation.Result simulate(@RequestBody(required = false) QuakeSimulation.Request request) {
        try {
            return quake.run(request);
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, e.getMessage());
        }
    }
}
