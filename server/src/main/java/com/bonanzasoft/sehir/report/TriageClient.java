package com.bonanzasoft.sehir.report;

import java.time.Duration;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

/** Python triyaj servisi ({@code POST {TRIAGE_URL}/triage}). Servis kapalıysa boş döner, hata fırlatmaz. */
@Component
public class TriageClient {

    private static final Logger log = LoggerFactory.getLogger(TriageClient.class);

    /** {@code source}: MODEL (sınıflandırıcı) | LLM (Python servisi acil durum metnini yerel Gemma'ya sordu) | RULES. */
    record TriageResponse(String category, Integer urgency, String department, Double confidence,
                          List<String> reasons, String source) {
    }

    /**
     * Python servisi acil durum metinlerini yerel Gemma'ya sorar ve en fazla 7 sn bekler
     * ({@code EMERGENCY_LLM_TIMEOUT}). Bu süre buradaki okuma süresinden kısa olmalı; yoksa servis
     * cevap vermeden bağlantı kesilir ve Gemma'nın kararı hiç kullanılmaz.
     */
    static final Duration READ_TIMEOUT = Duration.ofSeconds(10);

    private final RestClient client;

    public TriageClient(@Value("${app.triage-url}") String baseUrl) {
        // HTTP/1.1 istemcisi: uvicorn, Java HttpClient'ın HTTP/2 yükseltme isteğini desteklemiyor.
        SimpleClientHttpRequestFactory http = new SimpleClientHttpRequestFactory();
        http.setConnectTimeout(Duration.ofSeconds(1));
        http.setReadTimeout(READ_TIMEOUT);
        this.client = RestClient.builder().baseUrl(baseUrl).requestFactory(http).build();
    }

    public Optional<Classification> classify(String text, Double lat, Double lng, boolean crisis) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("text", text);
        body.put("mode", crisis ? "CRISIS" : "NORMAL");
        if (lat != null && lng != null) {
            body.put("lat", lat);
            body.put("lng", lng);
        }
        try {
            TriageResponse r = client.post().uri("/triage").contentType(MediaType.APPLICATION_JSON).body(body)
                    .retrieve().body(TriageResponse.class);
            ReportCategory category = r == null ? null : ReportCategory.parse(r.category()).orElse(null);
            if (category == null || r.urgency() == null || r.confidence() == null) {
                log.warn("Triyaj servisinden beklenmeyen cevap: {}", r);
                return Optional.empty();
            }
            return Optional.of(new Classification(category, Math.max(1, Math.min(5, r.urgency())),
                    category.department(), r.confidence(), source(r.source()),
                    r.reasons() == null ? List.of() : r.reasons()));
        } catch (RuntimeException e) {
            log.warn("Triyaj servisine ulaşılamadı, yedeğe geçiliyor: {}", e.toString());
            return Optional.empty();
        }
    }

    /** Eski servis {@code source} göndermez: o zaman sınıflandırıcı (MODEL) sayılır. */
    static Classification.Source source(String raw) {
        if ("LLM".equals(raw)) return Classification.Source.LLM;
        if ("RULES".equals(raw)) return Classification.Source.RULES;
        return Classification.Source.MODEL;
    }
}
