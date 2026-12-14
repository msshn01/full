package com.bonanzasoft.sehir.panel.twin;

import java.net.URI;
import java.net.http.*;
import java.time.*;
import java.time.temporal.ChronoUnit;
import java.util.*;
import java.util.function.Supplier;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** Weather-model data, not road-surface sensor readings. Refresh 10 min; expire at 30 min. */
@Component
public class TwinWeather {
    public record RoadWeather(Double airTempC, Double surfaceTempC, Integer humidity, double precip6hMm,
                              double snow6hCm, Instant fetchedAt, String source, Instant observedAt) {
        public RoadWeather(Double airTempC, Double surfaceTempC, Integer humidity, double precip6hMm,
                           double snow6hCm, Instant fetchedAt, String source) {
            this(airTempC, surfaceTempC, humidity, precip6hMm, snow6hCm, fetchedAt, source, fetchedAt);
        }
        public static final RoadWeather UNKNOWN = unavailable("UNKNOWN", null, null);
        public static RoadWeather unavailable(String source, Instant fetchedAt, Instant observedAt) {
            return new RoadWeather(null, null, null, 0, 0, fetchedAt, source, observedAt);
        }
        public boolean known() {
            return !Set.of("UNKNOWN", "STALE", "INCOMPLETE", "HISTORY_UNAVAILABLE").contains(source)
                    && (surfaceTempC != null || airTempC != null);
        }
        public Double groundTempC() { return surfaceTempC != null ? surfaceTempC : airTempC; }
    }
    private static final Logger log = LoggerFactory.getLogger(TwinWeather.class);
    static final Duration TTL = Duration.ofMinutes(10), MAX_AGE = Duration.ofMinutes(30);
    private static final String URL = "https://api.open-meteo.com/v1/forecast?latitude=39.75&longitude=39.49"
            + "&current=temperature_2m,relative_humidity_2m&hourly=soil_temperature_0cm,precipitation,snowfall"
            + "&past_hours=6&forecast_hours=1&timezone=UTC";
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(4)).build();
    private final JsonMapper mapper = JsonMapper.builder().build();
    private final String demo;
    private final Clock clock;
    private final Supplier<RoadWeather> loader;
    private RoadWeather cached = RoadWeather.UNKNOWN;
    private Instant lastTry;

    @Autowired
    public TwinWeather(@Value("${app.twin.demo-weather:none}") String demo) { this(demo, Clock.systemUTC(), null); }
    TwinWeather(String demo, Clock clock, Supplier<RoadWeather> loader) {
        this.demo = demo == null ? "none" : demo.strip().toLowerCase(Locale.ROOT);
        this.clock = clock; this.loader = loader;
    }
    public synchronized RoadWeather current() {
        Instant now = clock.instant();
        if (demo.equals("icy")) return new RoadWeather(-4.0,-6.5,93,1.2,0,now,"DEMO",now);
        if (demo.equals("snow")) return new RoadWeather(-2.0,-3.0,95,3,4,now,"DEMO",now);
        if (lastTry == null || !now.isBefore(lastTry.plus(TTL))) {
            lastTry = now;
            try { cached = loader == null ? fetch() : loader.get(); }
            catch (Exception e) { log.warn("Hava yenilenemedi; yalnızca geçerlilik süresi dolmamış kayıt kullanılabilir: {}", e.toString()); }
        }
        if (cached == null) return RoadWeather.UNKNOWN;
        if (cached.known() && (cached.observedAt() == null || cached.fetchedAt() == null
                || !now.isBefore(cached.observedAt().plus(MAX_AGE))
                || !now.isBefore(cached.fetchedAt().plus(MAX_AGE))
                || cached.observedAt().isAfter(now.plusSeconds(300)))) {
            return RoadWeather.unavailable("STALE", cached.fetchedAt(), cached.observedAt());
        }
        return cached;
    }
    private RoadWeather fetch() throws Exception {
        var response = http.send(HttpRequest.newBuilder(URI.create(URL)).timeout(Duration.ofSeconds(6)).GET().build(),
                HttpResponse.BodyHandlers.ofString());
        if (response.statusCode() != 200) throw new IllegalStateException("HTTP " + response.statusCode());
        return parse(mapper.readTree(response.body()), clock.instant());
    }
    static RoadWeather parse(JsonNode root) { return parse(root, Instant.now()); }
    static RoadWeather parse(JsonNode root, Instant fetchedAt) {
        JsonNode current = root.path("current"), hourly = root.path("hourly");
        Instant observedAt;
        ZoneOffset offset;
        try {
            offset = ZoneOffset.ofTotalSeconds(root.path("utc_offset_seconds").asInt(0));
            observedAt = LocalDateTime.parse(current.path("time").asString()).toInstant(offset);
        } catch (RuntimeException e) { return RoadWeather.unavailable("INCOMPLETE", fetchedAt, null); }
        Instant end = observedAt.truncatedTo(ChronoUnit.HOURS);
        Map<Instant,Integer> indexes = new HashMap<>();
        JsonNode times = hourly.path("time");
        for (int i=0; i<times.size(); i++) {
            try { indexes.put(LocalDateTime.parse(times.get(i).asString()).toInstant(offset), i); }
            catch (RuntimeException ignored) { /* malformed timestamps do not count as valid coverage */ }
        }
        double precip=0, snow=0;
        // Each timestamp describes the preceding hour. Six buckets ending at end, not all seven returned.
        for (int h=0; h<6; h++) {
            Integer i = indexes.get(end.minus(h, ChronoUnit.HOURS));
            Double p = number(hourly.path("precipitation"),i), s = number(hourly.path("snowfall"),i);
            if (p == null || s == null || p < 0 || s < 0) return RoadWeather.unavailable("INCOMPLETE",fetchedAt,observedAt);
            precip += p; snow += s;
        }
        Double soil = number(hourly.path("soil_temperature_0cm"),indexes.get(end));
        Double air = number(current.path("temperature_2m"));
        if (soil == null && air == null) return RoadWeather.unavailable("INCOMPLETE",fetchedAt,observedAt);
        Double humidity = number(current.path("relative_humidity_2m"));
        return new RoadWeather(air,soil,humidity == null ? null : humidity.intValue(),precip,snow,fetchedAt,"OPEN_METEO",observedAt);
    }
    private static Double number(JsonNode array,Integer index) { return index == null || index >= array.size() ? null : number(array.get(index)); }
    private static Double number(JsonNode node) { return node != null && node.isNumber() && Double.isFinite(node.asDouble()) ? node.asDouble() : null; }
}
