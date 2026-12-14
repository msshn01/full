package com.bonanzasoft.sehir;

import static org.assertj.core.api.Assertions.assertThat;

import com.bonanzasoft.sehir.assistant.AssistantService;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatMessage;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatRequest;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.test.context.jdbc.SqlConfig;

/**
 * Gemini anahtarı OLMADAN ve yapay zekâ kapalıyken sunucu açılmalı ve asistan yedek cevap vermeli.
 * (Ekipte anahtarı olmayan herkes sunucuyu çalıştırabilsin.)
 */
@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:noai;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.sql.init.mode=never",
        "GEMINI_API_KEY=",
        "spring.ai.google.genai.api-key=unset",
        "spring.ai.google.genai.embedding.api-key=unset",
        "spring.ai.model.chat=none",
        "spring.ai.model.embedding=none",
        "spring.ai.vectorstore.type=none"
})
@Sql(scripts = "/live-test-data.sql", config = @SqlConfig(encoding = "UTF-8"),
        executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class ContextStartsWithoutAiTest {

    @Autowired
    AssistantService assistant;

    @Test
    void startsAndFallsBack() {
        var response = assistant.chat(new ChatRequest(List.of(new ChatMessage("user", "Merhaba")), null, null));
        assertThat(response.fallback()).isTrue();
        assertThat(response.reply()).contains("112");
    }
}
