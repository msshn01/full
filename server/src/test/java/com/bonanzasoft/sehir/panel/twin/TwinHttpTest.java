package com.bonanzasoft.sehir.panel.twin;

import static org.assertj.core.api.Assertions.assertThat;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.test.context.jdbc.SqlConfig;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** Dijital ikiz uçları gerçek HTTP ile: panel ucu anahtar ister, herkese açık uç kişisel veri sızdırmaz. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=jdbc:h2:mem:twin;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.sql.init.mode=never",
        "spring.ai.google.genai.api-key=unset",
        "spring.ai.google.genai.embedding.api-key=unset",
        "spring.ai.model.chat=none",
        "spring.ai.model.embedding=none",
        "spring.ai.vectorstore.type=none",
        "app.admin-key=test-key",
        "app.twin.demo-weather=icy"
})
@Sql(scripts = "/twin-test-data.sql", config = @SqlConfig(encoding = "UTF-8"),
        executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class TwinHttpTest {

    @Value("${local.server.port}")
    int port;

    private final HttpClient http = HttpClient.newHttpClient();
    private final JsonMapper json = JsonMapper.builder().build();

    private HttpResponse<String> get(String path, String key) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create("http://localhost:" + port + path)).GET();
        if (key != null) {
            b.header("X-Admin-Key", key);
        }
        return http.send(b.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    @Test
    void panelTwinCombinesEverything() throws Exception {
        assertThat(get("/api/panel/twin", null).statusCode()).isIn(401, 403);

        HttpResponse<String> res = get("/api/panel/twin", "test-key");
        assertThat(res.statusCode()).isEqualTo(200);
        JsonNode t = json.readTree(res.body());

        assertThat(t.path("live").asBoolean()).isTrue();
        assertThat(t.path("weather").path("source").asString()).isEqualTo("DEMO");
        assertThat(t.path("roads").size()).isGreaterThan(100);
        assertThat(t.path("neighborhoods").size()).isGreaterThan(30);
        // demo hava buzlu: yollar en az "buzlanma riski"; ihbar yakınındaki yol "ICE_REPORTED"
        assertThat(t.path("summary").path("icyRoads").asInt()).isGreaterThan(100);
        boolean reportedIce = false;
        for (JsonNode r : t.path("roads")) {
            reportedIce |= "ICE_REPORTED".equals(r.path("condition").asString());
        }
        assertThat(reportedIce).isTrue();
        // çözülmüş ihbar sayılmaz; aynı cihazın son bildirimi geçerli (SAFE → NEED_HELP)
        assertThat(t.path("summary").path("openReports").asInt()).isEqualTo(2);
        assertThat(t.path("summary").path("needHelp").asInt()).isEqualTo(1);
        assertThat(t.path("summary").path("safe").asInt()).isEqualTo(1);
        assertThat(t.path("helpPoints").get(0).path("needs").get(0).asString()).isEqualTo("YARALI");

        JsonNode top = t.path("neighborhoods").get(0); // en riskli önce
        assertThat(top.path("name").asString()).isEqualTo("Fatih");
        assertThat(top.path("openReports").asInt()).isEqualTo(2);
        assertThat(top.path("needHelp").asInt()).isEqualTo(1);
        assertThat(top.path("riskReasons").toString()).contains("yardım bekliyor");
        assertThat(t.path("notes").toString()).contains("Trafik tahminidir", "demo");

        assertThat(get("/api/panel/twin?at=yarin", "test-key").statusCode()).isEqualTo(400);
        JsonNode past = json.readTree(get("/api/panel/twin?at=2020-01-01T00:00:00Z", "test-key").body());
        assertThat(past.path("live").asBoolean()).isFalse();
        assertThat(past.path("summary").path("openReports").asInt()).isZero();
    }

    @Test
    void playbackShowsPastStateAndTimeline() throws Exception {
        String hourAgo = java.time.Instant.now().minusSeconds(3600).toString();
        JsonNode past = json.readTree(get("/api/panel/twin?at=" + hourAgo, "test-key").body());
        assertThat(past.path("live").asBoolean()).isFalse();
        // Sadece 3 saat önceki ihbar vardı; güncelleme geçmişi olmadığından eski durumu bilinmiyor.
        assertThat(past.path("summary").path("openReports").asInt()).isEqualTo(1);
        assertThat(past.path("reports").get(0).path("status").asString()).isEqualTo("UNKNOWN");
        assertThat(past.path("mode").asString()).isEqualTo("UNKNOWN");
        assertThat(past.path("weather").path("source").asString()).isEqualTo("HISTORY_UNAVAILABLE");
        assertThat(past.path("weather").path("precip6hMm").isNull()).isTrue();
        for (JsonNode road : past.path("roads")) {
            assertThat(road.path("traffic").asString()).isEqualTo("UNKNOWN");
        }
        // o an cihaz-9 SAFE idi (NEED_HELP daha sonra geldi)
        assertThat(past.path("summary").path("needHelp").asInt()).isZero();
        assertThat(past.path("summary").path("safe").asInt()).isEqualTo(1);
        assertThat(past.path("notes").toString()).contains("Geçmiş kayıt");

        assertThat(get("/api/panel/twin/timeline", null).statusCode()).isIn(401, 403);
        JsonNode tl = json.readTree(get("/api/panel/twin/timeline?hours=6", "test-key").body());
        assertThat(tl.path("bucketMinutes").asInt()).isEqualTo(15);
        assertThat(tl.path("buckets").size()).isEqualTo(24);
        int reports = 0, help = 0, safe = 0;
        for (JsonNode b : tl.path("buckets")) {
            reports += b.path("newReports").asInt();
            help += b.path("needHelp").asInt();
            safe += b.path("safe").asInt();
        }
        assertThat(reports).isEqualTo(4);
        assertThat(help).isEqualTo(1);
        assertThat(safe).isEqualTo(2);
        assertThat(tl.path("events").size()).isEqualTo(2);
        assertThat(json.readTree(get("/api/panel/twin/timeline?hours=500", "test-key").body())
                .path("bucketMinutes").asInt()).isEqualTo(180);
    }

    private HttpResponse<String> send(String method, String path, String body, String key) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create("http://localhost:" + port + path))
                .header("Content-Type", "application/json")
                .method(method, body == null ? HttpRequest.BodyPublishers.noBody()
                        : HttpRequest.BodyPublishers.ofString(body, StandardCharsets.UTF_8));
        if (key != null) {
            b.header("X-Admin-Key", key);
        }
        return http.send(b.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private static JsonNode road(JsonNode roads, String id) {
        for (JsonNode r : roads) {
            if (id.equals(r.path("id").asString())) {
                return r;
            }
        }
        throw new AssertionError("yol yok: " + id);
    }

    @Test
    void manualRoadMarksOverrideAndCanBeCleared() throws Exception {
        String roadId = new TwinGeoData().roads().get(0).id();
        String body = "{\"roadId\":\"" + roadId + "\",\"kind\":\"CLOSED\",\"note\":\"Kazı çalışması\",\"hours\":6}";
        assertThat(send("POST", "/api/panel/twin/road-marks", body, null).statusCode()).isIn(401, 403);
        assertThat(send("POST", "/api/panel/twin/road-marks", body.replace("CLOSED", "LAVA"), "test-key")
                .statusCode()).isEqualTo(400);
        assertThat(send("POST", "/api/panel/twin/road-marks", body.replace(roadId, "w0"), "test-key")
                .statusCode()).isEqualTo(400);

        HttpResponse<String> created = send("POST", "/api/panel/twin/road-marks", body, "test-key");
        assertThat(created.statusCode()).isEqualTo(201);
        long markId = json.readTree(created.body()).path("id").asLong();
        assertThat(json.readTree(created.body()).path("expiresAt").isNull()).isFalse();

        JsonNode twin = json.readTree(get("/api/panel/twin", "test-key").body());
        JsonNode r = road(twin.path("roads"), roadId);
        assertThat(r.path("condition").asString()).isEqualTo("CLOSED");
        assertThat(r.path("traffic").asString()).isEqualTo("CLOSED");
        assertThat(r.path("conditionReasons").get(0).asString()).contains("Belediye kapattı", "Kazı çalışması");
        assertThat(r.path("mark").path("id").asLong()).isEqualTo(markId);
        assertThat(twin.path("summary").path("closedRoads").asInt()).isEqualTo(1);
        // vatandaş haritasında da görünür
        assertThat(road(json.readTree(get("/api/map/layers", null).body()).path("roads"), roadId)
                .path("condition").asString()).isEqualTo("CLOSED");
        assertThat(get("/api/panel/twin/road-marks", "test-key").body()).contains(roadId);

        // daha yeni işaret öncekini geçer
        send("POST", "/api/panel/twin/road-marks", body.replace("CLOSED", "ICE"), "test-key");
        assertThat(road(json.readTree(get("/api/panel/twin", "test-key").body()).path("roads"), roadId)
                .path("condition").asString()).isEqualTo("ICE");

        for (JsonNode m : json.readTree(get("/api/panel/twin/road-marks", "test-key").body())) {
            assertThat(send("DELETE", "/api/panel/twin/road-marks/" + m.path("id").asLong(), null, "test-key")
                    .statusCode()).isEqualTo(204);
        }
        assertThat(send("DELETE", "/api/panel/twin/road-marks/" + markId, null, "test-key").statusCode())
                .isEqualTo(404);
        JsonNode after = road(json.readTree(get("/api/panel/twin", "test-key").body()).path("roads"), roadId);
        assertThat(after.path("mark").isNull() || after.path("mark").isMissingNode()).isTrue();
        assertThat(after.path("condition").asString()).isNotEqualTo("CLOSED");
    }

    @Test
    void quakeSimulationEndpoint() throws Exception {
        String body = "{\"preset\":\"NAF_72_NIGHT\"}";
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create("http://localhost:" + port + "/api/panel/twin/simulate"))
                .header("Content-Type", "application/json").POST(HttpRequest.BodyPublishers.ofString(body));
        assertThat(http.send(b.build(), HttpResponse.BodyHandlers.ofString()).statusCode()).isIn(401, 403);
        HttpResponse<String> res = http.send(b.header("X-Admin-Key", "test-key").build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        assertThat(res.statusCode()).isEqualTo(200);
        JsonNode r = json.readTree(res.body());
        assertThat(r.path("modelStatus").asString()).isEqualTo("ILLUSTRATIVE_UNVALIDATED");
        assertThat(r.path("totals").path("shelterCapacity").isNull()).isTrue();
        assertThat(r.path("totals").path("shelterGap").isNull()).isTrue();
        assertThat(r.path("scenario").path("preset").asString()).isEqualTo("NAF_72_NIGHT");
        assertThat(r.path("neighborhoods").size()).isGreaterThan(30);
        assertThat(r.path("totals").path("trapped").asInt()).isPositive();
        assertThat(r.path("assemblyPoints").get(0).path("demand").asInt()).isPositive();

        HttpResponse<String> bad = http.send(HttpRequest.newBuilder(
                        URI.create("http://localhost:" + port + "/api/panel/twin/simulate"))
                .header("Content-Type", "application/json").header("X-Admin-Key", "test-key")
                .POST(HttpRequest.BodyPublishers.ofString("{\"magnitude\":12}")).build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        assertThat(bad.statusCode()).isEqualTo(400);
        assertThat(get("/api/panel/twin/scenarios", "test-key").body()).contains("ERZINCAN_1992");
    }

    @Test
    void publicLayersHaveNoPersonalData() throws Exception {
        HttpResponse<String> res = get("/api/map/layers", null);
        assertThat(res.statusCode()).isEqualTo(200);
        JsonNode m = json.readTree(res.body());
        assertThat(m.path("roads").size()).isGreaterThan(100);
        assertThat(m.path("reports").size()).isEqualTo(2); // çözülmüş olanlar yok
        assertThat(m.path("assemblyPoints").size()).isEqualTo(1);
        assertThat(res.body()).doesNotContain("gizli açıklama", "cihaz-", "helpPoints", "NEED_HELP");
    }
}
