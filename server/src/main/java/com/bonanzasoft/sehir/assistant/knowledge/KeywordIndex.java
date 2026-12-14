package com.bonanzasoft.sehir.assistant.knowledge;

import com.bonanzasoft.sehir.assistant.knowledge.KnowledgeDocs.Chunk;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Bellek içi anahtar kelime araması (BM25 benzeri). Vektör veritabanı yoksa veya embedding
 * hata verirse bilgi tabanı bununla çalışır; demo hiçbir koşulda boş kalmaz.
 * Türkçe ekler için kelimelerin ilk 5 harfi kullanılır ("depremde" ≈ "deprem").
 */
final class KeywordIndex {

    private static final Locale TR = Locale.forLanguageTag("tr");
    private static final int STEM = 5;
    private static final Set<String> STOP = Set.of(
            "ve", "ile", "bir", "bu", "şu", "da", "de", "mi", "mı", "mu", "mü", "ne", "için", "gibi", "ya",
            "ama", "çok", "daha", "en", "var", "yok", "olan", "nasıl", "neler", "nedir", "hangi", "nerede",
            "ben", "biz", "sen", "siz", "o", "her", "ki", "veya", "kadar", "sonra", "önce");

    private final List<Chunk> chunks;
    private final List<Map<String, Integer>> termFreqs = new ArrayList<>();
    private final List<Set<String>> titleTerms = new ArrayList<>();
    private final Map<String, Integer> docFreq = new HashMap<>();
    private final double avgLength;

    KeywordIndex(List<Chunk> chunks) {
        this.chunks = List.copyOf(chunks);
        long total = 0;
        for (Chunk c : this.chunks) {
            Map<String, Integer> tf = new HashMap<>();
            List<String> terms = terms(c.fullText());
            terms.forEach(t -> tf.merge(t, 1, Integer::sum));
            termFreqs.add(tf);
            titleTerms.add(new HashSet<>(terms(c.docTitle() + " " + c.section())));
            tf.keySet().forEach(t -> docFreq.merge(t, 1, Integer::sum));
            total += terms.size();
        }
        avgLength = this.chunks.isEmpty() ? 1 : (double) total / this.chunks.size();
    }

    List<Chunk> search(String query, int limit) {
        Set<String> q = new HashSet<>(terms(query));
        if (q.isEmpty() || chunks.isEmpty()) {
            return List.of();
        }
        record Scored(Chunk chunk, double score) {
        }
        List<Scored> scored = new ArrayList<>();
        int n = chunks.size();
        for (int i = 0; i < n; i++) {
            Map<String, Integer> tf = termFreqs.get(i);
            int length = tf.values().stream().mapToInt(Integer::intValue).sum();
            double score = 0;
            for (String t : q) {
                Integer f = tf.get(t);
                if (f == null) {
                    continue;
                }
                double idf = Math.log(1 + (n - docFreq.get(t) + 0.5) / (docFreq.get(t) + 0.5));
                double k1 = 1.2;
                double b = 0.75;
                score += idf * (f * (k1 + 1)) / (f + k1 * (1 - b + b * length / avgLength));
                if (titleTerms.get(i).contains(t)) {
                    score += idf * 0.8; // başlıkta geçen kelime daha önemli
                }
            }
            if (score > 0) {
                scored.add(new Scored(chunks.get(i), score));
            }
        }
        return scored.stream()
                .sorted(Comparator.comparingDouble(Scored::score).reversed())
                .limit(limit)
                .map(Scored::chunk)
                .toList();
    }

    static List<String> terms(String text) {
        List<String> out = new ArrayList<>();
        for (String w : text.toLowerCase(TR).split("[^\\p{L}\\p{N}]+")) {
            if (w.length() < 2 || STOP.contains(w)) {
                continue;
            }
            out.add(fold(w.length() > STEM ? w.substring(0, STEM) : w));
        }
        return out;
    }

    /** ç→c, ğ→g, ı→i, ö→o, ş→s, ü→u: kullanıcı Türkçe karakter kullanmasa da eşleşsin. */
    private static String fold(String w) {
        StringBuilder sb = new StringBuilder(w.length());
        for (char ch : w.toCharArray()) {
            sb.append(switch (ch) {
                case 'ç' -> 'c';
                case 'ğ' -> 'g';
                case 'ı' -> 'i';
                case 'ö' -> 'o';
                case 'ş' -> 's';
                case 'ü' -> 'u';
                case 'â' -> 'a';
                case 'î' -> 'i';
                case 'û' -> 'u';
                default -> ch;
            });
        }
        return sb.toString();
    }
}
