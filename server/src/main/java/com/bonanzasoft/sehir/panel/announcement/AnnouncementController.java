package com.bonanzasoft.sehir.panel.announcement;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/announcements")
public class AnnouncementController {

    public record CreateAnnouncementRequest(
            @NotBlank @Size(max = 200) String title,
            @NotBlank @Size(max = 2000) String body,
            AnnouncementLevel level) {
    }

    private final AnnouncementService service;

    public AnnouncementController(AnnouncementService service) {
        this.service = service;
    }

    /** Herkese açık: ana sayfa banner'ı ve panel listesi. En yeni önce. */
    @GetMapping
    public List<AnnouncementDto> list(@RequestParam(required = false) Integer limit) {
        return service.latest(limit);
    }

    /** Panel: duyuru yayınla. WARNING / EMERGENCY push olarak da gider. */
    @AdminOnly
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public AnnouncementDto create(@Valid @RequestBody CreateAnnouncementRequest request) {
        return service.publish(request.title(), request.body(), request.level());
    }
}
