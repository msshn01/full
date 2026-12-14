package com.bonanzasoft.sehir.panel.twin;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.time.Instant;
import java.util.Map;
import org.springframework.web.bind.annotation.*;

@RestController
public class OperationsController {
    private final OperationsService service;
    public OperationsController(OperationsService service) { this.service = service; }
    public record Approval(@NotBlank String stopId, Boolean demo, @NotBlank String busId) {}
    public record Observation(@NotBlank String stopId, @NotNull @Min(0) @Max(1000) Integer people,
                               @NotBlank String source, @NotNull Instant observedAt) {}
    public record AreaCount(@NotNull @Positive Long areaId, @NotNull @Min(0) @Max(100000) Integer people, Boolean demo) {}

    @AdminOnly @GetMapping("/api/panel/operations")
    public OperationsService.Dashboard dashboard(@RequestParam(defaultValue="false") boolean demo) { return service.dashboard(demo); }
    @AdminOnly @PostMapping("/api/panel/operations/demo/reset")
    public Map<String,Object> reset() { return service.resetDemo(); }
    @AdminOnly @PostMapping("/api/panel/operations/transit/reset")
    public Map<String,String> resetObserved() { return service.resetObservedSimulation(); }
    @AdminOnly @PostMapping("/api/panel/operations/transit/approve")
    public OperationsService.Dispatch approve(@Valid @RequestBody Approval body) { return service.approve(body.stopId(), Boolean.TRUE.equals(body.demo()), body.busId()); }
    @AdminOnly @PostMapping("/api/panel/operations/transit/count")
    public OperationsService.Count count(@Valid @RequestBody Observation body) {
        return service.observe(body.stopId(), body.people(), body.source(), body.observedAt());
    }
    @AdminOnly @PostMapping("/api/panel/operations/assembly/count")
    public Map<String,String> countArea(@Valid @RequestBody AreaCount body) {
        service.setOccupancy(body.areaId(), body.people(), Boolean.TRUE.equals(body.demo())); return Map.of("status","UPDATED");
    }
    /** Public projection contains only aggregate counts and explicitly simulated fleet data. */
    @GetMapping("/api/transit/operations")
    public OperationsService.Transit transit(@RequestParam(defaultValue="false") boolean demo) { return service.transit(demo); }

    @ExceptionHandler(org.springframework.http.converter.HttpMessageNotReadableException.class)
    public org.springframework.http.ResponseEntity<Map<String,Object>> invalidJson() {
        return org.springframework.http.ResponseEntity.badRequest().body(Map.of("status",400,"error","Bad Request",
                "message","Geçersiz JSON veya ölçüm zamanı. observedAt ISO-8601 biçiminde olmalı.","timestamp",Instant.now()));
    }
}
