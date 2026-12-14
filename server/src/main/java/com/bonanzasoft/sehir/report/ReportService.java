package com.bonanzasoft.sehir.report;

import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.panel.twin.TwinGeoData;
import com.bonanzasoft.sehir.report.ReportClusters.Cluster;
import com.bonanzasoft.sehir.report.ReportRepository.Box;
import com.bonanzasoft.sehir.report.ReportRepository.Filter;
import com.bonanzasoft.sehir.report.ReportRepository.Row;
import java.io.IOException;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;

/**
 * İhbarlar. Saf servis: HTTP'ye bağlı değil, asistan ve panel de kullanabilir.
 * Geçersiz girdi {@link IllegalArgumentException} olarak çıkar (mesajı kullanıcıya gösterilebilir).
 */
@Service
public class ReportService {

    static final Set<String> TYPES = Set.of("IHBAR", "ARIZA", "YARDIM", "ACIL");
    static final Set<String> STATUSES = Set.of("RECEIVED", "IN_PROGRESS", "RESOLVED");
    static final int MAX_DESCRIPTION = 2000;
    static final int MAX_LIMIT = 1000;

    /** Konum izni olmayan telefondan gelen ihbar kaybolmasın: şehir merkezine konur, mahalle alanında belirtilir. */
    static final double CENTER_LAT = 39.7500;
    static final double CENTER_LNG = 39.4900;
    static final String NO_LOCATION = "Konum belirtilmedi";

    private static final Logger log = LoggerFactory.getLogger(ReportService.class);

    /** {@code data} JSON'u. Aciliyet ve birim istemciden alınmaz, sunucu hesaplar. */
    public record NewReport(String type, String category, String description, Double lat, Double lng) {
    }

    public record Near(double lat, double lng, int radiusM) {
    }

    /** deviceId doluysa yalnızca o cihazın ihbarları. admin: birleşen ihbarların metinleri de eklenir. */
    public record Query(String deviceId, String type, String status, String category, Near near, int limit,
                        boolean admin) {
    }

    private final ReportRepository repository;
    private final ReportPhotoStore photos;
    private final TriageService triage;
    private final CityModeService cityMode;
    private final TwinGeoData geo;
    /** "Ben de yaşıyorum": aynı cihaz aynı ihbarı bir kez destekler. Tablosu yok, sunucu kapanınca sıfırlanır. */
    private final Set<String> supports = ConcurrentHashMap.newKeySet();

    public ReportService(ReportRepository repository, ReportPhotoStore photos, TriageService triage,
                         CityModeService cityMode, TwinGeoData geo) {
        this.repository = repository;
        this.photos = photos;
        this.triage = triage;
        this.cityMode = cityMode;
        this.geo = geo;
    }

    public Classification classify(String text, String type, Double lat, Double lng) {
        String t = text(text);
        if (t.isEmpty()) {
            throw new IllegalArgumentException("Açıklama boş olamaz.");
        }
        return triage.classify(t, lat, lng, isCrisis(type));
    }

