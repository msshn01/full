package com.bonanzasoft.sehir.report;

import com.bonanzasoft.sehir.common.web.AdminOnly;
import com.bonanzasoft.sehir.common.web.GlobalExceptionHandler.ApiError;
import com.bonanzasoft.sehir.common.web.Headers;
import com.bonanzasoft.sehir.report.ReportRepository.Row;
import com.bonanzasoft.sehir.report.ReportService.Near;
import com.bonanzasoft.sehir.report.ReportService.NewReport;
import com.bonanzasoft.sehir.report.ReportService.Query;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.Part;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.web.servlet.support.ServletUriComponentsBuilder;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.DeserializationFeature;
import tools.jackson.databind.json.JsonMapper;

/** İhbar uçları (API sözleşmesi: CLAUDE.md). */
@RestController
@RequestMapping("/api/reports")
public class ReportController {

    public record ClassifyRequest(String text, String type, Double lat, Double lng) {
    }

    public record StatusRequest(String status) {
    }

    private final ReportService service;
    private final ReportPhotoStore photos;
    private final String adminKey;
    private final JsonMapper mapper = JsonMapper.builder()
            .disable(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES).build();

    public ReportController(ReportService service, ReportPhotoStore photos,
                            @Value("${app.admin-key}") String adminKey) {
        this.service = service;
        this.photos = photos;
        this.adminKey = adminKey;
    }

    /** Göndermeden önce triyaj önizlemesi. */
    @PostMapping("/classify")
    public Classification classify(@RequestBody ClassifyRequest r) {
        return service.classify(r.text(), r.type(), r.lat(), r.lng());
    }

    /**
     * Yeni ihbar. {@code data} JSON'u hem {@code application/json} parçası (mobile/) hem düz form alanı (app/)
     * olarak gelebilir; ikisi de {@link HttpServletRequest#getPart} ile aynı okunur.
     */
    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public ReportDto create(HttpServletRequest request,
                            @RequestParam(value = "photo", required = false) MultipartFile photo,
                            @RequestHeader(value = Headers.DEVICE_ID, required = false) String deviceId)
            throws IOException, ServletException {
        Part data = request.getPart("data");
        if (data == null) {
            throw new IllegalArgumentException("'data' alanı eksik.");
        }
        NewReport report;
        try {
            report = mapper.readValue(new String(data.getInputStream().readAllBytes(), StandardCharsets.UTF_8),
                    NewReport.class);
        } catch (JacksonException e) {
            throw new IllegalArgumentException("'data' geçerli bir JSON değil.");
        }
        if (report == null) {
            throw new IllegalArgumentException("'data' boş olamaz.");
        }
        return absolute(service.create(report, photo == null ? null : photo.getBytes(), device(deviceId)));
    }

    /**
     * İhbar listesi, en yeni önce. {@code mine=true}: bu cihazın ihbarları. {@code near=lat,lng}: yakındakiler,
     * en yakın önce ({@code radius} metre). Aynı sorunu anlatanlar tek ihbar olarak döner ({@link ReportClusters}). Açıklama ve fotoğrafı yalnızca panel ve ihbarın sahibi görür.
     */
    @GetMapping
    public List<ReportDto> list(@RequestParam(required = false) String mine,
                                @RequestParam(required = false) String type,
                                @RequestParam(required = false) String status,
                                @RequestParam(required = false) String category,
                                @RequestParam(required = false) String near,
                                @RequestParam(required = false) String radius,
                                @RequestParam(required = false) String limit,
                                @RequestHeader(value = Headers.DEVICE_ID, required = false) String deviceId,
                                @RequestHeader(value = Headers.ADMIN_KEY, required = false) String key) {
        boolean onlyMine = Boolean.parseBoolean(mine);
        String device = onlyMine ? requiredDevice(deviceId) : device(deviceId);
        Query query = new Query(onlyMine ? device : null, type, status, category, parseNear(near, radius),
                number(limit, 500), adminKey.equals(key));
        return service.find(query).stream().map(row -> visible(row, device, key)).toList();
    }

