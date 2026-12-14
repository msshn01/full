package com.bonanzasoft.sehir.assistant.knowledge;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Comparator;
import java.util.HexFormat;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.core.io.Resource;
import org.springframework.core.io.support.PathMatchingResourcePatternResolver;

/**
 * {@code rag-docs/*.md} dosyalarını okur ve "## " başlıklarına göre parçalara böler.
 * Dosya başındaki front-matter: title, source, url, updated. README.md atlanır.
 */
public final class KnowledgeDocs {

    /** Tek doküman. hash: içerik değişti mi diye bakmak için (değişiklik takibi). */
    public record Doc(String id, String title, String source, String url, String updated, String hash,
                      List<Chunk> chunks) {
    }

    /** Aranabilir parça: doküman başlığı + bölüm başlığı + metin. */
    public record Chunk(String id, String docId, String docTitle, String section, String text,
                        String source, String url, String updated, String hash) {

        /** Embedding ve anahtar kelime araması için tam metin. */
        public String fullText() {
            return docTitle + " - " + section + "\n" + text;
        }
    }

    private KnowledgeDocs() {
    }

    public static List<Doc> loadFromClasspath(String pattern) throws IOException {
        Resource[] resources = new PathMatchingResourcePatternResolver().getResources(pattern);
        List<Doc> docs = new ArrayList<>();
        for (Resource r : Arrays.stream(resources)
                .sorted(Comparator.comparing(Resource::getFilename, Comparator.nullsLast(String::compareTo)))
                .toList()) {
            String name = r.getFilename();
            if (name == null || name.equalsIgnoreCase("README.md")) {
                continue;
            }
            try (InputStream in = r.getInputStream()) {
                docs.add(parse(name.replaceFirst("\\.md$", ""), new String(in.readAllBytes(), StandardCharsets.UTF_8)));
            }
        }
        return docs;
    }

    public static Doc parse(String id, String raw) {
        String text = raw.replace("\r\n", "\n").replace("\r", "\n");
        String hash = sha256(text);
        Map<String, String> meta = new LinkedHashMap<>();
        if (text.startsWith("---\n")) {
            int end = text.indexOf("\n---", 4);
            if (end > 0) {
                for (String line : text.substring(4, end).split("\n")) {
                    int colon = line.indexOf(':');
                    if (colon > 0) {
                        meta.put(line.substring(0, colon).strip(), line.substring(colon + 1).strip());
                    }
                }
                text = text.substring(text.indexOf('\n', end + 1) + 1);
            }
        }
        String title = meta.getOrDefault("title", id);
        String source = meta.getOrDefault("source", "");
        String url = emptyToNull(meta.get("url"));
        String updated = emptyToNull(meta.get("updated"));

        List<Chunk> chunks = new ArrayList<>();
        String section = title;
        StringBuilder body = new StringBuilder();
        for (String line : text.split("\n")) {
            if (line.startsWith("## ")) {
                addChunk(chunks, id, title, section, body, source, url, updated, hash);
                section = line.substring(3).strip();
                body.setLength(0);
            } else if (!line.startsWith("# ")) {
                body.append(line).append('\n');
            }
        }
        addChunk(chunks, id, title, section, body, source, url, updated, hash);
        return new Doc(id, title, source, url, updated, hash, List.copyOf(chunks));
    }

    private static void addChunk(List<Chunk> chunks, String docId, String title, String section, StringBuilder body,
                                 String source, String url, String updated, String hash) {
        String text = body.toString().strip();
        if (!text.isEmpty()) {
            chunks.add(new Chunk(docId + "#" + chunks.size(), docId, title, section, text, source, url, updated, hash));
        }
    }

    private static String emptyToNull(String s) {
        return s == null || s.isBlank() ? null : s;
    }

    static String sha256(String s) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(s.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
