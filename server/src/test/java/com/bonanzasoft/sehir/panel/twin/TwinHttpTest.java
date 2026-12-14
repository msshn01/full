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
        // demo hava buzlu: yollar en az "buzlanma riski"; ihbar yakınındaki yol "ICE"
        assertThat(t.path("summary").path("icyRoads").asInt()).isGreaterThan(100);
        boolean confirmedIce = false;
        for (JsonNode r : t.path("roads")) {
            confirmedIce |= "ICE".equals(r.path("condition").asString());
        }
        assertThat(confirmedIce).isTrue();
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
    void quakeSimulationEndpoint() throws Exception {
        String body = "{\"preset\":\"NAF_72_NIGHT\"}";
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create("http://localhost:" + port + "/api/panel/twin/simulate"))
                .header("Content-Type", "application/json").POST(HttpRequest.BodyPublishers.ofString(body));
        assertThat(http.send(b.build(), HttpResponse.BodyHandlers.ofString()).statusCode()).isIn(401, 403);
        HttpResponse<String> res = http.send(b.header("X-Admin-Key", "test-key").build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        assertThat(res.statusCode()).isEqualTo(200);
        JsonNode r = json.readTree(res.body());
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
        assertThat(m.path("reports").size()).isEqualTo(2);
        assertThat(m.path("assemblyPoints").size()).isEqualTo(1);
        assertThat(res.body()).doesNotContain("gizli açıklama", "cihaz-", "helpPoints", "NEED_HELP");
    }
}