    @GetMapping("/{id:\\d{1,18}}")
    public ReportDto get(@PathVariable String id,
                         @RequestHeader(value = Headers.DEVICE_ID, required = false) String deviceId,
                         @RequestHeader(value = Headers.ADMIN_KEY, required = false) String key) {
        return visible(found(service.findById(Long.parseLong(id), adminKey.equals(key))), device(deviceId), key);
    }

    /** "Ben de yaşıyorum". */
    @PostMapping("/{id:\\d{1,18}}/support")
    public ReportDto support(@PathVariable String id,
                             @RequestHeader(value = Headers.DEVICE_ID, required = false) String deviceId) {
        return found(service.support(Long.parseLong(id), requiredDevice(deviceId))).withoutPersonalData();
    }

    /** Panel: RECEIVED | IN_PROGRESS | RESOLVED */
    @AdminOnly
    @PatchMapping("/{id:\\d{1,18}}/status")
    public ReportDto changeStatus(@PathVariable String id, @RequestBody StatusRequest r) {
        return absolute(found(service.changeStatus(Long.parseLong(id), r.status())));
    }

    /** Adres tahmin edilemez (UUID) ve yalnızca panel ile ihbarın sahibine verilir. */
    @GetMapping("/photos/{name}")
    public ResponseEntity<byte[]> photo(@PathVariable String name) throws IOException {
        ReportPhotoStore.Photo p = found(photos.load(name));
        return ResponseEntity.ok().contentType(MediaType.parseMediaType(p.contentType()))
                .cacheControl(CacheControl.maxAge(Duration.ofDays(7)).cachePrivate()).body(p.bytes());
    }

    @ExceptionHandler(IllegalArgumentException.class)
    ResponseEntity<ApiError> badRequest(IllegalArgumentException e) {
        return error(e.getMessage());
    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    ResponseEntity<ApiError> unreadable(HttpMessageNotReadableException e) {
        return error("İstek gövdesi okunamadı.");
    }

    private static ResponseEntity<ApiError> error(String message) {
        HttpStatus s = HttpStatus.BAD_REQUEST;
        return ResponseEntity.status(s).body(new ApiError(s.value(), s.getReasonPhrase(), message, Instant.now()));
    }

    private ReportDto visible(Row row, String device, String key) {
        boolean full = adminKey.equals(key) || (device != null && device.equals(row.deviceId()));
        return full ? absolute(row.report()) : row.report().withoutPersonalData();
    }

    /** Telefon ve panel farklı adresten bağlanır: fotoğraf adresi isteğin geldiği sunucu adresiyle tamamlanır. */
    private static ReportDto absolute(ReportDto r) {
        return r.photoUrl() == null || !r.photoUrl().startsWith("/") ? r
                : r.withPhotoUrl(ServletUriComponentsBuilder.fromCurrentContextPath().path(r.photoUrl()).toUriString());
    }

    private static <T> T found(Optional<T> value) {
        return value.orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Bulunamadı."));
    }

    private static String requiredDevice(String header) {
        String d = device(header);
        if (d == null) {
            throw new IllegalArgumentException(Headers.DEVICE_ID + " başlığı gerekli.");
        }
        return d;
    }

    private static String device(String header) {
        if (header == null || header.isBlank()) {
            return null;
        }
        if (header.strip().length() > 64) {
            throw new IllegalArgumentException("Geçersiz " + Headers.DEVICE_ID);
        }
        return header.strip();
    }

    private static Near parseNear(String near, String radius) {
        if (near == null || near.isBlank()) {
            return null;
        }
        String[] p = near.split(",");
        try {
            return new Near(Double.parseDouble(p[0].strip()), Double.parseDouble(p[1].strip()),
                    Math.max(10, Math.min(number(radius, 1000), 20_000)));
        } catch (NumberFormatException | ArrayIndexOutOfBoundsException e) {
            throw new IllegalArgumentException("near biçimi: lat,lng");
        }
    }

    private static int number(String value, int fallback) {
        if (value == null || value.isBlank()) {
            return fallback;
        }
        try {
            return Integer.parseInt(value.strip());
        } catch (NumberFormatException e) {
            throw new IllegalArgumentException("Geçersiz sayı: " + value);
        }
    }
}
