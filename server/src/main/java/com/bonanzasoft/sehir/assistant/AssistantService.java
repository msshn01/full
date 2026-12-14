package com.bonanzasoft.sehir.assistant;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Action;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatMessage;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatRequest;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatResponse;
import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository;
import com.bonanzasoft.sehir.assistant.tools.CityDataTools;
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
import org.springframework.beans.factory.ObjectProvider;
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

    public AssistantService(ObjectProvider<ChatClient.Builder> chatClientBuilder,
                            CityModeService cityModeService,
                            PromptLibrary prompts,
                            AssistantDataRepository dataRepository) {
        // AI_CHAT=none iken ChatClient.Builder bean'i yoktur: asistan yedek modda çalışır.
        ChatClient.Builder builder = chatClientBuilder.getIfAvailable();
        this.chatClient = builder == null ? null : builder.build();
        this.cityModeService = cityModeService;
        this.prompts = prompts;
        this.dataRepository = dataRepository;
        if (chatClient == null) {
            log.warn("LLM kapalı (AI_CHAT=none veya GEMINI_API_KEY yok): asistan yedek cevaplarla çalışacak.");
        }
    }

    public ChatResponse chat(ChatRequest request) {
        CityStateDto city = cityModeService.current();
        boolean crisis = city.mode() == CityMode.CRISIS;
        List<Action> actions = crisis ? crisisActions() : List.of();

        if (chatClient == null) {
            return fallback(crisis, actions, "Asistan şu an yapılandırılmamış.");
        }

        try {
            String system = prompts.system(crisis, request.lat(), request.lng(), city.message());
            // Araç örnekleri istek başına yeni: önerilen butonlar bu isteğe özel toplanır.
            NavigationTools navigation = new NavigationTools();
            CityDataTools cityData = new CityDataTools(dataRepository, cityModeService, request.lat(), request.lng());
            String reply = chatClient.prompt()
                    .system(system)
                    .messages(toMessages(request.messages()))
                    .tools(cityData, navigation)
                    .call()
                    .content();
            if (reply == null || reply.isBlank()) {
                return fallback(crisis, actions, "Asistan boş cevap döndü.");
            }
            return new ChatResponse(reply.strip(), cityData.sources(), mergeActions(navigation.actions(), actions),
                    city.mode().name(), false);
        } catch (Exception e) {
            log.warn("LLM çağrısı başarısız: {}", e.toString());
            return fallback(crisis, actions, "Asistana şu an ulaşılamıyor.");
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
