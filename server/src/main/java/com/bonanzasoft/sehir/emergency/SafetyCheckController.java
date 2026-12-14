package com.bonanzasoft.sehir.emergency;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import com.bonanzasoft.sehir.emergency.SafetyCheckRepository.SafetyCheck;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

/** Yönetici listesi; kayıt ve bölgesel özet emergency.safety servisindedir. */
@RestController("panelSafetyCheckController")
@RequestMapping("/api/safety-checks")
public class SafetyCheckController {
    private final SafetyCheckRepository repository;
    public SafetyCheckController(SafetyCheckRepository repository) { this.repository = repository; }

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
