package com.bonanzasoft.sehir.assistant.llm;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.ai.model.tool.ToolCallingManager;
import org.springframework.ai.ollama.OllamaChatModel;
import org.springframework.ai.ollama.api.OllamaApi;
import org.springframework.ai.ollama.api.OllamaChatOptions;
import org.springframework.ai.ollama.management.ModelManagementOptions;
import org.springframework.ai.ollama.management.PullModelStrategy;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * KullanÄ±cÄ±nÄ±n seÃ§ebileceÄŸi dil modelleri: Gemini (bulut) ve Ollama (yerel, KVKK).
 *
 * <p>Ana model Spring AI'Ä±n kendi ayarÄ±ndan gelir ({@code AI_CHAT}). Ana model Gemini iken
 * {@code OLLAMA_ENABLED=true} ise yerel model de elle kurulur; bÃ¶ylece ikisi aynÄ± anda aÃ§Ä±k olur ve
 * uygulama her istekte hangisini kullanacaÄŸÄ±nÄ± seÃ§er ({@code provider} alanÄ±).
 *
 * <p>SaÄŸlayÄ±cÄ± kimlikleri: {@code gemini}, {@code ollama}.
 */
@Component
public class ChatModels {

    public static final String GEMINI = "gemini";
    public static final String OLLAMA = "ollama";

    private static final Logger log = LoggerFactory.getLogger(ChatModels.class);
    private static final Duration PROBE_TIMEOUT = Duration.ofMillis(1500);
    private static final Duration PROBE_CACHE = Duration.ofSeconds(10);

    /** SeÃ§ilebilir bir model. {@code client} her istekte yeniden kullanÄ±lÄ±r. */
    public record Option(String id, String label, String model, boolean local, ChatClient client,
                         ChatOptions defaultOptions) {
    }

    /** Uygulamaya gÃ¶sterilen durum (GET /api/assistant/models). */
    public record Status(String id, String label, String model, boolean local, boolean available, String note) {
    }

    private final Map<String, Option> options = new LinkedHashMap<>();
    private final String defaultId;
    private final String ollamaBaseUrl;
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(PROBE_TIMEOUT).build();

    private volatile long probedAt;
    private volatile String ollamaNote;

    public ChatModels(ObjectProvider<ChatModel> primary,
                      ObjectProvider<ToolCallingManager> toolCallingManager,
                      @Value("${spring.ai.model.chat:none}") String primaryProvider,
                      @Value("${app.ai.ollama.enabled:false}") boolean ollamaEnabled,
                      @Value("${spring.ai.ollama.base-url:http://localhost:11434}") String ollamaBaseUrl,
                      @Value("${spring.ai.ollama.chat.model:qwen2.5:3b}") String ollamaModel,
                      @Value("${app.ai.ollama.keep-alive:30m}") String keepAlive,
                      @Value("${app.ai.default-provider:}") String defaultProvider) {
        this.ollamaBaseUrl = ollamaBaseUrl.replaceAll("/+$", "");

        ChatModel main = primary.getIfAvailable();
        if (main != null) {
            String id = "ollama".equals(primaryProvider) ? OLLAMA : GEMINI;
            add(id, main);
        }
        if (ollamaEnabled && !options.containsKey(OLLAMA)) {
            try {
                OllamaChatModel.Builder builder = OllamaChatModel.builder()
                        .ollamaApi(OllamaApi.builder().baseUrl(this.ollamaBaseUrl).build())
                        .options(OllamaChatOptions.builder()
                                .model(ollamaModel)
                                .temperature(0.3)
                                .keepAlive(keepAlive)
                                .build())
                        // Model indirmek aÃ§Ä±lÄ±ÅŸÄ± kilitlemesin: elle "ollama pull"
                        .modelManagementOptions(ModelManagementOptions.builder()
                                .pullModelStrategy(PullModelStrategy.NEVER).build());
                ToolCallingManager tcm = toolCallingManager.getIfAvailable();
                if (tcm != null) {
                    builder.toolCallingManager(tcm);
                }
                add(OLLAMA, builder.build());
            } catch (RuntimeException e) {
                log.warn("Yerel model (Ollama) kurulamadÄ±: {}", e.toString());
            }
        }

        String wanted = defaultProvider == null ? "" : defaultProvider.strip().toLowerCase(Locale.ROOT);
        this.defaultId = options.containsKey(wanted) ? wanted
                : options.keySet().stream().findFirst().orElse(null);
        log.info("SeÃ§ilebilir modeller: {} (varsayÄ±lan: {})",
                options.values().stream().map(o -> o.id() + "=" + o.model()).toList(), defaultId);
    }

