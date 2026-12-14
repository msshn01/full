package com.bonanzasoft.sehir.emergency;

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
import tools.jackson.databind.ObjectMapper;

/** Acil durum uçları uçtan uca: güvendeyim / yardım bildirimleri (uygulama + LoRa MERKEZ kartı) ve toplanma alanları. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=jdbc:h2:mem:safety;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.sql.init.mode=never",
        "spring.ai.google.genai.api-key=unset",
        "spring.ai.google.genai.embedding.api-key=unset",
        "spring.ai.model.chat=none",
        "spring.ai.model.embedding=none",
        "spring.ai.vectorstore.type=none",
        "app.admin-key=test-key"
})
@Sql(scripts = "/safety-test-schema.sql", config = @SqlConfig(encoding = "UTF-8"),
        executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class EmergencyHttpTest {

    @Value("${local.server.port}")
    int port;

    private final HttpClient http = HttpClient.newHttpClient();
    private final ObjectMapper json = new ObjectMapper();

    @Test
    void appAndMeshReportsShowUpInSummary() throws Exception {
        // Eksik / hatalı istekler
        assertThat(post(null, "{\"status\":\"SAFE\"}").statusCode()).isEqualTo(400);
        assertThat(post("app-1", "{\"status\":\"BELKI\"}").statusCode()).isEqualTo(400);
        assertThat(post("app-1", "").statusCode()).isEqualTo(400);

        // Uygulama: Fatih yakınında güvende
        HttpResponse<String> safe = post("app-1", "{\"status\":\"SAFE\",\"lat\":39.751,\"lng\":39.491,\"needs\":[]}");
        assertThat(safe.statusCode()).isEqualTo(201);
        assertThat(json.readTree(safe.body()).get("status").asString()).isEqualTo("SAFE");

        // MERKEZ kartı, gateway.c'nin gönderdiği biçimde: kart adlarıyla ihtiyaçlar
        HttpResponse<String> mesh = post("mesh-0A1B2C3D",
                "{\"status\":\"NEED_HELP\",\"lat\":39.74990,\"lng\":39.49010,\"needs\":[\"MAHSUR\",\"SU\",\"YARALI\",\"BEBEK\"]}");
        assertThat(mesh.statusCode()).isEqualTo(201);
        JsonNode saved = json.readTree(mesh.body());
        assertThat(saved.get("needs").toString()).isEqualTo("[\"ENKAZ\",\"SU_GIDA\",\"YARALI\",\"BEBEK\"]");
        assertThat(saved.has("deviceId")).isFalse();

        // Konumu olmayan kart kaydı (0,0) konumsuz sayılır
        HttpResponse<String> noGps = post("mesh-99999999", "{\"status\":\"NEED_HELP\",\"lat\":0.00000,\"lng\":0.00000,\"needs\":[\"ILAC\"]}");
        assertThat(json.readTree(noGps.body()).get("lat").isNull()).isTrue();

        // Önce yardım isteyip sonra güvende diyen: güvende sayılır
        post("app-2", "{\"status\":\"NEED_HELP\",\"lat\":39.731,\"lng\":39.511,\"needs\":[\"GAZ\"]}");
        post("app-2", "{\"status\":\"SAFE\",\"lat\":39.731,\"lng\":39.511,\"needs\":[\"GAZ\"]}");

        // Özet yönetici anahtarı ister
        assertThat(get("/api/safety-checks/summary", null).statusCode()).isIn(401, 403);
        HttpResponse<String> res = get("/api/safety-checks/summary", "test-key");
        assertThat(res.statusCode()).isEqualTo(200);
        JsonNode s = json.readTree(res.body());
        assertThat(s.get("safe").asInt()).isEqualTo(2);
        assertThat(s.get("needHelp").asInt()).isEqualTo(2);
        assertThat(s.get("total").asInt()).isEqualTo(4);
        assertThat(s.get("needs").get("ENKAZ").asInt()).isEqualTo(1);
        assertThat(s.get("needs").get("ILAC_SAGLIK").asInt()).isEqualTo(1);
        assertThat(s.get("needs").has("GAZ_KACAGI")).isFalse();

        // Haritada sadece konumu olan yardım noktası, kart kaynaklı işaretli
        assertThat(s.get("helpPoints").size()).isEqualTo(1);
        assertThat(s.get("helpPoints").get(0).get("mesh").asBoolean()).isTrue();

        // Bölgeler: en çok yardım bekleyen önce
        JsonNode regions = s.get("regions");
        assertThat(regions.get(0).get("name").asString()).isIn("Fatih", "Konum yok");
        assertThat(regions.toString()).contains("\"name\":\"Fatih\",\"safe\":1,\"needHelp\":1");
        assertThat(regions.toString()).contains("\"name\":\"Kazım Karabekir\",\"safe\":1,\"needHelp\":0");
        assertThat(regions.toString()).contains("\"name\":\"Konum yok\",\"safe\":0,\"needHelp\":1");

        // Aynı kişi uygulamadan (internetle) "güvendeyim" der: meshId ile kart kaydının yerine geçer, çift sayılmaz
        assertThat(post("app-9", "{\"status\":\"SAFE\",\"meshId\":\"0a1b2c3d\"}").statusCode()).isEqualTo(201);
        JsonNode after = json.readTree(get("/api/safety-checks/summary", "test-key").body());
        assertThat(after.get("safe").asInt()).isEqualTo(3);
        assertThat(after.get("needHelp").asInt()).isEqualTo(1);
        assertThat(after.get("total").asInt()).isEqualTo(4);
    }

    @Test
    void nearestAssemblyPointsAreSortedByDistance() throws Exception {
        HttpResponse<String> res = get("/api/assembly-points?lat=39.7305&lng=39.5105", null);
        assertThat(res.statusCode()).isEqualTo(200);
        JsonNode list = json.readTree(res.body());
        assertThat(list.size()).isEqualTo(2);
        assertThat(list.get(0).get("name").asString()).isEqualTo("Kazım Karabekir Meydanı");
        assertThat(list.get(0).get("distanceKm").asDouble()).isLessThan(0.2);
        assertThat(list.get(1).get("distanceKm").asDouble()).isGreaterThan(2.0);
        assertThat(list.get(0).get("directionsUrl").asString())
                .startsWith("https://www.google.com/maps/dir/?api=1&destination=39.730000,39.510000");

        // Konumsuz: tüm alanlar, mesafesiz
        JsonNode all = json.readTree(get("/api/assembly-points", null).body());
        assertThat(all.size()).isEqualTo(2);
        assertThat(all.get(0).get("distanceKm").isNull()).isTrue();
        assertThat(json.readTree(get("/api/assembly-points?lat=39.73&lng=39.51&limit=1", null).body()).size())
                .isEqualTo(1);
    }

    private HttpResponse<String> post(String deviceId, String body) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(url("/api/safety-checks"))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body, StandardCharsets.UTF_8));
        if (deviceId != null) b.header("X-Device-Id", deviceId);
        return http.send(b.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private HttpResponse<String> get(String path, String adminKey) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(url(path)).GET();
        if (adminKey != null) b.header("X-Admin-Key", adminKey);
        return http.send(b.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private URI url(String path) {
        return URI.create("http://localhost:" + port + path);
    }
}
