package com.bonanzasoft.sehir.assistant;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.Locale;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;

/**
 * resources/prompts/ altındaki prompt dosyalarını okur ve %DATE%, %TIME%, %LOCATION%,
 * %CRISIS_MESSAGE% yer tutucularını doldurur. Prompt'u değiştirmek için kodu değil dosyayı düzenle.
 */
@Component
public class PromptLibrary {

    static final ZoneId TURKEY = ZoneId.of("Europe/Istanbul");
    private static final DateTimeFormatter DATE = DateTimeFormatter.ofPattern("d MMMM yyyy, EEEE", Locale.forLanguageTag("tr"));
    private static final DateTimeFormatter TIME = DateTimeFormatter.ofPattern("HH:mm");

    private final String normal = read("prompts/system-normal.md");
    private final String crisis = read("prompts/system-crisis.md");
    private final String crisisFallback = read("prompts/crisis-fallback.md");
    private final String briefing = read("prompts/briefing.md");

    public String system(boolean crisisMode, Double lat, Double lng, String crisisMessage) {
        ZonedDateTime now = ZonedDateTime.now(TURKEY);
        String location = (lat != null && lng != null)
                ? String.format(Locale.ROOT, "enlem %.5f, boylam %.5f", lat, lng)
                : "bilinmiyor";
        return (crisisMode ? crisis : normal)
                .replace("%DATE%", DATE.format(now))
                .replace("%TIME%", TIME.format(now))
                .replace("%LOCATION%", location)
                .replace("%CRISIS_MESSAGE%", crisisMessage == null || crisisMessage.isBlank() ? "yok" : crisisMessage);
    }

    /** Günaydın brifingi system prompt'u (prompts/briefing.md). */
    public String briefing() {
        ZonedDateTime now = ZonedDateTime.now(TURKEY);
        return briefing.replace("%DATE%", DATE.format(now)).replace("%TIME%", TIME.format(now));
    }

    public String crisisFallback() {
        return crisisFallback;
    }

    private static String read(String path) {
        try {
            return new ClassPathResource(path).getContentAsString(StandardCharsets.UTF_8);
        } catch (IOException e) {
            throw new UncheckedIOException("Prompt okunamadı: " + path, e);
        }
    }
}
