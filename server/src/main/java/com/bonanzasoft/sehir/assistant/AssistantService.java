package com.bonanzasoft.sehir.assistant;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Action;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatMessage;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatRequest;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatResponse;
import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeBase;
import com.bonanzasoft.sehir.assistant.llm.ChatModels;
import com.bonanzasoft.sehir.assistant.tools.CityDataTools;
import com.bonanzasoft.sehir.assistant.tools.KnowledgeTools;
import com.bonanzasoft.sehir.assistant.tools.NavigationTools;
import com.bonanzasoft.sehir.assistant.tools.RoadTools;
import com.bonanzasoft.sehir.panel.twin.TwinService;
import com.bonanzasoft.sehir.common.citymode.CityMode;
import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.common.citymode.CityModeService.CityStateDto;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.NestedExceptionUtils;
import org.springframework.stereotype.Service;

/**
 * Şehir asistanı. Moda göre system prompt seçer, kullanıcının seçtiği modeli (Gemini / yerel Ollama) çağırır; LLM kapalıysa veya hata verirse
 * yedek cevap döner (kriz modunda sabit güvenlik rehberi — asistan asla boş dönmez).
 */
@Service
public class AssistantService {

    private static final Logger log = LoggerFactory.getLogger(AssistantService.class);
    /** Akışlı cevabın tamamı için üst sınır (araç çağrıları dahil). */
    static final Duration STREAM_TIMEOUT = Duration.ofSeconds(60);
    /** Yerel model işlemcide (CPU) çalışır, araç çağrısı + cevap daha uzun sürer. */
    static final Duration LOCAL_STREAM_TIMEOUT = Duration.ofSeconds(120);

    /** LLM'e gönderilecek en fazla geçmiş mesaj sayısı (kota ve hız için). */
    static final int MAX_HISTORY = 10;

    private final ChatModels models;
    private final CityModeService cityModeService;
    private final PromptLibrary prompts;
    private final AssistantDataRepository dataRepository;
    private final KnowledgeBase knowledgeBase;
    private final TwinService twinService;
    /** Gemini hata verirse (503 yoğunluk, 429 kota) sırayla denenecek Gemini modelleri. */
    private final List<String> fallbackModels;

    /** Tek bir deneme: hangi sağlayıcı, hangi model adı. */
    record Attempt(ChatModels.Option option, String model) {
    }

    public AssistantService(ChatModels models,
                            CityModeService cityModeService,
                            PromptLibrary prompts,
                            AssistantDataRepository dataRepository,
                            KnowledgeBase knowledgeBase,
                            TwinService twinService,
                            @Value("${app.ai.fallback-models:}") List<String> fallbackModels) {
        this.models = models;
        this.cityModeService = cityModeService;
        this.prompts = prompts;
        this.dataRepository = dataRepository;
        this.knowledgeBase = knowledgeBase;
        this.twinService = twinService;
        this.fallbackModels = fallbackModels.stream().map(String::strip).filter(m -> !m.isEmpty()).toList();
        if (models.isEmpty()) {
            log.warn("LLM kapalı (AI_CHAT=none ve OLLAMA_ENABLED=false): asistan yedek cevaplarla çalışacak.");
        }
    }

    /**
     * Deneme sırası. Seçilen sağlayıcı önce:
     * <ul>
     *   <li>Gemini: ana model, yedek Gemini modelleri, sonra (hazırsa) yerel model. Demo çökmez.</li>
     *   <li>Ollama: yalnızca yerel model. Kullanıcı veriyi dışarı çıkarmamayı seçti; Gemini'ye düşülmez (KVKK).</li>
     * </ul>
     */
    List<Attempt> attempts(String requested) {
        List<Attempt> list = new ArrayList<>();
        ChatModels.Option chosen = models.resolve(requested).orElse(null);
        if (chosen == null) {
            return list;
        }
        list.add(new Attempt(chosen, chosen.model()));
        if (ChatModels.GEMINI.equals(chosen.id())) {
            fallbackModels.stream().filter(m -> !m.equals(chosen.model()))
                    .forEach(m -> list.add(new Attempt(chosen, m)));
            models.get(ChatModels.OLLAMA).filter(o -> models.ollamaReady())
                    .ifPresent(o -> list.add(new Attempt(o, o.model())));
        }
        return list;
    }

    public ChatResponse chat(ChatRequest request) {
        return answer(request, null);
    }

    /**
     * Akışlı cevap: metin parçaları geldikçe {@code onDelta}'ya verilir; dönüş değeri tam cevaptır
     * (kaynaklar ve butonlar ancak cevap bitince belli olur). Hata durumları {@link #chat} ile aynıdır.
     * Bir model cevaba başlamadan hata verirse sıradaki modele geçilir; cevap yarıda kesilirse eldeki kısım döner.
     */
    public ChatResponse chatStream(ChatRequest request, Consumer<String> onDelta) {
        return answer(request, onDelta);
    }