    /** @param photo boş olabilir */
    public ReportDto create(NewReport in, byte[] photo, String deviceId) throws IOException {
        String type = in.type() == null || in.type().isBlank() ? "IHBAR" : oneOf(in.type(), TYPES, "tür");
        ReportCategory chosen = category(in.category());
        String text = text(in.description());
        if (text.isEmpty() && chosen == null) {
            throw new IllegalArgumentException("Açıklama yazın ya da kategori seçin.");
        }
        boolean located = in.lat() != null && in.lng() != null;
        if (located) {
            checkCoordinates(in.lat(), in.lng());
        }
        double lat = located ? in.lat() : CENTER_LAT;
        double lng = located ? in.lng() : CENTER_LNG;

        String photoUrl = photo == null || photo.length == 0 ? null : photos.save(photo);
        Classification c = resolve(text, chosen, in.lat(), in.lng(), isCrisis(type));
        Instant now = Instant.now();
        ReportDto draft = new ReportDto(0, type, c.category().name(),
                text.isEmpty() ? null : text, photoUrl, lat, lng, located ? neighborhood(lat, lng) : NO_LOCATION,
                c.urgency(), c.department(), "RECEIVED", 0, c.confidence(), c.source().name(), now, now);
        // Ekip zaten ilgileniyorsa yeni bildirim de o işe katılır, panelde ikinci bir iş açılmaz.
        boolean inProgress = rows(draft.category(), "IN_PROGRESS").stream()
                .anyMatch(r -> ReportClusters.same(r.report(), draft));
        ReportDto saved = repository.insert(draft, deviceId);
        if (inProgress) {
            repository.updateStatus(saved.id(), "IN_PROGRESS");
        }
        log.info("Yeni ihbar #{}: {} aciliyet {} ({})", saved.id(), saved.category(), saved.urgency(),
                saved.classificationSource());
        return findById(saved.id(), false).map(Row::report).orElse(saved);
    }

    /** Kullanıcı kategori seçtiyse onunki geçerlidir; aciliyeti yine sunucu belirler. */
    private Classification resolve(String text, ReportCategory chosen, Double lat, Double lng, boolean crisis) {
        Classification c = text.isEmpty() ? null : triage.classify(text, lat, lng, crisis);
        if (c != null && (chosen == null || c.category() == chosen)) {
            return c;
        }
        List<String> reasons = new ArrayList<>();
        int urgency = TriageRules.urgency(text, chosen, reasons);
        if (c != null && (c.source() == Classification.Source.LLM || c.confidence() >= TriageService.MIN_CONFIDENCE)) {
            urgency = Math.max(urgency, c.urgency());
        }
        return new Classification(chosen, urgency, chosen.department(), null, Classification.Source.USER, reasons);
    }

    public List<Row> find(Query q) {
        Near near = q.near();
        Box box = null;
        if (near != null) {
            checkCoordinates(near.lat(), near.lng());
            double dLat = near.radiusM() / 111_000.0;
            double dLng = dLat / Math.max(0.1, Math.cos(Math.toRadians(near.lat())));
            box = new Box(near.lat() - dLat, near.lat() + dLat, near.lng() - dLng, near.lng() + dLng);
        }
        ReportCategory category = category(q.category());
        List<Row> rows = repository.find(new Filter(q.deviceId(), optional(q.type(), TYPES, "tür"),
                optional(q.status(), STATUSES, "durum"), category == null ? null : category.name(), box),
                Math.max(1, Math.min(q.limit(), MAX_LIMIT)));
        if (near != null) {
            // Konumsuz ihbarlar merkezde duruyor: "yakınında" diye gösterilmez.
            rows = rows.stream().filter(r -> !NO_LOCATION.equals(r.report().neighborhood()))
                    .filter(r -> distanceM(near.lat(), near.lng(), r.report()) <= near.radiusM())
                    .sorted(Comparator.comparingDouble(r -> distanceM(near.lat(), near.lng(), r.report()))).toList();
        }
        if (rows.isEmpty()) {
            return rows;
        }
        ReportClusters clusters = new ReportClusters(rows(category == null ? null : category.name(), null));
        if (q.deviceId() != null) {
            return rows.stream().map(r -> view(r, clusters.of(r), false)).toList();
        }
        Set<Long> shown = new HashSet<>();
        return rows.stream().map(clusters::of).filter(c -> shown.add(c.head().report().id()))
                .map(c -> view(c.head(), c, q.admin())).toList();
    }

    public Optional<Row> findById(long id, boolean admin) {
        return repository.findById(id).map(r -> view(r, cluster(r), admin));
    }

