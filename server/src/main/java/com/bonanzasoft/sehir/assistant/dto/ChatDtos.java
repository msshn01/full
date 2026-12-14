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
     */
    public record ChatRequest(
            @NotEmpty List<@Valid ChatMessage> messages,
            Double lat,
            Double lng) {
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
     */
    public record ChatResponse(
            String reply,
            List<Source> sources,
            List<Action> actions,
            String mode,
            boolean fallback) {
    }
}
