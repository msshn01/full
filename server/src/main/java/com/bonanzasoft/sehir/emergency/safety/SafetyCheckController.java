package com.bonanzasoft.sehir.emergency.safety;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import com.bonanzasoft.sehir.common.web.Headers;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Güvendeyim / yardım bildirimleri (CLAUDE.md API sözleşmesi). */
@RestController
@RequestMapping("/api/safety-checks")
public class SafetyCheckController {

    /** {@code { status: "SAFE" | "NEED_HELP", lat, lng, needs[] }} */
    public record SafetyCheckRequest(String status, Double lat, Double lng, List<String> needs) {
    }

    private final SafetyCheckService service;

    public SafetyCheckController(SafetyCheckService service) {
        this.service = service;
    }

    @PostMapping
    public ResponseEntity<SafetyCheckDto> create(
            @RequestHeader(name = Headers.DEVICE_ID, required = false) String deviceId,
            @RequestBody(required = false) SafetyCheckRequest request) {
        SafetyCheckRequest body = request == null ? new SafetyCheckRequest(null, null, null, null) : request;
        SafetyCheckDto saved = service.record(deviceId, body.status(), body.lat(), body.lng(), body.needs());
        return ResponseEntity.status(HttpStatus.CREATED).body(saved);
    }

    /** Bölge bazlı güvende / yardım bekleyen sayıları. Panel okur; tam konum içerdiği için yönetici anahtarı ister. */
    @AdminOnly
    @GetMapping("/summary")
    public SafetySummaryDto summary() {
        return service.summary();
    }
}
