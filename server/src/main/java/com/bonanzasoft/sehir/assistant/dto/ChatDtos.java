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
     * Uygulamanın buton olarak göstereceği aksiyon.
     * type: CALL (payload.number), SHOW_ASSEMBLY_POINTS, CREATE_REPORT_DRAFT (payload: rapor alanları), OPEN_MAP (payload.lat/lng)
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
