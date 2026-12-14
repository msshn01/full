package com.bonanzasoft.sehir.assistant;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Action;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatMessage;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatRequest;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatResponse;
import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeBase;
import com.bonanzasoft.sehir.assistant.tools.CityDataTools;
import com.bonanzasoft.sehir.assistant.tools.KnowledgeTools;
import com.bonanzasoft.sehir.assistant.tools.NavigationTools;
import com.bonanzasoft.sehir.common.citymode.CityMode;
import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.common.citymode.CityModeService.CityStateDto;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.chat.client.ChatClient;
import org.springframework.ai.chat.messages.AssistantMessage;
import org.springframework.ai.chat.messages.Message;
import org.springframework.ai.chat.messages.UserMessage;
import org.springframework.ai.chat.model.ChatModel;
import org.springframework.ai.chat.prompt.ChatOptions;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.NestedExceptionUtils;
import org.springframework.stereotype.Service;

/**
 * Şehir asistanı. Moda göre system prompt seçer, Gemini'yi çağırır; LLM kapalıysa veya hata verirse
 * yedek cevap döner (kriz modunda sabit güvenlik rehberi — asistan asla boş dönmez).
 */
@Service
public class AssistantService {

    private static final Logger log = LoggerFactory.getLogger(AssistantService.class);

    /** LLM'e gönderilecek en fazla geçmiş mesaj sayısı (kota ve hız için). */
    static final int MAX_HISTORY = 10;

    private final ChatClient chatClient;
    private final CityModeService cityModeService;
    private final PromptLibrary prompts;
    private final AssistantDataRepository dataRepository;
    private final KnowledgeBase knowledgeBase;
    /** Ana model hata verirse (503 yoğunluk, 429 kota) sırayla denenecek modeller. */
    private final List<String> fallbackModels;
    /** Ayarlardaki ana model. Her istekte açıkça gönderilir: Spring AI araç kullanırken aksi halde kendi varsayılanına dönüyor. */
    private final String primaryModel;
    /**
     * Modelin kendi varsayılan ayarları (sağlayıcıya özel tip, ör. GoogleGenAiChatOptions).
     * Model değiştirirken bunun kopyası kullanılır: genel ChatOptions.builder() Gemini'de yok sayılıyor.
     */
    private final ChatOptions defaultOptions;

    public AssistantService(ObjectProvider<ChatModel> chatModel,
                            CityModeService cityModeService,
                            PromptLibrary prompts,
                            AssistantDataRepository dataRepository,
                            KnowledgeBase knowledgeBase,
                            @Value("${app.ai.fallback-models:}") List<String> fallbackModels) {
        // AI_CHAT=none iken ChatModel bean'i yoktur: asistan yedek modda çalışır.
        ChatModel model = chatModel.getIfAvailable();
        this.chatClient = model == null ? null : ChatClient.create(model);
        this.defaultOptions = model == null ? null : model.getDefaultOptions();
        this.primaryModel = defaultOptions == null ? null : defaultOptions.getModel();
        this.cityModeService = cityModeService;
        this.prompts = prompts;
        this.dataRepository = dataRepository;
        this.knowledgeBase = knowledgeBase;
        this.fallbackModels = fallbackModels.stream().map(String::strip).filter(m -> !m.isEmpty()).toList();
        if (chatClient == null) {
            log.warn("LLM kapalı (AI_CHAT=none veya GEMINI_API_KEY yok): asistan yedek cevaplarla çalışacak.");
        } else {
            log.info("LLM açık: ana model={}, yedekler={}", primaryModel, this.fallbackModels);
        }
    }

    public ChatResponse chat(ChatRequest request) {
        CityStateDto city = cityModeService.current();
        boolean crisis = city.mode() == CityMode.CRISIS;
        List<Action> actions = crisis ? crisisActions() : List.of();

        if (chatClient == null) {
            return fallback(crisis, actions, "Asistan şu an yapılandırılmamış.");
        }

        String system = prompts.system(crisis, request.lat(), request.lng(), city.message());
        List<Message> messages = toMessages(request.messages());

        // Önce ana model, sonra yedek modeller sırayla
        List<String> models = new ArrayList<>();
        models.add(primaryModel);
        fallbackModels.stream().filter(m -> !m.equals(primaryModel)).forEach(models::add);

        for (String model : models) {
            // Araç örnekleri deneme başına yeni: önerilen butonlar ve kaynaklar bu cevaba özel toplanır.
            NavigationTools navigation = new NavigationTools();
            CityDataTools cityData = new CityDataTools(dataRepository, cityModeService, request.lat(), request.lng());
            KnowledgeTools knowledge = new KnowledgeTools(knowledgeBase);
            try {
                ChatClient.ChatClientRequestSpec spec = chatClient.prompt()
                        .system(system)
                        .messages(messages)
                        .tools(cityData, knowledge, navigation);
                if (model != null && defaultOptions != null) {
                    // Varsayılan ayarların kopyası (sıcaklık vb. korunur), sadece model adı değişir.
                    ChatOptions.Builder<?> options = defaultOptions.mutate().model(model);
                    spec = spec.options(options);
                }
                org.springframework.ai.chat.model.ChatResponse response = spec.call().chatResponse();
                String reply = response == null || response.getResult() == null
                        ? null : response.getResult().getOutput().getText();
                if (reply == null || reply.isBlank()) {
                    log.warn("LLM boş cevap döndü (model: {})", model == null ? "ana" : model);
                    continue;
                }
                String usedModel = response.getMetadata() == null ? null : response.getMetadata().getModel();
                log.info("Asistan cevabı: model={}", usedModel != null ? usedModel : model);
                List<Source> sources = new ArrayList<>(cityData.sources());
                sources.addAll(knowledge.sources());
                return new ChatResponse(reply.strip(), sources,
                        mergeActions(navigation.actions(), actions), city.mode().name(), false);
            } catch (Exception e) {
                Throwable root = NestedExceptionUtils.getMostSpecificCause(e);
                log.warn("LLM çağrısı başarısız (model: {}): {}", model == null ? "ana" : model, root.toString());
            }
        }
        return fallback(crisis, actions, "Asistana şu an ulaşılamıyor.");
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
