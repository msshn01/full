package com.bonanzasoft.sehir.assistant.tools;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeBase;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeDocs.Chunk;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.ai.tool.annotation.Tool;
import org.springframework.ai.tool.annotation.ToolParam;

/**
 * Bilgi tabanı (RAG) aracı. İstek başına yeni örnek: kullanılan dokümanları kaynak olarak toplar.
 */
public class KnowledgeTools {

    private static final DateTimeFormatter OUT = DateTimeFormatter.ofPattern("dd.MM.yyyy");

    private final KnowledgeBase knowledgeBase;
    private final Map<String, Source> sources = new LinkedHashMap<>();

    public KnowledgeTools(KnowledgeBase knowledgeBase) {
        this.knowledgeBase = knowledgeBase;
    }

    public List<Source> sources() {
        return List.copyOf(sources.values());
    }

    public record KnowledgeResult(String document, String section, String text, String source, String updated) {
    }

    @Tool(description = """
            Şehrin sabit bilgi tabanında arama yapar: deprem öncesi/sırası/sonrası yapılacaklar, deprem çantası, \
            enkaz altında kalınca ne yapılır, acil ve önemli telefon numaraları (112, Alo 153, 186, 187...), \
            hangi ihbarın hangi belediye birimine gittiği, aciliyet puanı, kriz modu, uygulamanın nasıl kullanıldığı, \
            Erzincan'ın deprem riski ve geçmiş depremleri, kış/kar/buzlanma ve karbonmonoksit güvenliği. \
            Canlı veri (güncel ihbarlar, duyurular, kesintiler, hava) için bunu değil diğer araçları kullan.""")
    public List<KnowledgeResult> searchKnowledge(
            @ToolParam(description = "Aranacak konu, kısa Türkçe ifade. Örn. 'deprem çantası', 'gaz kokusu ne yapmalı'")
            String query) {
        return searchKnowledge(query, 4);
    }

    /** Yerel modelin kısa bağlamı için aynı aramanın sınırlı sürümü. */
    public List<KnowledgeResult> searchKnowledge(String query, int limit) {
        List<Chunk> hits = knowledgeBase.search(query, limit);
        for (Chunk c : hits) {
            sources.putIfAbsent(c.docId(), new Source(c.docTitle(), c.url(), formatDate(c.updated())));
        }
        return hits.stream()
                .map(c -> new KnowledgeResult(c.docTitle(), c.section(), c.text(), c.source(), formatDate(c.updated())))
                .toList();
    }

    private static String formatDate(String iso) {
        if (iso == null) {
            return null;
        }
        try {
            return OUT.format(LocalDate.parse(iso));
        } catch (Exception e) {
            return iso;
        }
    }
}