    private ChatResponse answer(ChatRequest request, Consumer<String> onDelta) {
        CityStateDto city = cityModeService.current();
        boolean crisis = city.mode() == CityMode.CRISIS;
        List<Action> actions = crisis ? crisisActions() : List.of();

        List<Attempt> attempts = attempts(request.provider());
        if (attempts.isEmpty()) {
            return fallback(crisis, actions, "Asistan şu an yapılandırılmamış.");
        }

        String system = prompts.system(crisis, request.lat(), request.lng(), city.message());
        List<Message> messages = toMessages(request.messages());

        for (Attempt attempt : attempts) {
            String model = attempt.model();
            ChatModels.Option option = attempt.option();
            // Araç örnekleri deneme başına yeni: önerilen butonlar ve kaynaklar bu cevaba özel toplanır.
            NavigationTools navigation = new NavigationTools();
            CityDataTools cityData = new CityDataTools(dataRepository, cityModeService, request.lat(), request.lng());
            KnowledgeTools knowledge = new KnowledgeTools(knowledgeBase);
            RoadTools roads = new RoadTools(twinService);
            try {
                ChatClient.ChatClientRequestSpec spec = option.client().prompt()
                        .system(system)
                        .messages(messages)
                        .tools(cityData, knowledge, navigation, roads);
                if (model != null && option.defaultOptions() != null) {
                    // Varsayılan ayarların kopyası (sıcaklık vb. korunur), sadece model adı değişir.
                    ChatOptions.Builder<?> options = option.defaultOptions().mutate().model(model);
                    spec = spec.options(options);
                }
                String reply;
                if (onDelta == null) {
                    org.springframework.ai.chat.model.ChatResponse response = spec.call().chatResponse();
                    reply = response == null || response.getResult() == null
                            ? null : response.getResult().getOutput().getText();
                    String usedModel = response == null || response.getMetadata() == null
                            ? null : response.getMetadata().getModel();
                    log.info("Asistan cevabı: sağlayıcı={}, model={}", option.id(), usedModel != null ? usedModel : model);
                } else {
                    reply = streamReply(spec, model, onDelta, option.local() ? LOCAL_STREAM_TIMEOUT : STREAM_TIMEOUT);
                }
                if (reply == null || reply.isBlank()) {
                    log.warn("LLM boş cevap döndü ({}: {})", option.id(), model);
                    continue;
                }
                List<Source> sources = new ArrayList<>(cityData.sources());
                sources.addAll(knowledge.sources());
                sources.addAll(roads.sources());
                return new ChatResponse(reply.strip(), sources,
                        mergeActions(navigation.actions(), actions), city.mode().name(), false, option.id());
            } catch (Exception e) {
                Throwable root = NestedExceptionUtils.getMostSpecificCause(e);
                log.warn("LLM çağrısı başarısız ({}: {}): {}", option.id(), model, root.toString());
            }
        }
        return fallback(crisis, actions, "Asistana şu an ulaşılamıyor.");
    }

    /**
     * Cevabı parça parça alır. İlk parçadan önceki hata çağırana fırlatılır (yedek modele geçilsin diye);
     * cevap başladıktan sonraki hatada eldeki metin kısa bir notla döner: kullanıcının gördüğü metin geri alınamaz.
     */
    private String streamReply(ChatClient.ChatClientRequestSpec spec, String model, Consumer<String> onDelta,
                               Duration timeout) {
        StringBuilder reply = new StringBuilder();
        try {
            spec.stream().content()
                    .filter(chunk -> chunk != null && !chunk.isEmpty())
                    .doOnNext(chunk -> {
                        reply.append(chunk);
                        onDelta.accept(chunk);
                    })
                    .blockLast(timeout);
            log.info("Asistan cevabı (akışlı): model={}", model);
            return reply.toString();
        } catch (RuntimeException e) {
            if (reply.isEmpty()) {
                throw e;
            }
            log.warn("Akışlı cevap yarıda kesildi (model: {}): {}", model,
                    NestedExceptionUtils.getMostSpecificCause(e).toString());
            String note = "\n\n(Cevap yarıda kesildi. Lütfen tekrar sorun.)";
            onDelta.accept(note);
            return reply.append(note).toString();
        }
    }

    private ChatResponse fallback(boolean crisis, List<Action> actions, String reason) {
        String reply = crisis
                ? prompts.crisisFallback()
                : reason + " Lütfen biraz sonra tekrar deneyin. Acil durumlarda 112'yi, belediye için Alo 153'ü arayabilirsiniz.";
        return new ChatResponse(reply, List.of(), actions, crisis ? CityMode.CRISIS.name() : CityMode.NORMAL.name(), true);
    }

    /** Kriz modunda her cevabın altında gösterilecek sabit butonlar. */
    static List<Action> crisisActions() {
        return List.of(
                new Action("CALL", "112'yi ara", Map.of("number", "112")),
                new Action("NAVIGATE", "En yakın toplanma alanı", Map.of("screen", "ASSEMBLY_POINTS")));
    }

    /** LLM'in önerdiği butonlar önce, sabit butonlar sonra; aynı hedefe giden tekrarlar atılır. */
    static List<Action> mergeActions(List<Action> suggested, List<Action> fixed) {
        List<Action> merged = new ArrayList<>(suggested);
        for (Action a : fixed) {
            boolean duplicate = merged.stream().anyMatch(m ->
                    m.type().equals(a.type()) && m.payload().equals(a.payload()));
            if (!duplicate) {
                merged.add(a);
            }
        }
        return merged;
    }

    /** Son MAX_HISTORY mesajı Spring AI mesajlarına çevirir. Geçmiş "assistant" ile başlayamaz. */
    static List<Message> toMessages(List<ChatMessage> history) {
        List<ChatMessage> recent = history.subList(Math.max(0, history.size() - MAX_HISTORY), history.size());
        List<Message> messages = new ArrayList<>();
        for (ChatMessage m : recent) {
            if (messages.isEmpty() && "assistant".equals(m.role())) {
                continue;
            }
            messages.add("assistant".equals(m.role()) ? new AssistantMessage(m.content()) : new UserMessage(m.content()));
        }
        return messages;
    }
}
