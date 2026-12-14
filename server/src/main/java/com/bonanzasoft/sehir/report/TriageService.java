package com.bonanzasoft.sehir.report;

import java.util.List;
import java.util.Optional;
import java.util.stream.Stream;
import org.springframework.stereotype.Service;

/**
 * Triyaj zinciri (CLAUDE.md): 1) kendi modelimiz, güven ≥ 0.6  2) Gemma (yerel)  3) yedekler. Asla hata fırlatmaz, boş dönmez.
 */
@Service
public class TriageService {

    static final double MIN_CONFIDENCE = 0.6;
    private static final String DANGER = "Hayati tehlike";

    private final TriageClient model;
    private final LlmClassifier llm;

    public TriageService(TriageClient model, LlmClassifier llm) {
        this.model = model;
        this.llm = llm;
    }

    public Classification classify(String text, Double lat, Double lng, boolean crisis) {
        Optional<Classification> guess = model.classify(text, lat, lng, crisis);
        // Python servisi acil durum metnini zaten yerel Gemma'ya sorduysa (güveni kalibre edilmediği için 0 döner)
        // aynı modele ikinci kez sorulmaz: hem gecikir hem Gemma'yı meşgul eder.
        if (guess.isPresent() && (guess.get().source() == Classification.Source.LLM
                || guess.get().confidence() >= MIN_CONFIDENCE)) {
            return guess.get();
        }
        // Can tehlikesini kurallar yakaladıysa LLM'in verdiği aciliyet bunu düşüremez.
        Classification rules = guess.orElseGet(() -> TriageRules.classify(text, crisis));
        // LLM yoksa modelin emin olmadığı tahmini kullanılır; düşük güveni panelde görünür.
        return llm.classify(text, crisis)
                // Krizde "enkaz olabilir" tahmini LLM istedi diye sıradan ihbara dönmez: şüphede kurtarma ekibi bakar.
                .filter(c -> !(crisis && rules.category().critical() && !c.category().critical()))
                .map(c -> keepDanger(c, rules)).orElse(rules);
    }

    private static Classification keepDanger(Classification c, Classification rules) {
        List<String> danger = rules.reasons().stream().filter(r -> r.startsWith(DANGER)).toList();
        if (danger.isEmpty() || rules.urgency() <= c.urgency()) {
            return c;
        }
        return new Classification(c.category(), rules.urgency(), c.department(), c.confidence(), c.source(),
                Stream.concat(c.reasons().stream(), danger.stream()).toList());
    }
}
