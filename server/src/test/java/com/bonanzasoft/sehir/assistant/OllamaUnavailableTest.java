package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatMessage;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatRequest;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatResponse;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.test.context.jdbc.SqlConfig;

/**
 * Yerel model seçili (AI_CHAT=ollama) ama Ollama çalışmıyorsa: sunucu açılır, asistan çökmez, yedek cevap döner.
 */
@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:ollama;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.sql.init.mode=never",
        "spring.ai.model.chat=ollama",
        "spring.ai.model.embedding=none",
        "spring.ai.vectorstore.type=none",
        "spring.ai.ollama.base-url=http://127.0.0.1:9",
        "spring.ai.retry.max-attempts=1"
})
@Sql(scripts = "/live-test-data.sql", config = @SqlConfig(encoding = "UTF-8"),
        executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class OllamaUnavailableTest {

    @Autowired
    AssistantService assistant;

    @Test
    void assistantFallsBackWhenLocalModelIsDown() {
        ChatResponse r = assistant.chat(new ChatRequest(List.of(new ChatMessage("user", "Merhaba")), null, null));

        assertThat(r.fallback()).isTrue();
        assertThat(r.reply()).contains("112");
    }
}
