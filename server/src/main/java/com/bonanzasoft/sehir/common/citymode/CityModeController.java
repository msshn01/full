package com.bonanzasoft.sehir.common.citymode;

import com.bonanzasoft.sehir.common.citymode.CityModeService.CityStateDto;
import com.bonanzasoft.sehir.common.web.AdminOnly;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/city-mode")
public class CityModeController {

    public record ChangeModeRequest(@NotNull CityMode mode, String message) {
    }

    private final CityModeService service;

    public CityModeController(CityModeService service) {
        this.service = service;
    }

    /** Mobil uygulama bunu 5 saniyede bir yoklar. */
    @GetMapping
    public CityStateDto get() {
        return service.current();
    }

    /** Panel: kriz modunu aç / kapat. Tüm cihazlara push gönderilir. */
    @AdminOnly
    @PutMapping
    public CityStateDto change(@Valid @RequestBody ChangeModeRequest request) {
        return service.change(request.mode(), request.message());
    }
}
