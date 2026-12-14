package com.bonanzasoft.sehir.common.device;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/devices")
public class DeviceController {

    public record RegisterDeviceRequest(@NotBlank String deviceId, String fcmToken) {
    }

    private final DeviceRepository repository;

    public DeviceController(DeviceRepository repository) {
        this.repository = repository;
    }

    /** Uygulama açılışında çağrılır; FCM token'ı varsa kaydeder/günceller. */
    @PostMapping
    public ResponseEntity<Void> register(@Valid @RequestBody RegisterDeviceRequest request) {
        repository.save(new Device(request.deviceId(), request.fcmToken()));
        return ResponseEntity.noContent().build();
    }
}
