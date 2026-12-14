package com.bonanzasoft.sehir.assistant;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatRequest;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatResponse;
import com.bonanzasoft.sehir.assistant.llm.ChatModels;
import jakarta.annotation.PreDestroy;
import jakarta.validation.Valid;
import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.RejectedExecutionException;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

@RestController
@RequestMapping("/api/assistant")
public class AssistantController {

    private static final Logger log = LoggerFactory.getLogger(AssistantController.class);
    /** Akış en fazla bu kadar açık kalır (yerel modelde 120 sn + araç payı). */
    static final long SSE_TIMEOUT_MS = 180_000;

    private final AssistantService service;
    private final ChatModels models;
    private final ExecutorService streams = Executors.newFixedThreadPool(8, r -> {
        Thread t = new Thread(r, "assistant-stream-" + COUNTER.incrementAndGet());
        t.setDaemon(true);
        return t;
    });
    private static final AtomicInteger COUNTER = new AtomicInteger();

    public AssistantController(AssistantService service, ChatModels models) {
        this.service = service;
        this.models = models;
    }

    /**
     * Uygulamanın model seçicisi için: { defaultProvider, providers: [{id, label, model, local, available, note}] }.
     * available=false ise uygulama seçeneği soluk gösterir; note nedenini söyler (ör. "Ollama çalışmıyor").
     */
    @GetMapping("/models")
    public Map<String, Object> models() {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("defaultProvider", models.defaultId());
        body.put("providers", models.statuses());
        return body;
    }

    /** { messages: [{role, content}], lat?, lng?, provider? } → { reply, sources[], actions[], mode, fallback, provider } */
    @PostMapping("/chat")
    public ChatResponse chat(@Valid @RequestBody ChatRequest request) {
        return service.chat(request);
    }

    /**
     * Akışlı sohbet (Server-Sent Events). İstek gövdesi {@code /chat} ile aynı.
     * <ul>
     *   <li>{@code event: delta} → {@code {"text": "..."}}: cevabın yeni parçası, ekrana eklenir</li>
     *   <li>{@code event: done} → {@code /chat} cevabının aynısı: son metin (yedek cevap dahil), kaynaklar, butonlar</li>
     * </ul>
     * İstemci {@code done} gelmeden bağlantı koparsa {@code /chat}'e düşebilir.
     */
    @PostMapping(value = "/chat/stream", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
    public SseEmitter chatStream(@Valid @RequestBody ChatRequest request) {
        SseEmitter emitter = new SseEmitter(SSE_TIMEOUT_MS);
        AtomicBoolean closed = new AtomicBoolean(false);
        emitter.onCompletion(() -> closed.set(true));
        emitter.onTimeout(() -> closed.set(true));
        emitter.onError(e -> closed.set(true));
        try {
            streams.execute(() -> {
                try {
                    ChatResponse done = service.chatStream(request, chunk -> send(emitter, closed, "delta",
                            Map.of("text", chunk)));
                    send(emitter, closed, "done", done);
                    emitter.complete();
                } catch (Exception e) {
                    log.warn("Akışlı sohbet hatası: {}", e.toString());
                    emitter.completeWithError(e);
                }
            });
        } catch (RejectedExecutionException e) {
            emitter.completeWithError(e);
        }
        return emitter;
    }

    /** Kullanıcı ekranı kapattıysa gönderme hatası yutulur; cevap arka planda tamamlanır. */
    private static void send(SseEmitter emitter, AtomicBoolean closed, String event, Object data) {
        if (closed.get()) {
            return;
        }
        try {
            emitter.send(SseEmitter.event().name(event).data(data, MediaType.APPLICATION_JSON));
        } catch (IOException | IllegalStateException e) {
            closed.set(true);
        }
    }

    @PreDestroy
    void shutdown() {
        streams.shutdownNow();
    }
}
