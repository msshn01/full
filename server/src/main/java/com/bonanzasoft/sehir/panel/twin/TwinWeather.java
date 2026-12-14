package com.bonanzasoft.sehir.panel.twin;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Yol durumu için hava: Open-Meteo (anahtarsız). Hava sıcaklığı, zemin (0 cm) sıcaklığı, son 6 saatin yağış ve
 * karı. 10 dakika önbellek; servis cevap vermezse son bilinen değer, hiç yoksa "bilinmiyor".
 *
 * <p>{@code app.twin.demo-weather=icy|snow} sunum provası içindir: gerçek hava yerine o senaryo kullanılır ve
 * cevapta {@code source=DEMO} yazar (panelde açıkça görünür).
 */
@Component
public class TwinWeather {

    /** Değerler bilinmiyorsa null. */
    public record RoadWeather(Double airTempC, Double surfaceTempC, Integer humidity, double precip6hMm,
                              double snow6hCm, Instant fetchedAt, String source) {

        public static final RoadWeather UNKNOWN = new RoadWeather(null, null, null, 0, 0, null, "UNKNOWN");

        public boolean known() {
            return surfaceTempC != null || airTempC != null;
        }

        /** Zemin sıcaklığı yoksa hava sıcaklığı. */
        public Double groundTempC() {
            return surfaceTempC != null ? surfaceTempC : airTempC;
        }
    }

    private static final Logger log = LoggerFactory.getLogger(TwinWeather.class);
    private static final Duration TTL = Duration.ofMinutes(10);
    private static final String URL = "https://api.open-meteo.com/v1/forecast?latitude=39.75&longitude=39.49"
            + "&current=temperature_2m,relative_humidity_2m,precipitation,snowfall"
            + "&hourly=soil_temperature_0cm,precipitation,snowfall&past_hours=6&forecast_hours=1&timezone=UTC";

    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(4)).build();
    private final JsonMapper mapper = JsonMapper.builder().build();
    private final String demo;

    private volatile RoadWeather cached = RoadWeather.UNKNOWN;
    private volatile Instant lastTry = Instant.EPOCH;

    public TwinWeather(@Value("${app.twin.demo-weather:none}") String demo) {
        this.demo = demo == null ? "none" : demo.strip().toLowerCase();
    }

    public RoadWeather current() {
        switch (demo) {
            case "icy" -> {
                return new RoadWeather(-4.0, -6.5, 93, 1.2, 0, Instant.now(), "DEMO");
            }
            case "snow" -> {
                return new RoadWeather(-2.0, -3.0, 95, 3.0, 4.0, Instant.now(), "DEMO");
            }
            default -> {
                // gerçek hava
            }
        }
        if (Duration.between(lastTry, Instant.now()).compareTo(TTL) > 0) {
            lastTry = Instant.now();
            try {
                cached = fetch();
            } catch (Exception e) {
                log.warn("Open-Meteo alınamadı, son bilinen hava kullanılıyor: {}", e.toString());
            }
        }
        return cached;
    }

    private RoadWeather fetch() throws Exception {
        HttpResponse<String> res = http.send(HttpRequest.newBuilder(URI.create(URL))
                .timeout(Duration.ofSeconds(6)).GET().build(), HttpResponse.BodyHandlers.ofString());
        if (res.statusCode() != 200) {
            throw new IllegalStateException("HTTP " + res.statusCode());
        }
        return parse(mapper.readTree(res.body()));
    }

    static RoadWeather parse(JsonNode root) {
        JsonNode cur = root.path("current");
        JsonNode hourly = root.path("hourly");
        Double soil = lastNumber(hourly.path("soil_temperature_0cm"));
        double precip = sum(hourly.path("precipitation"));
        double snow = sum(hourly.path("snowfall"));
        return new RoadWeather(
                cur.path("temperature_2m").isNumber() ? cur.path("temperature_2m").asDouble() : null,
                soil,
                cur.path("relative_humidity_2m").isNumber() ? cur.path("relative_humidity_2m").asInt() : null,
                precip, snow, Instant.now(), "OPEN_METEO");
    }

    private static Double lastNumber(JsonNode arr) {
        Double last = null;
        for (JsonNode n : arr) {
            if (n.isNumber()) {
                last = n.asDouble();
            }
        }
        return last;
    }

    private static double sum(JsonNode arr) {
        double s = 0;
        for (JsonNode n : arr) {
            if (n.isNumber()) {
                s += n.asDouble();
            }
        }
        return s;
    }
}