    /** Birleşen ihbarların hepsi birlikte ilerler: sorun çözülünce bildiren herkes "Çözüldü" görür. */
    public Optional<ReportDto> changeStatus(long id, String status) {
        String s = oneOf(status, STATUSES, "durum");
        Optional<Row> row = repository.findById(id);
        if (row.isEmpty()) {
            return Optional.empty();
        }
        cluster(row.get()).members().forEach(m -> repository.updateStatus(m.report().id(), s));
        return findById(id, true).map(Row::report);
    }

    private List<Row> rows(String category, String status) {
        return repository.find(new Filter(null, null, status, category, null), MAX_LIMIT);
    }

    private Cluster cluster(Row row) {
        return new ReportClusters(rows(row.report().category(), row.report().status())).of(row);
    }

    /** İhbarın gösterilecek hali: destek sayısına aynı sorunu bildirenler de katılır. */
    private static Row view(Row row, Cluster cluster, boolean admin) {
        ReportDto r = row.report();
        boolean head = cluster.head().report().id() == r.id();
        ReportDto shown = r.withSupport(cluster.supportersExcept(row),
                admin && head ? cluster.allTexts() : r.description());
        if (admin && head && shown.photoUrl() == null) {
            shown = cluster.members().stream().map(m -> m.report().photoUrl()).filter(Objects::nonNull).findFirst()
                    .map(shown::withPhotoUrl).orElse(shown);
        }
        return new Row(shown, row.deviceId());
    }

    /** Aynı cihazın ikinci desteği ve kişinin kendi ihbarı sayılmaz; sayı değişmeden döner. */
    public Optional<ReportDto> support(long id, String deviceId) {
        Optional<Row> row = repository.findById(id);
        if (row.isEmpty()) {
            return Optional.empty();
        }
        Cluster cluster = cluster(row.get());
        boolean counted = cluster.reportedBy(deviceId) || cluster.members().stream()
                .anyMatch(m -> supports.contains(m.report().id() + ":" + deviceId));
        if (!counted && supports.add(id + ":" + deviceId)) {
            repository.incrementSupport(id);
        }
        return findById(id, false).map(Row::report);
    }

    private boolean isCrisis(String type) {
        return (type != null && "ACIL".equalsIgnoreCase(type.strip())) || cityMode.isCrisis();
    }

    private String neighborhood(double lat, double lng) {
        TwinGeoData.Neighborhood n = geo.neighborhoodAt(lat, lng);
        return n == null ? null : n.name();
    }

    private static ReportCategory category(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        return ReportCategory.parse(value)
                .orElseThrow(() -> new IllegalArgumentException("Geçersiz kategori: " + value));
    }

    private static String text(String value) {
        String t = value == null ? "" : value.strip();
        if (t.length() > MAX_DESCRIPTION) {
            throw new IllegalArgumentException("Açıklama en fazla " + MAX_DESCRIPTION + " karakter olabilir.");
        }
        return t;
    }

    private static String optional(String value, Set<String> allowed, String field) {
        return value == null || value.isBlank() ? null : oneOf(value, allowed, field);
    }

    private static String oneOf(String value, Set<String> allowed, String field) {
        String v = value == null ? "" : value.strip().toUpperCase(Locale.ROOT);
        if (!allowed.contains(v)) {
            throw new IllegalArgumentException("Geçersiz " + field + ": " + value);
        }
        return v;
    }

    private static void checkCoordinates(double lat, double lng) {
        if (!(Math.abs(lat) <= 90 && Math.abs(lng) <= 180)) {
            throw new IllegalArgumentException("Geçersiz konum.");
        }
    }

    static double distanceM(double lat, double lng, ReportDto b) {
        double dLat = Math.toRadians(b.lat() - lat);
        double dLng = Math.toRadians(b.lng() - lng);
        double h = Math.pow(Math.sin(dLat / 2), 2) + Math.cos(Math.toRadians(lat))
                * Math.cos(Math.toRadians(b.lat())) * Math.pow(Math.sin(dLng / 2), 2);
        return 2 * 6_371_000 * Math.asin(Math.sqrt(h));
    }
}
