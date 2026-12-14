package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.assistant.llm.ChatModels;
import com.bonanzasoft.sehir.assistant.llm.ChatModels.Option;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.Test;

/** Kullanıcının model seçimi: hangi sırayla denenir, yerel model seçilince veri dışarı çıkmaz. */
class ModelChoiceTest {

    private final Option gemini = new Option("gemini", "Gemini", "gemini-3.5-flash-lite", false, null, null);
    private final Option ollama = new Option("ollama", "Yerel model", "qwen2.5:3b", true, null, null);
    private final ChatModels models = mock(ChatModels.class);

    private AssistantService service() {
        when(models.get("gemini")).thenReturn(Optional.of(gemini));
        when(models.get("ollama")).thenReturn(Optional.of(ollama));
        return new AssistantService(models, null, null, null, null, null, List.of("gemini-3-flash-preview"));
    }

    private static List<String> names(List<AssistantService.Attempt> attempts) {
        return attempts.stream().map(a -> a.option().id() + ":" + a.model()).toList();
    }

    @Test
    void geminiFallsBackToOtherGeminiModelsThenLocal() {
        when(models.resolve("gemini")).thenReturn(Optional.of(gemini));
        when(models.ollamaReady()).thenReturn(true);

        assertThat(names(service().attempts("gemini"))).containsExactly(
                "gemini:gemini-3.5-flash-lite", "gemini:gemini-3-flash-preview", "ollama:qwen2.5:3b");
    }

    @Test
    void localChoiceNeverFallsBackToCloud() {
        when(models.resolve("ollama")).thenReturn(Optional.of(ollama));

        assertThat(names(service().attempts("ollama"))).containsExactly("ollama:qwen2.5:3b");
    }

    @Test
    void localModelSkippedWhenNotRunning() {
        when(models.resolve(null)).thenReturn(Optional.of(gemini));
        when(models.ollamaReady()).thenReturn(false);

        assertThat(names(service().attempts(null))).containsExactly(
                "gemini:gemini-3.5-flash-lite", "gemini:gemini-3-flash-preview");
    }

    @Test
    void recognisesPulledModelNames() {
        String tags = "{\"models\":[{\"name\":\"qwen2.5:3b\"},{\"name\":\"llama3.2:latest\"}]}";
        assertThat(ChatModels.hasModel(tags, "qwen2.5:3b")).isTrue();
        assertThat(ChatModels.hasModel(tags, "llama3.2")).isTrue();
        assertThat(ChatModels.hasModel(tags, "qwen2.5:7b")).isFalse();
    }
}
