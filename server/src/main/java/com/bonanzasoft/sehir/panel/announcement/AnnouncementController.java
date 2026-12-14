package com.bonanzasoft.sehir.panel.announcement;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.io.IOException;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

@RestController
@RequestMapping("/api/announcements")
public class AnnouncementController {

    public record CreateAnnouncementRequest(
            @NotBlank @Size(max = 200) String title,
            @NotBlank @Size(max = 2000) String body,
            AnnouncementLevel level,
            @Size(max = 300) String imageUrl) {
    }

    private final AnnouncementService service;
    private final AnnouncementImageStore images;

    public AnnouncementController(AnnouncementService service, AnnouncementImageStore images) {
        this.service = service;
        this.images = images;
    }

    /** Herkese açık: ana sayfa banner'ı ve panel listesi. En yeni önce. */
    @GetMapping
    public List<AnnouncementDto> list(@RequestParam(required = false) Integer limit) {
        return service.latest(limit);
    }

    /** Panel: duyuru yayınla. WARNING / EMERGENCY push olarak da gider. imageUrl: önce /images ile yüklenmiş fotoğraf. */
    @AdminOnly
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public AnnouncementDto create(@Valid @RequestBody CreateAnnouncementRequest request) {
        try {
            return service.publish(request.title(), request.body(), request.level(), request.imageUrl());
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, e.getMessage());
        }
    }

    /** Panel: duyuru fotoğrafı yükle (multipart, alan adı {@code photo}). Cevap: {@code { imageUrl }}. */
    @AdminOnly
    @PostMapping("/images")
    @ResponseStatus(HttpStatus.CREATED)
    public Map<String, String> upload(@RequestParam("photo") MultipartFile photo) throws IOException {
        if (photo == null || photo.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Fotoğraf seçilmedi.");
        }
        try {
            return Map.of("imageUrl", images.save(photo.getInputStream()));
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, e.getMessage());
        }
    }

    /** Herkese açık: duyuru fotoğrafı. */
    @GetMapping("/images/{name}")
    public ResponseEntity<byte[]> image(@PathVariable String name) throws IOException {
        return images.load(name)
                .map(img -> ResponseEntity.ok()
                        .contentType(MediaType.parseMediaType(img.contentType()))
                        .cacheControl(CacheControl.maxAge(Duration.ofDays(7)).cachePublic())
                        .body(img.bytes()))
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Fotoğraf bulunamadı."));
    }
}
