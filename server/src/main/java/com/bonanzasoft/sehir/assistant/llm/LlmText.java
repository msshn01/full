package com.bonanzasoft.sehir.assistant.llm;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.NestedExceptionUtils;
import org.springframework.stereotype.Component;

/**
 * Araçsız, tek seferlik LLM metin üretimi (Günaydın brifingi, yedek ihbar sınıflandırma).
 * Ana model hata verirse (503 yoğunluk, 429 kota) yedek modeller sırayla denenir.
 * LLM kapalıysa veya hepsi hata verirse boş döner: çağıran kural tabanlı yedeğe geçer, asla patlamaz.
 */
@Component
public class LlmText {

    private static final Logger log = LoggerFactory.getLogger(LlmText.class);

    private final ChatClient chatClient;
    private final ChatOptions defaultOptions;
    private final List<String> models = new ArrayList<>();

    public LlmText(ObjectProvider<ChatModel> chatModel,
                   @Value("${app.ai.fallback-models:}") List<String> fallbackModels,
                   @Value("${spring.ai.model.chat:none}") String provider) {
        ChatModel model = chatModel.getIfAvailable();
        this.chatClient = model == null ? null : ChatClient.create(model);
        this.defaultOptions = model == null ? null : model.getDefaultOptions();
        String primary = defaultOptions == null ? null : defaultOptions.getModel();
        models.add(primary);
        if (!"google-genai".equals(provider)) {
            return; // yedek model adları Gemini'ye ait; yerel modelde kullanılmaz
        }
        fallbackModels.stream().map(String::strip).filter(m -> !m.isEmpty() && !m.equals(primary)).forEach(models::add);
    }

    public boolean available() {
        return chatClient != null;
    }

    /** @return modelin cevabı; LLM kapalıysa veya tüm modeller hata verdiyse boş */
    public Optional<String> generate(String system, String user) {
        if (chatClient == null) {
            return Optional.empty();
        }
        for (String model : models) {
            try {
                ChatClient.ChatClientRequestSpec spec = chatClient.prompt().system(system).user(user);
                if (model != null && defaultOptions != null) {
                    // Sağlayıcıya özel varsayılan ayarların kopyası; sadece model adı değişir.
                    spec = spec.options(defaultOptions.mutate().model(model));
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
