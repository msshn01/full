package com.bonanzasoft.sehir.assistant.tools;

import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository;
import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository.AssemblyPoint;
import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository.Announcement;
import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository.ReportSummary;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.common.citymode.CityModeService.CityStateDto;
import java.time.Instant;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;

/**
 * Şehrin veritabanındaki canlı bilgilerini LLM'e veren araçlar (sadece okuma).
 * İstek başına yeni örnek: kullanıcının konumunu bilir ve kullanılan kaynakları toplar
 * ({@link #sources()} → cevabın sources[] alanı).
 */
public class CityDataTools {

    static final ZoneId TURKEY = ZoneId.of("Europe/Istanbul");
    private static final DateTimeFormatter DATE_TIME =
            DateTimeFormatter.ofPattern("d MMMM HH:mm", Locale.forLanguageTag("tr")).withZone(TURKEY);
    private static final DateTimeFormatter DATE =
            DateTimeFormatter.ofPattern("dd.MM.yyyy").withZone(TURKEY);

    private static final Map<String, String> STATUS_TR = Map.of(
            "RECEIVED", "alındı", "IN_PROGRESS", "işlemde", "RESOLVED", "çözüldü");

    private final AssistantDataRepository repository;
    private final CityModeService cityModeService;
    private final Double userLat;
    private final Double userLng;
    private final Map<String, Source> sources = new LinkedHashMap<>();

    public CityDataTools(AssistantDataRepository repository, CityModeService cityModeService,
                         Double userLat, Double userLng) {
        this.repository = repository;
        this.cityModeService = cityModeService;
        this.userLat = userLat;
        this.userLng = userLng;
    }

    public List<Source> sources() {
        return List.copyOf(sources.values());
    }

    // ---------------------------------------------------------------- araçlar

    public record ReportInfo(long id, String type, String category, String description, String neighborhood,
                             int urgency, String status, int supportCount, String createdAt) {
    }

    @Tool(description = """
            Şehirde vatandaşların bildirdiği son ihbarları, arızaları ve yardım taleplerini getirir \
            (ör. "mahallemde hangi sorunlar var", "yollarla ilgili şikâyetler", "lamba arızası bildirilmiş mi"). \
            Sonuçta kişisel veri yoktur. Her kaydın id'si ekran yönlendirmesinde itemId olarak kullanılabilir.""")
    public List<ReportInfo> getRecentReports(
            @ToolParam(required = false, description = "Mahalle adı veya bir parçası; bilinmiyorsa boş bırak") String neighborhood,
            @ToolParam(required = false, description = "Kategori: ALTYAPI_YOL, AYDINLATMA, SU_KANALIZASYON, COP_CEVRE, "
                    + "TRAFIK, PARK_BAHCE, GURULTU, GUVENLIK, KAR_BUZLANMA, SOSYAL_YARDIM, DIGER, ENKAZ, YARALI, "
                    + "SU_GIDA, BARINMA, ILAC_SAGLIK, YANGIN, GAZ_KACAGI; hepsi için boş bırak") String category,
            @ToolParam(required = false, description = "true ise sadece henüz çözülmemiş olanlar") Boolean onlyOpen) {

        List<ReportSummary> rows = repository.findReports(neighborhood, category, Boolean.TRUE.equals(onlyOpen), 10);
        addSource("Belediye ihbar kayıtları");
        return rows.stream().map(r -> new ReportInfo(r.id(), r.type(), r.category(), r.description(),
                r.neighborhood(), r.urgency(), STATUS_TR.getOrDefault(r.status(), r.status()), r.supportCount(),
                r.createdAt() == null ? null : DATE_TIME.format(r.createdAt()))).toList();
    }

    public record AssemblyPointInfo(String name, String neighborhood, Double distanceKm, Integer capacity,
                                    String directionsUrl) {
    }

    @Tool(description = """
            Kullanıcıya en yakın acil toplanma alanlarını (deprem vb. afetlerde gidilecek güvenli alanlar) \
            mesafeleriyle birlikte getirir. Kullanıcının konumu biliniyorsa en yakın 3 alanı, bilinmiyorsa \
            tüm alanları mesafesiz döndürür; bu durumda kullanıcıdan konum izni vermesini iste.""")
    public List<AssemblyPointInfo> getNearestAssemblyPoints() {
        List<AssemblyPoint> points = repository.findAssemblyPoints();
        addSource("Acil toplanma alanları (AFAD / Belediye)");
        if (userLat == null || userLng == null) {
            return points.stream().map(p -> info(p, null)).toList();
        }
        return points.stream()
                .map(p -> info(p, round1(haversineKm(userLat, userLng, p.lat(), p.lng()))))
                .sorted(Comparator.comparing(AssemblyPointInfo::distanceKm))
                .limit(3)
                .toList();
    }

    public record AnnouncementInfo(long id, String title, String body, String level, String date) {
    }

    @Tool(description = """
            Belediyenin ve yetkililerin yayınladığı son duyuruları getirir: planlı su/elektrik kesintileri, \
            yol çalışmaları, uyarılar, acil durum duyuruları. Kesinti veya duyuru sorularında kullan.""")
    public List<AnnouncementInfo> getAnnouncements() {
        List<Announcement> rows = repository.findAnnouncements(5);
        addSource("Belediye duyuruları");
        return rows.stream().map(a -> new AnnouncementInfo(a.id(), a.title(), a.body(), a.level(),
                a.createdAt() == null ? null : DATE.format(a.createdAt()))).toList();
    }

    public record CityStatusInfo(String mode, String message, String updatedAt) {
    }

    @Tool(description = "Şehrin anlık durumunu getirir: NORMAL veya CRISIS (kriz/afet modu) ve varsa yetkili mesajı.")
    public CityStatusInfo getCityStatus() {
        CityStateDto state = cityModeService.current();
        addSource("Şehir durumu (Belediye / AFAD paneli)");
        return new CityStatusInfo(state.mode().name(), state.message(),
                state.updatedAt() == null ? null : DATE_TIME.format(state.updatedAt()));
    }

    // ---------------------------------------------------------------- yardımcılar

    private void addSource(String title) {
        sources.putIfAbsent(title, new Source(title, null, DATE.format(Instant.now())));
    }

    private static AssemblyPointInfo info(AssemblyPoint p, Double distanceKm) {
        String url = String.format(Locale.ROOT,
                "https://www.google.com/maps/dir/?api=1&destination=%.6f,%.6f&travelmode=walking", p.lat(), p.lng());
        return new AssemblyPointInfo(p.name(), p.neighborhood(), distanceKm, p.capacity(), url);
    }

    static double haversineKm(double lat1, double lng1, double lat2, double lng2) {
        double r = 6371.0;
        double dLat = Math.toRadians(lat2 - lat1);
        double dLng = Math.toRadians(lng2 - lng1);
        double a = Math.sin(dLat / 2) * Math.sin(dLat / 2)
                + Math.cos(Math.toRadians(lat1)) * Math.cos(Math.toRadians(lat2))
                * Math.sin(dLng / 2) * Math.sin(dLng / 2);
        return 2 * r * Math.asin(Math.sqrt(a));
    }

    private static double round1(double v) {
        return Math.round(v * 10.0) / 10.0;
    }
}
