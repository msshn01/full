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
import java.util.Locale;
import java.util.Map;
import java.util.function.Consumer;
import java.util.function.Supplier;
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
                String question = lastQuestion(request.messages());
                if (option.local()) {
                    String safeReply = safeLocalReply(question, navigation);
                    if (safeReply != null) {
                        if (onDelta != null) {
                            onDelta.accept(safeReply);
                        }
                        return new ChatResponse(safeReply, List.of(),
                                mergeActions(navigation.actions(), actions), city.mode().name(), false, option.id());
                    }
                }
                // Gemma 3'ün Ollama sürümü native tool çağrısı kabul etmiyor (HTTP 400).
                // Aynı salt okunur araçlardan ilgili bilgileri önceden alıp isteme ekle.
                String prompt = option.local()
                        ? localPrompt(crisis, city.message(),
                                localFacts(question, crisis, cityData, knowledge, roads, navigation))
                        : system;
                ChatClient.ChatClientRequestSpec spec = option.client().prompt()
                        .system(prompt)
                        .messages(messages);
                if (!option.local()) {
                    spec = spec.tools(cityData, knowledge, navigation, roads);
                }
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

    private static String lastQuestion(List<ChatMessage> history) {
        for (int i = history.size() - 1; i >= 0; i--) {
            if ("user".equals(history.get(i).role())) {
                return history.get(i).content();
            }
        }
        return "";
    }

    /** Yanlış ihbar ve doğrulanmamış anlık yol bilgisi özellikle tehlikeli: bu cevaplar sabit. */
    private static String safeLocalReply(String question, NavigationTools navigation) {
        String q = normalize(question);
        if (containsAny(q, "kemah", "sakaltutan", "kizildag")
                && containsAny(q, "yol", "cikilir", "acik", "kapali", "ulasim")) {
            return "Bu güzergâh için doğrulanmış anlık yol durumum yok. Yola çıkmadan önce KGM'nin güncel yol durumu "
                    + "bilgisini ve resmi uyarıları kontrol edin. Acil tehlikede 112'yi arayın.";
        }
        if (containsAny(q, "lamba", "aydinlatma")
                && containsAny(q, "yanmiyor", "bozuk", "patladi", "ariza")) {
            navigation.prepareReportDraft("ARIZA", "AYDINLATMA", question);
            return "Aydınlatma arızası için ihbar formunu açıp konumu paylaşabilirsiniz. Henüz ihbar gönderilmedi.";
        }
        return null;
    }

    private static String normalize(String value) {
        return value.toLowerCase(Locale.forLanguageTag("tr"))
                .replace('ı', 'i').replace('ş', 's').replace('ğ', 'g').replace('ü', 'u')
                .replace('ö', 'o').replace('ç', 'c');
    }

    private static String localPrompt(boolean crisis, String cityMessage, String facts) {
        return "Sen Erzincan şehir asistanısın. Kısa ve açık Türkçe yanıt ver. "
                + "Güncel şehir bilgisini yalnızca aşağıdaki yerel verilerden al; veri yoksa uydurma. "
                + "Hayati tehlikede önce 112'yi öner. Kullanıcı adına ihbar gönderme veya başvuru yaptığını söyleme. "
                + "Araç, fonksiyon ve buton adlarını yanıtında yazma; ekrandaki butonlar ayrıca gösterilir. "
                + "Şehir içi yol verisinden şehirlerarası yolun anlık durumunu çıkarma. "
                + "Mod: " + (crisis ? "KRİZ. Kısa, sakin ve adım adım konuş; önce en yakın toplanma alanını söyle"
                        : "NORMAL") + ". "
                + (cityMessage == null ? "" : "Yetkili mesajı: " + cityMessage + ". ")
                + facts;
    }

    private static String localFacts(String question, boolean crisis, CityDataTools cityData,
                                     KnowledgeTools knowledge, RoadTools roads, NavigationTools navigation) {
        String q = normalize(question);
        StringBuilder facts = new StringBuilder("\n\nGüncel yerel veriler (yalnızca aşağıdakileri canlı bilgi say; "
                + "olmayan veriyi uydurma):\n");
        if (containsAny(q, "sehir durumu", "kriz modu", "afet modu")) {
            appendFact(facts, "Şehir durumu", () -> {
                var status = cityData.getCityStatus();
                return status.mode() + (status.message() == null ? "" : "; yetkili mesajı: " + status.message());
            });
        }
        appendFact(facts, "Bilgi tabanı", () -> knowledge.searchKnowledge(question, 2).stream()
                .map(hit -> hit.document() + " / " + hit.section() + ": " + hit.text()).toList());
        // Kriz modunda en yakın toplanma alanı her cevapta verilir (CLAUDE.md: kriz rehberi önce onu söyler).
        if (crisis || containsAny(q, "toplanma", "guvenli alan")) {
            appendFact(facts, "Toplanma alanları", () -> cityData.getNearestAssemblyPoints().stream()
                    .map(point -> point.name() + " (" + point.neighborhood() + ", "
                            + point.distanceKm() + " km, kapasite " + point.capacity() + ")").toList());
            navigation.suggestScreen("ASSEMBLY_POINTS", null, null, "Toplanma alanlarını gör");
        }
        if (containsAny(q, "duyuru", "kesinti", "elektrik", "sular")) {
            appendFact(facts, "Duyurular", cityData::getAnnouncements);
        }
        if (containsAny(q, "ihbar", "ariza", "sikayet", "mahalle")) {
            appendFact(facts, "Son ihbarlar", () -> cityData.getRecentReports(null, null, true));
        }
        if (containsAny(q, "kemah", "sakaltutan", "kizildag")) {
            facts.append("Şehirlerarası güzergâh için canlı yol verisi yok; açık, kapalı veya buzlu diye kesin söyleme.\n");
        } else if (containsAny(q, "yol", "trafik", "buz", "karli", "cadde", "sokak")) {
            appendFact(facts, "Yol durumu", () -> roads.getRoadConditions(null));
        }
        if (containsAny(q, "lamba") && containsAny(q, "yanmiyor", "bozuk", "patladi")) {
            navigation.prepareReportDraft("ARIZA", "AYDINLATMA", question);
        }
        if (containsAny(q, "bildirmek istiyorum", "ihbar etmek istiyorum", "sikayet etmek istiyorum")) {
            navigation.prepareReportDraft("IHBAR", "DIGER", question);
        }
        return facts.toString();
    }

    private static boolean containsAny(String text, String... terms) {
        for (String term : terms) {
            if (text.contains(term)) {
                return true;
            }
        }
        return false;
    }

    private static void appendFact(StringBuilder facts, String title, Supplier<?> source) {
        try {
            String value = String.valueOf(source.get());
            if (!value.equals("null") && !value.equals("[]")) {
                facts.append(title).append(": ").append(value, 0, Math.min(value.length(), 700)).append('\n');
            }
        } catch (RuntimeException e) {
            log.debug("Yerel veri alınamadı ({}): {}", title, e.toString());
        }
    }
}
