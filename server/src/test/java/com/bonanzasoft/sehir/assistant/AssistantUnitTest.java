package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatMessage;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.UserMessage;

/** Veritabanı ve Gemini gerektirmeyen birim testleri. Çalıştır: .\mvnw test */
class AssistantUnitTest {

    private final PromptLibrary prompts = new PromptLibrary();

    @Test
    void historyIsTrimmedAndCannotStartWithAssistant() {
        List<ChatMessage> history = new ArrayList<>();
        for (int i = 0; i < 15; i++) {
            history.add(new ChatMessage(i % 2 == 0 ? "user" : "assistant", "mesaj " + i));
        }
        List<Message> messages = AssistantService.toMessages(history);

        // Son 10 mesaj: 5..14 → 5 "assistant" olduğu için atlanır → 9 mesaj, ilki kullanıcı
        assertThat(messages).hasSize(9);
        assertThat(messages.get(0)).isInstanceOf(UserMessage.class);
        assertThat(messages.get(1)).isInstanceOf(AssistantMessage.class);
        assertThat(messages.get(8).getText()).isEqualTo("mesaj 14");
    }

    @Test
    void promptPlaceholdersAreFilled() {
        String normal = prompts.system(false, 39.75, 39.49, null);
        String crisis = prompts.system(true, null, null, "Deprem! Toplanma alanlarına gidin.");

        assertThat(normal).doesNotContain("%").contains("enlem 39.75000").contains("NORMAL");
        assertThat(crisis).doesNotContain("%").contains("KRİZ MODUNDASIN")
                .contains("bilinmiyor").contains("Deprem! Toplanma alanlarına gidin.");
        assertThat(prompts.crisisFallback()).contains("112");
    }
}
