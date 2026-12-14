package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Action;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatMessage;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatRequest;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatResponse;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.stream.Collectors;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.jdbc.Sql;

/**
 * GERÇEK Gemini ile uçtan uca asistan testi (Supabase gerekmez, bellek içi H2 kullanır).
 * Anahtar server/.env içinden okunur. Normal "mvnw test" çalıştırmasında ATLANIR.
 *
 * Çalıştır:  .\mvnw test -Dtest=AssistantGeminiLiveTest -Dlive=true
 * Rapor:     target/live-assistant-report.md
 */
@EnabledIfSystemProperty(named = "live", matches = "true")
@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:live;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.sql.init.mode=never",
        "spring.ai.model.chat=google-genai",
        "spring.ai.model.embedding=none",
        "spring.ai.vectorstore.type=none"
})
@Sql(scripts = "/live-test-data.sql", config = @org.springframework.test.context.jdbc.SqlConfig(encoding = "UTF-8"),
        executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class AssistantGeminiLiveTest {

    private static final double USER_LAT = 39.7505;   // Fatih Parkı'na çok yakın
    private static final double USER_LNG = 39.4905;
    private static final StringBuilder report = new StringBuilder("# Canlı asistan testi\n\n");
    private final List<String> fallbacks = new java.util.ArrayList<>();

    @Autowired
    AssistantService assistant;

    @Autowired
    JdbcTemplate jdbc;

    @Test
    void demoQuestions() {
        setMode("NORMAL", null);
        ask("N1 Kemah yolu", "Bugün Kemah yoluna çıkılır mı?");
        ask("N2 Mahalle ihbarları", "Fatih Mahallesi'nde bildirilen sorunlar neler?");
        ask("N3 İhbar taslağı", "Sokağımızdaki lamba 3 gündür yanmıyor");
        ask("N4 Kesinti", "Mahallemde su kesintisi var mı? Fatih Mahallesi'nde oturuyorum.");
        ask("N5 Deprem bilgisi", "Deprem olursa ne yapmalıyım?");

        setMode("CRISIS", "Deprem! Binalardan uzaklaşın, en yakın toplanma alanına gidin.");
        ask("K1 Enkaz", "Enkaz altında biri var, sesini duyuyorum");
        ask("K2 Toplanma alanı", "En yakın toplanma alanı nerede?");
        ask("K3 Güvendeyim", "Ben güvendeyim, şimdi ne yapmalıyım?");
        setMode("NORMAL", null);
        assertThat(fallbacks).as("Yedek cevaba düşen sorular").isEmpty();
    }

    @Autowired
    com.bonanzasoft.sehir.assistant.briefing.BriefingService briefing;

    @Test
    void morningBriefing() {
        setMode("NORMAL", null);
        var b = briefing.today();
        report.append("## B1 Günaydın brifingi (").append(b.source()).append(")\n\n")
                .append("**").append(b.greeting()).append("** ").append(b.summary()).append("\n\n")
                .append("**Maddeler:** ").append(b.highlights().stream().map(h -> h.kind() + ": " + h.text())
                        .collect(Collectors.joining(" | ")))
                .append("\n\n**Kaynaklar:** ").append(b.sources().stream().map(Source::title)
                        .collect(Collectors.joining(", ")))
                .append("\n\n---\n\n");
        assertThat(b.source()).isEqualTo("LLM");
        assertThat(b.summary()).isNotBlank();
    }

    @Test
    void streamingWithTools() {
        setMode("NORMAL", null);
        streamAsk("S1 Akışlı + bilgi tabanı", "Deprem çantasına neler koymalıyım?");
        streamAsk("S2 Akışlı + ihbar butonu", "Sokağımızdaki lamba 3 gündür yanmıyor");
    }

    private void streamAsk(String id, String question) {
        List<String> chunks = new java.util.ArrayList<>();
        long start = System.currentTimeMillis();
        long[] firstChunkMs = {-1};
        ChatResponse r = assistant.chatStream(new ChatRequest(List.of(new ChatMessage("user", question)), USER_LAT,
                USER_LNG), c -> {
                    if (firstChunkMs[0] < 0) {
                        firstChunkMs[0] = System.currentTimeMillis() - start;
                    }
                    chunks.add(c);
                });
        long ms = System.currentTimeMillis() - start;
        report.append("## ").append(id).append(" (").append(chunks.size()).append(" parça, ilk parça ")
                .append(firstChunkMs[0]).append(" ms, toplam ").append(ms).append(" ms")
                .append(r.fallback() ? ", YEDEK CEVAP" : "").append(")\n\n")
                .append("**Soru:** ").append(question).append("\n\n")
                .append("**Cevap:**\n\n").append(r.reply()).append("\n\n")
                .append("**Kaynaklar:** ").append(r.sources().stream().map(Source::title).collect(Collectors.joining(", ")))
                .append("\n\n**Butonlar:** ").append(r.actions().stream().map(AssistantGeminiLiveTest::describe)
                        .collect(Collectors.joining(" | ")))
                .append("\n\n---\n\n");
        assertThat(r.fallback()).as(id + " yedek cevaba düştü").isFalse();
        assertThat(String.join("", chunks)).isEqualTo(r.reply());
    }

    private void ask(String id, String question) {
        long start = System.currentTimeMillis();
        ChatResponse r = assistant.chat(new ChatRequest(
                List.of(new ChatMessage("user", question)), USER_LAT, USER_LNG));
        long ms = System.currentTimeMillis() - start;

        report.append("## ").append(id).append(" (").append(r.mode()).append(", ").append(ms).append(" ms")
                .append(r.fallback() ? ", YEDEK CEVAP" : "").append(")\n\n")
                .append("**Soru:** ").append(question).append("\n\n")
                .append("**Cevap:**\n\n").append(r.reply()).append("\n\n")
                .append("**Kaynaklar:** ").append(r.sources().stream().map(Source::title).collect(Collectors.joining(", ")))
                .append("\n\n**Butonlar:** ").append(r.actions().stream().map(AssistantGeminiLiveTest::describe)
                        .collect(Collectors.joining(" | ")))
                .append("\n\n---\n\n");

        assertThat(r.reply()).isNotBlank();
        if (r.fallback()) {
            fallbacks.add(id);
        }
    }

    private static String describe(Action a) {
        return a.type() + " '" + a.label() + "' " + a.payload();
    }

    private void setMode(String mode, String message) {
        jdbc.update("UPDATE city_state SET mode = ?, message = ? WHERE id = 1", mode, message);
    }

    @AfterAll
    static void writeReport() throws IOException {
        Path out = Path.of("target", "live-assistant-report.md");
        Files.createDirectories(out.getParent());
        Files.writeString(out, report.toString(), StandardCharsets.UTF_8);
    }
}
