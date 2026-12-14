package com.bonanzasoft.sehir.assistant.llm;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.NestedExceptionUtils;
import org.springframework.stereotype.Component;

/**
 * Araçsız, tek seferlik LLM metin üretimi (Günaydın brifingi, yedek ihbar sınıflandırma).
 * Sunucunun varsayılan modeli kullanılır; Gemini hata verirse (503, 429) yedek Gemini modelleri, sonra yerel model denenir.
 * LLM kapalıysa veya hepsi hata verirse boş döner: çağıran kural tabanlı yedeğe geçer, asla patlamaz.
 */
@Component
public class LlmText {

    private static final Logger log = LoggerFactory.getLogger(LlmText.class);

    private final ChatModels models;
    private final List<String> fallbackModels;

    public LlmText(ChatModels models, @Value("${app.ai.fallback-models:}") List<String> fallbackModels) {
        this.models = models;
        this.fallbackModels = fallbackModels.stream().map(String::strip).filter(m -> !m.isEmpty()).toList();
    }

    public boolean available() {
        return !models.isEmpty();
    }

    /** Varsayılan model, (Gemini ise) yedek Gemini modelleri, sonra hazırsa yerel model. */
    private List<Map.Entry<ChatModels.Option, String>> attempts() {
        List<Map.Entry<ChatModels.Option, String>> list = new ArrayList<>();
        models.resolve(null).ifPresent(main -> {
            list.add(Map.entry(main, String.valueOf(main.model())));
            if (ChatModels.GEMINI.equals(main.id())) {
                fallbackModels.stream().filter(m -> !m.equals(main.model())).forEach(m -> list.add(Map.entry(main, m)));
                models.get(ChatModels.OLLAMA).filter(o -> models.ollamaReady())
                        .ifPresent(o -> list.add(Map.entry(o, String.valueOf(o.model()))));
            }
        });
        return list;
    }

    /** @return modelin cevabı; LLM kapalıysa veya tüm modeller hata verdiyse boş */
    public Optional<String> generate(String system, String user) {
        for (Map.Entry<ChatModels.Option, String> attempt : attempts()) {
            ChatModels.Option option = attempt.getKey();
            String model = attempt.getValue();
            try {
                ChatClient.ChatClientRequestSpec spec = option.client().prompt().system(system).user(user);
                if (option.defaultOptions() != null && option.model() != null) {
                    // Sağlayıcıya özel varsayılan ayarların kopyası; sadece model adı değişir.
                    spec = spec.options(option.defaultOptions().mutate().model(model));
                }
                String text = spec.call().content();
                if (text != null && !text.isBlank()) {
                    return Optional.of(text.strip());
                }
                log.warn("LLM boş cevap döndü (model: {})", model);
            } catch (Exception e) {
                log.warn("LLM çağrısı başarısız (model: {}): {}", model,
                        NestedExceptionUtils.getMostSpecificCause(e).toString());
            }
        }
        return Optional.empty();
    }
}
