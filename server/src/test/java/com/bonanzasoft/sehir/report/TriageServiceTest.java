package com.bonanzasoft.sehir.report;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.report.Classification.Source;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CountDownLatch;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

/** Triyaj zinciri: model → Gemma (sahte Ollama) → yedek. */
class TriageServiceTest {

    private final TriageClient model = mock(TriageClient.class);
    private final CountDownLatch asked = new CountDownLatch(1);
    private volatile CountDownLatch hold = new CountDownLatch(0);
    private volatile String gemma;
    private volatile String request;
    private HttpServer ollama;
    private TriageService service;

    @BeforeEach
    void start() throws IOException {
        ollama = HttpServer.create(new InetSocketAddress("localhost", 0), 0);
        ollama.createContext("/api/chat", ex -> {
            request = new String(ex.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
            asked.countDown();
            try {
                hold.await();
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
            }
            byte[] body = ("{\"message\":{\"content\":" + JsonMapper.builder().build().writeValueAsString(gemma) + "}}")
                    .getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().add("Content-Type", "application/json");
            ex.sendResponseHeaders(gemma == null ? 500 : 200, body.length);
            ex.getResponseBody().write(body);
            ex.close();
        });
        ollama.start();
        service = new TriageService(model, new LlmClassifier("gemma-test",
                "http://localhost:" + ollama.getAddress().getPort()));
    }

    @AfterEach
    void stop() {
        ollama.stop(0);
    }

    private void modelSays(ReportCategory c, int urgency, double confidence, String... reasons) {
        when(model.classify(anyString(), any(), any(), anyBoolean())).thenReturn(Optional.of(
                new Classification(c, urgency, c.department(), confidence, Source.MODEL, List.of(reasons))));
    }

    private void llmSays(String reply) {
        gemma = reply;
    }

    @Test
    void confidentModelWinsAndLlmIsNotAsked() {
        modelSays(ReportCategory.AYDINLATMA, 2, 0.6);
        llmSays("{\"category\":\"TRAFIK\",\"urgency\":3}");
        assertThat(service.classify("lamba yanmıyor", null, null, false).source()).isEqualTo(Source.MODEL);
        assertThat(request).isNull();
    }

    @Test
    void gemmaAnswerFromTriageServiceIsUsedWithoutAskingAgain() {
        // Python servisi acil durum metnini zaten Gemma'ya sordu: güven 0 (kalibre değil) ama kaynak LLM.
        when(model.classify(anyString(), any(), any(), anyBoolean())).thenReturn(Optional.of(
                new Classification(ReportCategory.YARALI, 5, ReportCategory.YARALI.department(), 0.0, Source.LLM,
                        List.of("Yerel model: gemma3:4b"))));
        llmSays("{\"category\":\"DIGER\",\"urgency\":1}");
        Classification c = service.classify("Komşum düştü, kanaması var", null, null, true);
        assertThat(c.source()).isEqualTo(Source.LLM);
        assertThat(c.category()).isEqualTo(ReportCategory.YARALI);
        assertThat(request).isNull();
    }

    @Test
    void triageServiceSourceIsReadFromResponse() {
        assertThat(TriageClient.source("LLM")).isEqualTo(Source.LLM);
        assertThat(TriageClient.source("RULES")).isEqualTo(Source.RULES);
        assertThat(TriageClient.source("MODEL")).isEqualTo(Source.MODEL);
        assertThat(TriageClient.source(null)).isEqualTo(Source.MODEL);   // eski servis
    }

    @Test
    void unsureModelFallsBackToLlm() {
        modelSays(ReportCategory.YANGIN, 5, 0.24);
        llmSays("{\"category\":\"ALTYAPI_YOL\",\"urgency\":4}");
        Classification c = service.classify("Fırtınada çatı uçtu yola düştü", null, null, false);
        assertThat(c.source()).isEqualTo(Source.LLM);
        assertThat(c.category()).isEqualTo(ReportCategory.ALTYAPI_YOL);
        assertThat(c.urgency()).isEqualTo(4);
        assertThat(c.department()).isEqualTo("Belediye - Fen İşleri");
        assertThat(request).contains("çatı uçtu").contains("\"gemma-test\"").doesNotContain("\"ENKAZ\"");
    }

    @Test
    void llmCannotLowerLifeThreateningUrgency() {
        modelSays(ReportCategory.AYDINLATMA, 5, 0.4, "Hayati tehlike: sarkan (en az 5)");
        llmSays("{\"category\":\"AYDINLATMA\",\"urgency\":2}");
        assertThat(service.classify("sarkan kablo", null, null, false).urgency()).isEqualTo(5);
    }

    @Test
    void llmCannotDemoteCriticalCategoryInCrisis() {
        modelSays(ReportCategory.ENKAZ, 5, 0.5);
        llmSays("{\"category\":\"GUVENLIK\",\"urgency\":4}");
        assertThat(service.classify("Apartman yerle bir oldu", null, null, true).category()).isEqualTo(ReportCategory.ENKAZ);
        // Tersi serbest: modelin sıradan sandığı mesajı LLM krize yükseltebilir
        modelSays(ReportCategory.SU_KANALIZASYON, 3, 0.5);
        llmSays("{\"category\":\"SU_GIDA\",\"urgency\":4}");
        assertThat(service.classify("su içemedik", null, null, true).category()).isEqualTo(ReportCategory.SU_GIDA);
    }

    @Test
    void invalidLlmAnswersAreIgnored() {
        modelSays(ReportCategory.TRAFIK, 3, 0.5);
        for (String bad : new String[] {"bilmiyorum", "{\"category\":\"UYDURMA\",\"urgency\":3}",
                "{\"category\":\"TRAFIK\",\"urgency\":9}", "{bozuk}", "{\"category\":\"ENKAZ\",\"urgency\":5}"}) {
            llmSays(bad);
            assertThat(service.classify("kavşak", null, null, false).source()).as(bad).isEqualTo(Source.MODEL);
        }
    }

    @Test
    void busyGemmaIsSkippedInsteadOfQueued() throws Exception {
        modelSays(ReportCategory.TRAFIK, 3, 0.5);
        llmSays("{\"category\":\"ALTYAPI_YOL\",\"urgency\":4}");
        hold = new CountDownLatch(1);
        var first = CompletableFuture.supplyAsync(() -> service.classify("birinci", null, null, false));
        asked.await();
        assertThat(service.classify("ikinci", null, null, false).source()).isEqualTo(Source.MODEL);
        hold.countDown();
        assertThat(first.get().source()).isEqualTo(Source.LLM);
    }

    @Test
    void rulesAnswerWhenEverythingIsDown() {
        when(model.classify(anyString(), any(), any(), anyBoolean())).thenReturn(Optional.empty());
        Classification c = service.classify("Sokak LAMBASI yanmıyor, çok karanlık", null, null, false);
        assertThat(c.source()).isEqualTo(Source.RULES);
        assertThat(c.category()).isEqualTo(ReportCategory.AYDINLATMA);
        assertThat(c.confidence()).isLessThan(TriageService.MIN_CONFIDENCE);

        assertThat(service.classify("asdf", null, null, false).category()).isEqualTo(ReportCategory.DIGER);
        assertThat(service.classify("Enkaz altında mahsur kaldık", null, null, true))
                .extracting(Classification::category, Classification::urgency)
                .containsExactly(ReportCategory.ENKAZ, 5);
        assertThat(service.classify("Parkta BIÇAKLI kavga", null, null, false).urgency()).isEqualTo(5);
        assertThat(service.classify("Elektrik direği devrildi, teller yerde", null, null, false).urgency()).isEqualTo(5);
        // Kriz modunda sıradan ihbar kendi kategorisinde kalır, aciliyeti yükselmez
        assertThat(service.classify("yolda çukur var", null, null, true))
                .extracting(Classification::category, Classification::urgency)
                .containsExactly(ReportCategory.ALTYAPI_YOL, 3);
        // "kanalizasyon" içindeki "kan" ve "bakımsız" içindeki "akım" aciliyeti yükseltmez
        assertThat(service.classify("kanalizasyon kokuyor", null, null, false).urgency()).isEqualTo(3);
    }
}
