package com.bonanzasoft.sehir.assistant.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.Pattern;
import java.util.List;
import java.util.Map;

/** POST /api/assistant/chat istek ve cevap tipleri. */
public final class ChatDtos {

    private ChatDtos() {
    }

    /** Konuşma geçmişindeki tek mesaj. role: "user" | "assistant" */
    public record ChatMessage(
            @NotBlank @Pattern(regexp = "user|assistant") String role,
            @NotBlank String content) {
    }

    /**
     * Uygulama konuşma geçmişini kendisi tutar ve her istekte gönderir (sunucu oturum tutmaz).
     * Son mesaj kullanıcının yeni sorusudur.
     *
     * @param provider kullanıcının seçtiği model: "gemini" | "ollama"; boşsa sunucunun varsayılanı
     */
    public record ChatRequest(
            @NotEmpty List<@Valid ChatMessage> messages,
            Double lat,
            Double lng,
            String provider) {

        public ChatRequest(List<ChatMessage> messages, Double lat, Double lng) {
            this(messages, lat, lng, null);
        }
    }

    /** Cevapta kullanılan bilgi kaynağı (araç veya RAG dokümanı). */
    public record Source(String title, String url, String updatedAt) {
    }

    /**
     * Uygulamanın buton olarak göstereceği aksiyon (bkz. CLAUDE.md → "Asistan aksiyonları").
     * <ul>
     *   <li>NAVIGATE: payload.screen = DAILY | REPORT_FORM | MY_REPORTS | EMERGENCY | ASSEMBLY_POINTS;
     *       isteğe bağlı payload.section (DAILY için), payload.itemId, payload.prefill (REPORT_FORM için)</li>
     *   <li>CALL: payload.number</li>
     *   <li>OPEN_URL: payload.url</li>
     * </ul>
     */
    public record Action(String type, String label, Map<String, Object> payload) {
    }

    /**
     * @param fallback true ise cevap LLM'den değil yedek metinden geldi
     * @param provider cevabı veren model ("gemini" | "ollama"); yedek cevapta null
     */
    public record ChatResponse(
            String reply,
            List<Source> sources,
            List<Action> actions,
            String mode,
            boolean fallback,
            String provider) {

        public ChatResponse(String reply, List<Source> sources, List<Action> actions, String mode, boolean fallback) {
            this(reply, sources, actions, mode, fallback, null);
        }
    }
}
