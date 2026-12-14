package com.bonanzasoft.sehir.assistant.tools;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Action;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;

/**
 * LLM'in kullanıcıya "ilgili ekrana git" butonu önermesini sağlayan araçlar.
 * Her istek için YENİ bir örnek oluşturulur; önerilen butonlar {@link #actions()} ile toplanır
 * ve cevabın actions[] alanına eklenir. Bu araçlar hiçbir şey kaydetmez / göndermez.
 *
 * Ekran ve bölüm adları uygulamayla ortak sözleşmedir (bkz. CLAUDE.md → "Asistan aksiyonları").
 */
public class NavigationTools {

    public static final Set<String> SCREENS = Set.of(
            "DAILY", "REPORT_FORM", "MY_REPORTS", "EMERGENCY", "ASSEMBLY_POINTS", "ASSISTANT");

    public static final Set<String> DAILY_SECTIONS = Set.of(
            "weather", "air_quality", "earthquakes", "outages", "pharmacies", "roads", "news", "events", "announcements");

    public static final Set<String> REPORT_TYPES = Set.of("IHBAR", "ARIZA", "YARDIM", "ACIL");

    private static final int MAX_ACTIONS = 3;

    private final List<Action> actions = new ArrayList<>();

    public List<Action> actions() {
        return List.copyOf(actions);
    }

    @Tool(description = """
            Kullanıcıya uygulamada ilgili ekrana gitmesi için bir buton önerir. Kullanıcı bir bilgiyi \
            detaylı görmek isteyebileceğinde veya bir işlemi o ekranda yapacaksa kullan.
            Ekranlar: DAILY (ana sayfa kartları), MY_REPORTS (kullanıcının ihbarları ve durumları), \
            EMERGENCY (acil durum ekranı), ASSEMBLY_POINTS (en yakın toplanma alanları haritası).
            Yeni bir ihbar için bu aracı değil prepareReportDraft aracını kullan.""")
    public String suggestScreen(
            @ToolParam(description = "Ekran: DAILY, MY_REPORTS, EMERGENCY veya ASSEMBLY_POINTS") String screen,
            @ToolParam(required = false, description = "Sadece DAILY için bölüm: weather, air_quality, earthquakes, "
                    + "outages, pharmacies, roads, news, events, announcements") String section,
            @ToolParam(required = false, description = "Belirli bir kayıt (haber, ihbar, duyuru) varsa onun id'si") String itemId,
            @ToolParam(description = "Buton yazısı, kısa ve Türkçe. Örnek: 'Kesintileri gör'") String label) {

        String s = normalize(screen);
        if (s == null || !SCREENS.contains(s) || "REPORT_FORM".equals(s)) {
            return "Geçersiz ekran. Geçerli ekranlar: DAILY, MY_REPORTS, EMERGENCY, ASSEMBLY_POINTS.";
        }
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("screen", s);
        if ("DAILY".equals(s) && section != null && DAILY_SECTIONS.contains(section.trim().toLowerCase())) {
            payload.put("section", section.trim().toLowerCase());
        }
        if (itemId != null && !itemId.isBlank()) {
            payload.put("itemId", itemId.trim());
        }
        return add(new Action("NAVIGATE", label(label, "Ekrana git"), payload));
    }

    @Tool(description = """
            Kullanıcı şehirde bir sorun bildirmek, arıza/ihbar/şikâyet iletmek veya yardım istemek \
            istediğinde, ihbar formunu ÖNCEDEN DOLDURULMUŞ olarak açan bir buton hazırlar. \
            İhbarı GÖNDERMEZ: kullanıcı formu kontrol edip kendisi gönderir. \
            Bu aracı kullandıysan kullanıcıya butona basarak formu kontrol etmesini söyle.""")
    public String prepareReportDraft(
            @ToolParam(description = "Tür: IHBAR (genel sorun), ARIZA (bozuk altyapı), YARDIM (yardım talebi), ACIL (kriz anı)") String type,
            @ToolParam(description = "Kategori: ALTYAPI_YOL, AYDINLATMA, SU_KANALIZASYON, COP_CEVRE, TRAFIK, PARK_BAHCE, "
                    + "GURULTU, GUVENLIK, KAR_BUZLANMA, SOSYAL_YARDIM, DIGER; krizde ENKAZ, YARALI, SU_GIDA, BARINMA, "
                    + "ILAC_SAGLIK, YANGIN, GAZ_KACAGI") String category,
            @ToolParam(description = "Kullanıcının anlattığı sorunun kısa, düzgün Türkçe açıklaması") String description) {

        String t = normalize(type);
        if (t == null || !REPORT_TYPES.contains(t)) {
            t = "IHBAR";
        }
        Map<String, Object> prefill = new LinkedHashMap<>();
        prefill.put("type", t);
        String c = normalize(category);
        if (c != null) {
            prefill.put("category", c);
        }
        if (description != null && !description.isBlank()) {
            prefill.put("description", description.strip());
        }
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("screen", "REPORT_FORM");
        payload.put("prefill", prefill);
        return add(new Action("NAVIGATE", "ACIL".equals(t) ? "Acil talebi oluştur" : "İhbar formunu aç", payload));
    }

    @Tool(description = "Bir haberin veya duyurunun asıl web sayfasını açan buton hazırlar. Sadece araçlardan "
            + "gelen gerçek bir bağlantı (url) varsa kullan; bağlantı uydurma.")
    public String suggestLink(
            @ToolParam(description = "Araçtan gelen tam bağlantı (https://...)") String url,
            @ToolParam(description = "Buton yazısı. Örnek: 'Haberi oku'") String label) {
        if (url == null || !url.startsWith("https://")) {
            return "Geçersiz bağlantı; sadece https bağlantıları kabul edilir.";
        }
        return add(new Action("OPEN_URL", label(label, "Bağlantıyı aç"), Map.of("url", url.strip())));
    }

    private String add(Action action) {
        boolean duplicate = actions.stream().anyMatch(a ->
                a.type().equals(action.type()) && Objects.equals(a.payload(), action.payload()));
        if (duplicate) {
            return "Bu buton zaten eklendi.";
        }
        if (actions.size() >= MAX_ACTIONS) {
            return "En fazla " + MAX_ACTIONS + " buton eklenebilir; yeni buton eklenmedi.";
        }
        actions.add(action);
        return "Buton eklendi: " + action.label();
    }

    private static String normalize(String value) {
        return value == null || value.isBlank() ? null : value.trim().toUpperCase(java.util.Locale.ROOT);
    }

    private static String label(String label, String fallback) {
        return label == null || label.isBlank() ? fallback : label.strip();
    }
}
