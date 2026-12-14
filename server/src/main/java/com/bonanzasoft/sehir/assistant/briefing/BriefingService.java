package com.bonanzasoft.sehir.assistant.briefing;

import com.bonanzasoft.sehir.assistant.PromptLibrary;
import com.bonanzasoft.sehir.assistant.briefing.BriefingDto.Highlight;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.assistant.llm.LlmText;
import com.bonanzasoft.sehir.common.citymode.CityMode;
import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.common.citymode.CityModeService.CityStateDto;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.concurrent.ConcurrentHashMap;
import java.util.stream.Collectors;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.stereotype.Service;

/**
 * "Günaydın" brifingi: kaynaklardan ({@link BriefingFactSource}) bilgileri toplar, LLM'e 2-3 cümlelik özet yazdırır.
 *
 * <ul>
 *   <li>Önbellek: bilgiler değişmedikçe aynı gün içinde LLM yeniden çağrılmaz (kota dostu). Yeni duyuru gelince yenilenir.</li>
 *   <li>Yedek: LLM kapalı veya hata verirse en önemli bilgilerden kural tabanlı özet yazılır; 5 dk sonra LLM tekrar denenir.</li>
 *   <li>Kriz modunda LLM kullanılmaz: sabit, sakin ve doğru bir kriz özeti döner.</li>
 * </ul>
 */
@Service
public class BriefingService {

    static final ZoneId TURKEY = ZoneId.of("Europe/Istanbul");
    static final int MAX_HIGHLIGHTS = 4;
    static final Duration RULES_RETRY = Duration.ofMinutes(5);
    static final String EMPTY_SUMMARY =
            "Şehirde bugün için öne çıkan bir duyuru veya uyarı yok. İyi bir gün geçirmeniz dileğiyle.";

    private static final Logger log = LoggerFactory.getLogger(BriefingService.class);
    private static final DateTimeFormatter DATE = DateTimeFormatter.ofPattern("dd.MM.yyyy");

    private record Cached(String summary, String source, Instant generatedAt, Instant expiresAt) {
    }

    private final List<BriefingFactSource> sources;
    private final CityModeService cityModeService;
    private final LlmText llm;
    private final PromptLibrary prompts;
    private final Clock clock;
    private final Map<String, Cached> cache = new ConcurrentHashMap<>();

    public BriefingService(ObjectProvider<BriefingFactSource> sources, CityModeService cityModeService, LlmText llm,
                           PromptLibrary prompts, ObjectProvider<Clock> clock) {
        this.sources = sources.orderedStream().toList();
        this.cityModeService = cityModeService;
        this.llm = llm;
        this.prompts = prompts;
        this.clock = clock.getIfAvailable(Clock::systemUTC);
    }

    public BriefingDto today() {
        Instant now = clock.instant();
        ZonedDateTime local = now.atZone(TURKEY);
        CityStateDto city = cityModeService.current();
        boolean crisis = city.mode() == CityMode.CRISIS;

        List<BriefingFact> facts = collectFacts();
        List<BriefingFact> top = facts.stream().limit(MAX_HIGHLIGHTS).toList();
        List<Highlight> highlights = top.stream().map(f -> new Highlight(f.kind(), f.text())).toList();
        List<Source> usedSources = sourcesOf(top, local.toLocalDate());

        if (crisis) {
            return new BriefingDto("Dikkat", crisisSummary(city.message()), highlights, CityMode.CRISIS.name(), "RULES",
                    usedSources, now);
        }

        String key = local.toLocalDate() + "|" + top.stream().map(BriefingFact::text).collect(Collectors.joining("\n"))
                .hashCode();
        Cached cached = cache.get(key);
        if (cached == null || now.isAfter(cached.expiresAt())) {
            cached = generate(top, now, local.toLocalDate());
            cache.clear(); // tek güncel özet tutulur
            cache.put(key, cached);
        }
        return new BriefingDto(greeting(local.getHour()), cached.summary(), highlights, CityMode.NORMAL.name(),
                cached.source(), usedSources, cached.generatedAt());
    }

    private Cached generate(List<BriefingFact> top, Instant now, LocalDate day) {
        Instant endOfDay = day.plusDays(1).atStartOfDay(TURKEY).toInstant();
        if (top.isEmpty()) {
            return new Cached(EMPTY_SUMMARY, "RULES", now, endOfDay);
        }
        StringBuilder user = new StringBuilder("BİLGİLER (önem sırasına göre):\n");
        top.forEach(f -> user.append("- ").append(f.text()).append(" (kaynak: ").append(f.source()).append(")\n"));
        return llm.generate(prompts.briefing(), user.toString())
                .map(BriefingService::clean)
                .filter(s -> !s.isBlank())
                .map(s -> new Cached(s, "LLM", now, endOfDay))
                .orElseGet(() -> new Cached(rulesSummary(top), "RULES", now, now.plus(RULES_RETRY)));
    }

    private List<BriefingFact> collectFacts() {
        List<BriefingFact> all = new ArrayList<>();
        for (BriefingFactSource s : sources) {
            try {
                List<BriefingFact> facts = s.facts();
                if (facts != null) {
                    facts.stream().filter(Objects::nonNull).filter(f -> f.text() != null && !f.text().isBlank())
                            .forEach(all::add);
                }
            } catch (Exception e) {
                log.warn("Brifing kaynağı atlandı ({}): {}", s.getClass().getSimpleName(), e.toString());
            }
        }
        all.sort(Comparator.comparingInt(BriefingFact::priority).reversed());
        return all;
    }

    private static List<Source> sourcesOf(List<BriefingFact> facts, LocalDate day) {
        Map<String, Source> out = new LinkedHashMap<>();
        facts.forEach(f -> out.putIfAbsent(f.source(), new Source(f.source(), null, DATE.format(day))));
        return List.copyOf(out.values());
    }

    static String rulesSummary(List<BriefingFact> top) {
        if (top.isEmpty()) {
            return EMPTY_SUMMARY;
        }
        return top.stream().limit(2).map(BriefingFact::text).collect(Collectors.joining(" "));
    }

    static String crisisSummary(String message) {
        String m = message == null || message.isBlank() ? "" : message.strip() + " ";
        return "Şehirde kriz modu açık. " + m
                + "Güvendeyseniz uygulamadan bildirin ve en yakın toplanma alanına gidin. "
                + "Hasarlı binalara girmeyin; hayati tehlikede 112'yi arayın.";
    }

    static String greeting(int hour) {
        if (hour >= 5 && hour < 12) {
            return "Günaydın";
        }
        if (hour >= 12 && hour < 18) {
            return "İyi günler";
        }
        if (hour >= 18 && hour < 23) {
            return "İyi akşamlar";
        }
        return "İyi geceler";
    }

    /** Model kuralı çiğnese bile ekranda markdown / selam görünmesin. */
    static String clean(String s) {
        String t = s.replaceAll("[*_#`>]", "").replaceAll("(?m)^\\s*[-•]\\s*", "").replaceAll("\\s+", " ").strip();
        t = t.replaceFirst("^(Günaydın|İyi günler|İyi akşamlar|İyi geceler|Merhaba)[,!.]?\\s*", "");
        return t.length() > 600 ? t.substring(0, 599).strip() + "…" : t;
    }
}
