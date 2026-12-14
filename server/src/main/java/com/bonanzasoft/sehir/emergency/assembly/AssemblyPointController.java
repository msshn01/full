package com.bonanzasoft.sehir.emergency.assembly;

import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** {@code GET /api/assembly-points?lat=&lng=}: en yakın toplanma alanları (mesafeye göre). */
@RestController
@RequestMapping("/api/assembly-points")
public class AssemblyPointController {

    private final AssemblyPointService service;

    public AssemblyPointController(AssemblyPointService service) {
        this.service = service;
    }

    @GetMapping
    public List<AssemblyPointDto> nearest(@RequestParam(required = false) Double lat,
                                          @RequestParam(required = false) Double lng,
                                          @RequestParam(defaultValue = "10") int limit) {
        return service.findNearest(lat, lng, limit);
    }
}