    private void add(String id, ChatModel model) {
        ChatOptions defaults = model.getDefaultOptions();
        String name = defaults == null ? null : defaults.getModel();
        String label = OLLAMA.equals(id) ? "Yerel model" : "Gemini";
        options.put(id, new Option(id, label, name, OLLAMA.equals(id), ChatClient.create(model), defaults));
    }

    public boolean isEmpty() {
        return options.isEmpty();
    }

    public String defaultId() {
        return defaultId;
    }

    /** SeÃ§ilen saÄŸlayÄ±cÄ±; bilinmiyor veya boÅŸsa varsayÄ±lan. HiÃ§ model yoksa boÅŸ. */
    public Optional<Option> resolve(String requested) {
        if (requested != null) {
            Option o = options.get(requested.strip().toLowerCase(Locale.ROOT));
            if (o != null) {
                return Optional.of(o);
            }
        }
        return Optional.ofNullable(defaultId == null ? null : options.get(defaultId));
    }

    public Optional<Option> get(String id) {
        return Optional.ofNullable(options.get(id));
    }

    /** Yerel model ÅŸu an cevap verebilir mi (Ollama aÃ§Ä±k ve model indirilmiÅŸ)? 10 sn Ã¶nbellekli. */
    public boolean ollamaReady() {
        return options.containsKey(OLLAMA) && ollamaNote() == null;
    }

    public List<Status> statuses() {
        List<Status> list = new ArrayList<>();
        for (Option o : options.values()) {
            String note = o.local() ? ollamaNote() : null;
            list.add(new Status(o.id(), o.label(), o.model(), o.local(), note == null, note));
        }
        return list;
    }

    /** null: hazÄ±r. Aksi halde kullanÄ±cÄ±ya gÃ¶sterilecek kÄ±sa neden. */
    private String ollamaNote() {
        Option o = options.get(OLLAMA);
        if (o == null) {
            return "Yerel model kapalÄ±";
        }
        long now = System.currentTimeMillis();
        if (now - probedAt < PROBE_CACHE.toMillis()) {
            return ollamaNote;
        }
        String note;
        try {
            HttpResponse<String> r = http.send(HttpRequest.newBuilder(URI.create(ollamaBaseUrl + "/api/tags"))
                    .timeout(PROBE_TIMEOUT).GET().build(), HttpResponse.BodyHandlers.ofString());
            if (r.statusCode() != 200) {
                note = "Ollama cevap vermiyor";
            } else if (!hasModel(r.body(), o.model())) {
                note = "Model indirilmemiÅŸ (ollama pull " + o.model() + ")";
            } else {
                note = null;
            }
        } catch (Exception e) {
            note = "Ollama Ã§alÄ±ÅŸmÄ±yor";
        }
        ollamaNote = note;
        probedAt = now;
        return note;
    }

    /** /api/tags cevabÄ±nda model adÄ± var mÄ±? "qwen2.5:3b" ile "qwen2.5" (= ":latest") ikisi de tanÄ±nÄ±r. */
    public static boolean hasModel(String tagsJson, String model) {
        if (model == null || tagsJson == null) {
            return false;
        }
        String full = model.contains(":") ? model : model + ":latest";
        return tagsJson.contains("\"" + full + "\"");
    }
}
