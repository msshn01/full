package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatMessage;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatRequest;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatResponse;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.assistant.llm.ChatModels;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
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
 * GERÇEK yerel Gemma 3 (Ollama) ile asistan testi. Her soru provider=ollama ile sorulur.
 * Önce: Ollama çalışıyor olmalı ve "ollama pull gemma3:4b". Normal "mvnw test" çalıştırmasında ATLANIR.
 *
 * Çalıştır:  .\mvnw test -Dtest=AssistantOllamaLiveTest -Dlive=true
 * Rapor:     target/live-ollama-report.md
 */
@EnabledIfSystemProperty(named = "live", matches = "true")
@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:liveollama;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.sql.init.mode=never",
        "spring.ai.model.chat=ollama",
        "spring.ai.model.embedding=none",
        "spring.ai.vectorstore.type=none",
        "spring.ai.ollama.chat.model=gemma3:4b"
})
@Sql(scripts = "/live-test-data.sql", config = @org.springframework.test.context.jdbc.SqlConfig(encoding = "UTF-8"),
        executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class AssistantOllamaLiveTest {

    private static final double USER_LAT = 39.7505;
    private static final double USER_LNG = 39.4905;
    private static final StringBuilder report = new StringBuilder("# Canlı yerel model (Ollama) testi\n\n");

    @Autowired
    AssistantService assistant;

    @Autowired
    ChatModels models;

    @Autowired
    JdbcTemplate jdbc;

    @Test
    void localGemmaAnswersWithPrefetchedFacts() {
        assertThat(models.statuses()).extracting(ChatModels.Status::id).contains("ollama");
        assertThat(models.ollamaReady()).as("Ollama açık ve model indirilmiş olmalı").isTrue();

        jdbc.update("UPDATE city_state SET mode = 'NORMAL', message = NULL WHERE id = 1");
        List<String> problems = new ArrayList<>();
        ask(problems, "O1 Bilgi tabanı", "Deprem çantasına neler koymalıyım?", true);
        ask(problems, "O2 İhbar taslağı", "Sokağımızdaki lamba 3 gündür yanmıyor", true);
        ask(problems, "O3 Toplanma alanı", "En yakın toplanma alanı nerede?", false);
        ask(problems, "O4 Akışlı", "Bugün Kemah yoluna çıkılır mı?", true);
        assertThat(problems).as("Yedek cevaba düşen ya da Gemini'ye giden sorular").isEmpty();
    }

    private void ask(List<String> problems, String id, String question, boolean stream) {
        long start = System.currentTimeMillis();
        ChatRequest req = new ChatRequest(List.of(new ChatMessage("user", question)), USER_LAT, USER_LNG, "ollama");
        StringBuilder streamed = new StringBuilder();
        ChatResponse r = stream ? assistant.chatStream(req, streamed::append) : assistant.chat(req);
        long ms = System.currentTimeMillis() - start;
        report.append("## ").append(id).append(" (").append(stream ? "akışlı, " : "").append(ms).append(" ms, ")
                .append(r.provider()).append(r.fallback() ? ", YEDEK CEVAP" : "").append(")\n\n")
                .append("**Soru:** ").append(question).append("\n\n**Cevap:**\n\n").append(r.reply()).append("\n\n")
                .append("**Kaynaklar:** ").append(r.sources().stream().map(Source::title).collect(Collectors.joining(", ")))
                .append("\n\n**Butonlar:** ").append(r.actions().stream().map(a -> a.type() + " '" + a.label() + "' " + a.payload())
                        .collect(Collectors.joining(" | ")))
                .append("\n\n---\n\n");
        if (r.fallback() || !"ollama".equals(r.provider())) {
            problems.add(id);
        }
        if (id.startsWith("O2")) {
            assertThat(r.reply()).contains("Henüz ihbar gönderilmedi");
            assertThat(r.actions()).anySatisfy(action ->
                    assertThat(action.payload()).containsEntry("screen", "REPORT_FORM"));
        }
        if (id.startsWith("O4")) {
            assertThat(r.reply()).contains("doğrulanmış anlık yol durumum yok");
        }
    }

    @AfterAll
    static void writeReport() throws IOException {
        Path out = Path.of("target", "live-ollama-report.md");
        Files.createDirectories(out.getParent());
        Files.writeString(out, report.toString(), StandardCharsets.UTF_8);
    }
}
