package com.bonanzasoft.sehir.report;

import static org.assertj.core.api.Assertions.assertThat;

import com.sun.net.httpserver.HttpServer;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpRequest.BodyPublishers;
import java.net.http.HttpResponse;
import java.net.http.HttpResponse.BodyHandlers;
import java.nio.charset.StandardCharsets;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.test.context.jdbc.SqlConfig;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** İhbar uçları uçtan uca, gerçek HTTP ve sahte triyaj servisiyle. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=jdbc:h2:mem:reports;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.sql.init.mode=never",
        "spring.ai.google.genai.api-key=unset",
        "spring.ai.google.genai.embedding.api-key=unset",
        "spring.ai.model.chat=none",
        "spring.ai.model.embedding=none",
        "spring.ai.vectorstore.type=none",
        "spring.ai.ollama.base-url=http://localhost:1",
        "app.admin-key=test-key",
        "app.uploads-dir=target/test-uploads"
})
@Sql(scripts = "/local-demo-data.sql", config = @SqlConfig(encoding = "UTF-8"),
        executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class ReportHttpTest {

    private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4};
    private static final JsonMapper MAPPER = JsonMapper.builder().build();
    private static HttpServer triage;
    private static volatile String triageRequest;

    @Value("${local.server.port}")
    int port;

    private final HttpClient http = HttpClient.newHttpClient();

    @DynamicPropertySource
    static void triageUrl(DynamicPropertyRegistry registry) throws IOException {
        triage = HttpServer.create(new InetSocketAddress("localhost", 0), 0);
        triage.createContext("/triage", ex -> {
            triageRequest = new String(ex.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
            byte[] body = ("{\"category\":\"ALTYAPI_YOL\",\"urgency\":3,\"department\":\"x\",\"confidence\":0.85,"
                    + "\"reasons\":[\"Model tahmini\"]}").getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().add("Content-Type", "application/json");
            ex.sendResponseHeaders(200, body.length);
            ex.getResponseBody().write(body);
            ex.close();
        });
        triage.start();
        registry.add("app.triage-url", () -> "http://localhost:" + triage.getAddress().getPort());
    }

    @AfterAll
    static void stop() {
        triage.stop(0);
    }

    @Test
    void createListAndTrack() throws Exception {
        String data = "{\"type\":\"IHBAR\",\"description\":\"Yolda büyük çukur var, şişe döküldü\",\"lat\":39.76210,"
                + "\"lng\":39.47630,\"urgency\":5,\"bilinmeyen\":1}";
        HttpResponse<String> res = create(data, true, PNG, "cihaz-1");
        assertThat(res.statusCode()).isEqualTo(201);
        JsonNode r = MAPPER.readTree(res.body());
        long id = r.path("id").asLong();
        assertThat(id).isPositive();
        assertThat(r.path("category").asString()).isEqualTo("ALTYAPI_YOL");
        assertThat(r.path("urgency").asInt()).as("istemcinin aciliyeti yok sayılır").isEqualTo(3);
        assertThat(r.path("department").asString()).isEqualTo("Belediye - Fen İşleri");
        assertThat(r.path("confidence").asDouble()).isEqualTo(0.85);
        assertThat(r.path("classificationSource").asString()).isEqualTo("MODEL");
        assertThat(r.path("neighborhood").asString()).isNotBlank();
        assertThat(r.path("description").asString()).isEqualTo("Yolda büyük çukur var, şişe döküldü");
        assertThat(triageRequest).contains("şişe").contains("\"mode\":\"NORMAL\"");

        // Fotoğraf tam adresle gelir ve açılır
        String photoUrl = r.path("photoUrl").asString();
        assertThat(photoUrl).startsWith("http://localhost:" + port + "/api/reports/photos/");
        HttpResponse<byte[]> img = http.send(HttpRequest.newBuilder(URI.create(photoUrl)).build(), BodyHandlers.ofByteArray());
        assertThat(img.body()).isEqualTo(PNG);

        // Sahibi ve panel her şeyi görür, başkası açıklamayı ve fotoğrafı görmez
        assertThat(get("/api/reports?mine=true", "cihaz-1", null).size()).isEqualTo(1);
        assertThat(get("/api/reports/" + id, null, "test-key").path("description").asString()).contains("çukur");
        JsonNode other = get("/api/reports/" + id, "cihaz-2", null);
        assertThat(other.path("description").isNull()).isTrue();
        assertThat(other.path("photoUrl").isNull()).isTrue();
        assertThat(get("/api/reports/" + id, "cihaz-2", "yanlis").path("description").isNull()).isTrue();
        assertThat(get("/api/reports", null, "test-key").size()).isGreaterThan(10);

        // Yakındakiler: mesafeye göre sıralı, uzaktan boş
        assertThat(get("/api/reports?near=39.76210,39.47630&radius=50", null, null).findValuesAsString("id"))
                .contains(String.valueOf(id));
        assertThat(get("/api/reports?near=41.0,29.0", null, null).size()).isZero();

        // Destek: cihaz başına bir kez, kendi ihbarı sayılmaz
        assertThat(support(id, "cihaz-1").path("supportCount").asInt()).isZero();
        assertThat(support(id, "cihaz-2").path("supportCount").asInt()).isEqualTo(1);
        assertThat(support(id, "cihaz-2").path("supportCount").asInt()).isEqualTo(1);

        // Durum: sadece panel
        assertThat(status(id, "IN_PROGRESS", null).statusCode()).isEqualTo(401);
        assertThat(status(id, "UYDURMA", "test-key").statusCode()).isEqualTo(400);
        assertThat(status(999999, "RESOLVED", "test-key").statusCode()).isEqualTo(404);
        assertThat(status(id, "in_progress", "test-key").statusCode()).isEqualTo(200);
        assertThat(get("/api/reports?mine=true&status=IN_PROGRESS", "cihaz-1", null).size()).isEqualTo(1);
    }

    @Test
    void sameProblemIsOneJobButEveryoneKeepsTheirReport() throws Exception {
        long first = createdId("ALTYAPI_YOL", "Çukur var", 39.7000, 39.4000, "komsu-1");
        long second = createdId("ALTYAPI_YOL", "Koca çukur, lastiğim patladı", 39.7002, 39.4000, "komsu-2"); // ~22 m
        createdId("ALTYAPI_YOL", "Çukur hâlâ duruyor", 39.7000, 39.4000, "komsu-1"); // aynı kişi iki kez sayılmaz
        createdId("ALTYAPI_YOL", "Başka çukur", 39.7020, 39.4000, "komsu-3"); // ~220 m: ayrı iş
        createdId("COP_CEVRE", "Çöp birikti", 39.7000, 39.4000, "komsu-3"); // başka sorun
        String near = "/api/reports?near=39.7,39.4&radius=100&category=ALTYAPI_YOL";

        JsonNode panel = get(near, null, "test-key");
        assertThat(panel.size()).isEqualTo(1);
        assertThat(panel.get(0).path("id").asLong()).isEqualTo(first);
        assertThat(panel.get(0).path("supportCount").asInt()).isEqualTo(1);
        assertThat(panel.get(0).path("description").asString()).contains("Çukur var", "lastiğim patladı");

        // Vatandaş başkasının yazdığını görmez, ilk bildiren bile; ama kendi ihbarını ve sayıyı görür
        assertThat(get(near, "komsu-1", null).get(0).path("description").asString()).isEqualTo("Çukur var");
        assertThat(get(near, "komsu-3", null).get(0).path("description").isNull()).isTrue();
        JsonNode mine = get("/api/reports?mine=true", "komsu-2", null);
        assertThat(mine.size()).isEqualTo(1);
        assertThat(mine.get(0).path("id").asLong()).isEqualTo(second);
        assertThat(mine.get(0).path("supportCount").asInt()).isEqualTo(1);

        // Zaten bildiren destekleyemez, yeni kişi bir kez destekler
        assertThat(support(first, "komsu-2").path("supportCount").asInt()).isEqualTo(1);
        assertThat(support(first, "komsu-4").path("supportCount").asInt()).isEqualTo(2);
        assertThat(support(second, "komsu-4").path("supportCount").asInt()).isEqualTo(2);

        // Durum hepsinde birlikte değişir, sonradan gelen bildirim de aynı işe katılır
        assertThat(status(first, "IN_PROGRESS", "test-key").statusCode()).isEqualTo(200);
        assertThat(get("/api/reports/" + second, "komsu-2", null).path("status").asString()).isEqualTo("IN_PROGRESS");
        createdId("ALTYAPI_YOL", "Burada çukur var", 39.7001, 39.4000, "komsu-5");
        JsonNode later = get(near, null, "test-key");
        assertThat(later.size()).isEqualTo(1);
        assertThat(later.get(0).path("status").asString()).isEqualTo("IN_PROGRESS");
        assertThat(later.get(0).path("supportCount").asInt()).isEqualTo(3);
    }

    @Test
    void dangerousAndPersonalReportsAreNeverHidden() throws Exception {
        createdId("AYDINLATMA", "Lamba yanmıyor", 39.6000, 39.3000, "a");
        createdId("AYDINLATMA", "Teller yerde, kablo koptu", 39.6000, 39.3000, "b");
        createdId("YARALI", "Yaralı var", 39.6000, 39.3000, "a");
        createdId("YARALI", "Kardeşim yaralı", 39.6000, 39.3000, "b");
        createdId("SOSYAL_YARDIM", "Market alışverişi", 39.6000, 39.3000, "a");
        createdId("SOSYAL_YARDIM", "Kar küreme", 39.6000, 39.3000, "b");
        assertThat(get("/api/reports?near=39.6,39.3&radius=100", null, "test-key").size()).isEqualTo(6);

        // Konumsuz ihbarlar merkezde durur ama aynı yerde sayılmaz
        int before = get("/api/reports?category=GURULTU", null, "test-key").size();
        create("{\"category\":\"GURULTU\",\"description\":\"gürültü\"}", true, null, "a");
        create("{\"category\":\"GURULTU\",\"description\":\"gürültü\"}", true, null, "b");
        assertThat(get("/api/reports?category=GURULTU", null, "test-key").size()).isEqualTo(before + 2);
    }

    @Test
    void userCategoryWinsAndPlainFormFieldWorks() throws Exception {
        // app/ istemcisi data'yı düz form alanı olarak yollar; konum izni yok
        HttpResponse<String> res = create("{\"category\":\"AYDINLATMA\",\"description\":\"Işık söndü\"}", false, null, "cihaz-3");
        assertThat(res.statusCode()).isEqualTo(201);
        JsonNode r = MAPPER.readTree(res.body());
        assertThat(r.path("description").asString()).isEqualTo("Işık söndü");
        assertThat(r.path("category").asString()).isEqualTo("AYDINLATMA");
        assertThat(r.path("classificationSource").asString()).isEqualTo("USER");
        assertThat(r.path("type").asString()).isEqualTo("IHBAR");
        assertThat(r.path("neighborhood").asString()).isEqualTo("Konum belirtilmedi");

        // Acil durum ekranı açıklamasız, sadece kategoriyle gönderebilir
        JsonNode sos = MAPPER.readTree(create("{\"type\":\"ACIL\",\"category\":\"ENKAZ\"}", true, null, "cihaz-3").body());
        assertThat(sos.path("urgency").asInt()).isEqualTo(5);
        assertThat(sos.path("department").asString()).isEqualTo("AFAD - Arama Kurtarma");
    }

    @Test
    void badInputIsRejectedWith400() throws Exception {
        assertThat(create("{}", true, null, "c").statusCode()).isEqualTo(400);
        assertThat(create("bozuk", true, null, "c").statusCode()).isEqualTo(400);
        assertThat(create(null, true, PNG, "c").statusCode()).isEqualTo(400);
        assertThat(create("{\"category\":\"YOK\"}", true, null, "c").statusCode()).isEqualTo(400);
        assertThat(create("{\"description\":\"çukur\",\"lat\":500,\"lng\":1}", true, null, "c").statusCode()).isEqualTo(400);
        assertThat(create("{\"description\":\"çukur var\"}", true, "merhaba dünya".getBytes(StandardCharsets.UTF_8), "c")
                .statusCode()).isEqualTo(400);
        for (String path : new String[] {"?mine=true", "?near=abc", "?status=X", "?limit=x"}) {
            assertThat(send(HttpRequest.newBuilder(url("/api/reports" + path))).statusCode()).as(path).isEqualTo(400);
        }
        assertThat(send(HttpRequest.newBuilder(url("/api/reports/photos/..%5Cx.png"))).statusCode()).isIn(400, 404);
    }

    @Test
    void classifyReturnsContractFields() throws Exception {
        HttpResponse<String> res = classify("{\"text\":\"çukur var\"}");
        assertThat(res.statusCode()).isEqualTo(200);
        JsonNode c = MAPPER.readTree(res.body());
        assertThat(c.path("category").asString()).isEqualTo("ALTYAPI_YOL");
        assertThat(c.path("source").asString()).isEqualTo("MODEL");
        assertThat(c.path("reasons").size()).isEqualTo(1);
        assertThat(classify("{\"text\":\" \"}").statusCode()).isEqualTo(400);
        assertThat(classify("bozuk").statusCode()).isEqualTo(400);
        classify("{\"text\":\"yardım\",\"type\":\"ACIL\"}");
        assertThat(triageRequest).contains("\"mode\":\"CRISIS\"");
    }

    // --- yardımcılar ---

    private long createdId(String category, String text, double lat, double lng, String device) throws Exception {
        HttpResponse<String> res = create("{\"category\":\"" + category + "\",\"description\":\"" + text
                + "\",\"lat\":" + lat + ",\"lng\":" + lng + "}", true, null, device);
        assertThat(res.statusCode()).isEqualTo(201);
        return MAPPER.readTree(res.body()).path("id").asLong();
    }

    private HttpResponse<String> classify(String json) throws Exception {
        return send(HttpRequest.newBuilder(url("/api/reports/classify")).header("Content-Type", "application/json")
                .POST(BodyPublishers.ofString(json)));
    }

    private JsonNode support(long id, String device) throws Exception {
        return MAPPER.readTree(send(HttpRequest.newBuilder(url("/api/reports/" + id + "/support"))
                .header("X-Device-Id", device).POST(BodyPublishers.noBody())).body());
    }

    private HttpResponse<String> status(long id, String status, String key) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(url("/api/reports/" + id + "/status"))
                .header("Content-Type", "application/json")
                .method("PATCH", BodyPublishers.ofString("{\"status\":\"" + status + "\"}"));
        return send(key == null ? b : b.header("X-Admin-Key", key));
    }

    private JsonNode get(String path, String device, String key) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder(url(path));
        if (device != null) {
            b.header("X-Device-Id", device);
        }
        if (key != null) {
            b.header("X-Admin-Key", key);
        }
        HttpResponse<String> res = send(b);
        assertThat(res.statusCode()).as(path).isEqualTo(200);
        assertThat(res.body()).doesNotContain("deviceId");
        return MAPPER.readTree(res.body());
    }

    private HttpResponse<String> create(String data, boolean jsonPart, byte[] photo, String device) throws Exception {
        ByteArrayOutputStream body = new ByteArrayOutputStream();
        if (data != null) {
            body.writeBytes(("--sinir\r\nContent-Disposition: form-data; name=\"data\""
                    + (jsonPart ? "\r\nContent-Type: application/json; charset=utf-8" : "")
                    + "\r\n\r\n" + data + "\r\n").getBytes(StandardCharsets.UTF_8));
        }
        if (photo != null) {
            body.writeBytes(("--sinir\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"a.png\"\r\n"
                    + "Content-Type: image/png\r\n\r\n").getBytes(StandardCharsets.UTF_8));
            body.writeBytes(photo);
            body.writeBytes("\r\n".getBytes(StandardCharsets.UTF_8));
        }
        body.writeBytes("--sinir--\r\n".getBytes(StandardCharsets.UTF_8));
        return send(HttpRequest.newBuilder(url("/api/reports")).header("X-Device-Id", device)
                .header("Content-Type", "multipart/form-data; boundary=sinir")
                .POST(BodyPublishers.ofByteArray(body.toByteArray())));
    }

    private HttpResponse<String> send(HttpRequest.Builder b) throws Exception {
        return http.send(b.build(), BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private URI url(String path) {
        return URI.create("http://localhost:" + port + path);
    }
}
