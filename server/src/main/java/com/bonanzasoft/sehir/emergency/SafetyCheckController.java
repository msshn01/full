package com.bonanzasoft.sehir.emergency;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import com.bonanzasoft.sehir.common.web.Headers;
import com.bonanzasoft.sehir.emergency.SafetyCheckRepository.SafetyCheck;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/safety-checks")
public class SafetyCheckController {
    public record CreateRequest(
            @NotBlank @Pattern(regexp = "SAFE|NEED_HELP") String status,
            @DecimalMin("-90") @DecimalMax("90") Double lat,
            @DecimalMin("-180") @DecimalMax("180") Double lng,
            @Size(max = 16) List<@NotBlank @Size(max = 32) String> needs) {}

    private final SafetyCheckRepository repository;

    public SafetyCheckController(SafetyCheckRepository repository) { this.repository = repository; }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public SafetyCheck create(@RequestHeader(value = Headers.DEVICE_ID, required = false) String deviceId,
                              @Valid @RequestBody CreateRequest request) {
        if (deviceId == null || deviceId.isBlank() || deviceId.length() > 64) {
            throw badRequest("X-Device-Id zorunludur ve en fazla 64 karakter olmalıdır.");
        }
        if ((request.lat() == null) != (request.lng() == null)) {
            throw badRequest("Enlem ve boylam birlikte gönderilmelidir.");
        }
        List<String> needs = request.needs() == null || request.status().equals("SAFE")
                ? List.of() : request.needs().stream().distinct().toList();
        return repository.insert(deviceId.trim(), request.status(), request.lat(), request.lng(), needs);
    }

    @AdminOnly
    @GetMapping
    public List<SafetyCheck> list(@RequestParam(required = false) String status,
                                 @RequestParam(defaultValue = "100") String limit,
                                 @RequestParam(defaultValue = "0") String offset) {
        if (status != null && !status.equals("SAFE") && !status.equals("NEED_HELP")) {
            throw badRequest("Durum SAFE veya NEED_HELP olmalıdır.");
        }
        return repository.list(status, number(limit, 1, 500), number(offset, 0, Integer.MAX_VALUE));
    }

    @AdminOnly
    @GetMapping("/summary")
    public Map<String, Object> summary() {
        List<SafetyCheck> current = repository.current();
        var help = current.stream().filter(s -> s.status().equals("NEED_HELP")).toList();
        Map<String, Integer> needs = new LinkedHashMap<>();
        help.forEach(s -> s.needs().forEach(n -> needs.merge(n, 1, Integer::sum)));
        return Map.of("safe", current.size() - help.size(), "needHelp", help.size(), "needs", needs,
                "helpPoints", help.stream().filter(s -> s.lat() != null && s.lng() != null).toList(),
                "regions", List.of());
    }

    private static int number(String value, int min, int max) {
        try {
            int n = Integer.parseInt(value);
            if (n >= min && n <= max) return n;
        } catch (NumberFormatException ignored) { }
        throw badRequest("Geçersiz sayfalama parametresi.");
    }

    private static ResponseStatusException badRequest(String message) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, message);
    }
}
