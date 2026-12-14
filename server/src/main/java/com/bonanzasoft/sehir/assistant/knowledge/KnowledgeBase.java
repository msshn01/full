package com.bonanzasoft.sehir.assistant.knowledge;

import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeDocs.Chunk;
import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeDocs.Doc;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.ai.document.Document;
import org.springframework.ai.vectorstore.SearchRequest;
import org.springframework.ai.vectorstore.VectorStore;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.context.event.ApplicationReadyEvent;
import org.springframework.context.event.EventListener;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * Asistanın bilgi tabanı (RAG). Kaynak: {@code resources/rag-docs/*.md}.
 *
 * <ul>
 *   <li>Her zaman: bellek içi anahtar kelime araması ({@link KeywordIndex}). Veritabanı veya embedding olmadan da çalışır.</li>
 *   <li>pgvector açıksa (AI_EMBEDDING + AI_VECTORSTORE): dokümanlar açılışta arka planda vektör deposuna yüklenir.
 *       Değişiklik takibi: her parçanın metadata'sında dokümanın SHA-256 özeti tutulur; sadece değişen dokümanlar
 *       silinip yeniden yüklenir, silinen dokümanlar depodan da kalkar. Anlam araması hata verirse anahtar kelimeye düşer.</li>
 * </ul>
 * Canlı veri (ihbarlar, kesintiler, duyurular) buraya konmaz; araçlarla alınır.
 */
@Service
public class KnowledgeBase {

    public enum Mode { VECTOR, KEYWORD }

    public record Status(Mode mode, int documents, int chunks, Instant lastSync, String lastSyncResult) {
    }

    private static final Logger log = LoggerFactory.getLogger(KnowledgeBase.class);

    private final VectorStore vectorStore;
    private final JdbcTemplate jdbc;
    private final String pattern;
    private final double similarityThreshold;

    private volatile List<Doc> docs = List.of();
    private volatile KeywordIndex keywordIndex = new KeywordIndex(List.of());
    private volatile Map<String, Chunk> chunksById = Map.of();
    private volatile boolean vectorReady;
    private volatile Instant lastSync;
    private volatile String lastSyncResult = "henüz yüklenmedi";

    public KnowledgeBase(ObjectProvider<VectorStore> vectorStore,
                         ObjectProvider<JdbcTemplate> jdbc,
                         @Value("${app.ai.knowledge.pattern:classpath:rag-docs/*.md}") String pattern,
                         @Value("${app.ai.knowledge.similarity-threshold:0.55}") double similarityThreshold) {
        this.vectorStore = vectorStore.getIfAvailable();
        this.jdbc = jdbc.getIfAvailable();
        this.pattern = pattern;
        this.similarityThreshold = similarityThreshold;
        loadDocs();
    }

    /** Dokümanları diskten okuyup anahtar kelime dizinini kurar (hızlı, ağ yok). */
    final synchronized void loadDocs() {
        try {
            List<Doc> loaded = KnowledgeDocs.loadFromClasspath(pattern);
            List<Chunk> all = loaded.stream().flatMap(d -> d.chunks().stream()).toList();
            docs = loaded;
            keywordIndex = new KeywordIndex(all);
            chunksById = all.stream().collect(Collectors.toMap(Chunk::id, c -> c, (a, b) -> a));
            log.info("Bilgi tabanı: {} doküman, {} parça yüklendi", loaded.size(), all.size());
        } catch (Exception e) {
            log.warn("Bilgi tabanı dokümanları okunamadı: {}", e.toString());
        }
    }

    @EventListener(ApplicationReadyEvent.class)
    public void syncOnStartup() {
        if (vectorStore == null) {
            lastSyncResult = "vektör deposu kapalı, anahtar kelime araması kullanılıyor";
            return;
        }
        Thread t = new Thread(this::syncVectorStore, "rag-sync");
        t.setDaemon(true);
        t.start();
    }

    /** Panel "Bilgi tabanını güncelle" butonu: dokümanları yeniden okur, değişenleri vektör deposuna yükler. */
    public Status refresh() {
        loadDocs();
        if (vectorStore != null) {
            syncVectorStore();
        } else {
            lastSync = Instant.now();
            lastSyncResult = "vektör deposu kapalı, anahtar kelime araması kullanılıyor";
        }
        return status();
    }

    public Status status() {
        int chunkCount = docs.stream().mapToInt(d -> d.chunks().size()).sum();
        return new Status(vectorReady ? Mode.VECTOR : Mode.KEYWORD, docs.size(), chunkCount, lastSync, lastSyncResult);
    }

    synchronized void syncVectorStore() {
        try {
            Map<String, String> stored = storedHashes();
            int added = 0;
            int removed = 0;
            for (Doc doc : docs) {
                String old = stored.remove(doc.id());
                if (doc.hash().equals(old)) {
                    continue; // değişmemiş: embedding maliyeti yok
                }
                if (old != null) {
                    vectorStore.delete("docId == '" + doc.id() + "'");
                }
                vectorStore.add(doc.chunks().stream().map(KnowledgeBase::toDocument).toList());
                added++;
            }
            for (String goneDocId : stored.keySet()) { // rag-docs'tan silinmiş dokümanlar
                vectorStore.delete("docId == '" + goneDocId + "'");
                removed++;
            }
            vectorReady = true;
            lastSyncResult = "vektör deposu güncel (" + added + " doküman yüklendi, " + removed + " silindi)";
            log.info("Bilgi tabanı: {}", lastSyncResult);
        } catch (Exception e) {
            vectorReady = false;
            lastSyncResult = "vektör deposuna yüklenemedi, anahtar kelime araması kullanılıyor: " + e.getMessage();
            log.warn("Bilgi tabanı: {}", lastSyncResult);
        } finally {
            lastSync = Instant.now();
        }
    }

    /** Depodaki docId → hash. Tablo yoksa boş (ilk açılış). */
    private Map<String, String> storedHashes() {
        Map<String, String> out = new HashMap<>();
        if (jdbc == null) {
            return out;
        }
        try {
            jdbc.query("SELECT DISTINCT metadata->>'docId' AS doc_id, metadata->>'hash' AS hash FROM vector_store",
                    rs -> {
                        if (rs.getString("doc_id") != null) {
                            out.put(rs.getString("doc_id"), rs.getString("hash"));
                        }
                    });
        } catch (Exception e) {
            log.debug("vector_store okunamadı (ilk açılış olabilir): {}", e.toString());
        }
        return out;
    }

    private static Document toDocument(Chunk c) {
        Map<String, Object> meta = new HashMap<>();
        meta.put("chunkId", c.id());
        meta.put("docId", c.docId());
        meta.put("hash", c.hash());
        return Document.builder()
                .id(UUID.nameUUIDFromBytes((c.id() + ":" + c.hash()).getBytes(StandardCharsets.UTF_8)).toString())
                .text(c.fullText())
                .metadata(meta)
                .build();
    }

    /** Soruya en uygun parçalar. Vektör araması varsa o, yoksa / hata verirse anahtar kelime. */
    public List<Chunk> search(String query, int limit) {
        if (query == null || query.isBlank()) {
            return List.of();
        }
        if (vectorReady) {
            try {
                List<Document> hits = vectorStore.similaritySearch(SearchRequest.builder()
                        .query(query).topK(limit).similarityThreshold(similarityThreshold).build());
                List<Chunk> out = new ArrayList<>();
                for (Document d : hits == null ? List.<Document>of() : hits) {
                    Chunk c = chunksById.get(String.valueOf(d.getMetadata().get("chunkId")));
                    if (c != null) {
                        out.add(c);
                    }
                }
                if (!out.isEmpty()) {
                    return out;
                }
            } catch (Exception e) {
                log.warn("Vektör araması başarısız, anahtar kelimeye geçiliyor: {}", e.toString());
            }
        }
        return keywordIndex.search(query, limit);
    }
}
