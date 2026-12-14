package com.bonanzasoft.sehir.panel;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.ByteArrayOutputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.test.context.jdbc.SqlConfig;

/** Duyuru fotoğrafı uçtan uca, gerçek HTTP ile: yükle → göster → duyuruya bağla. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=jdbc:h2:mem:annimg;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa",
        "spring.datasource.password=",
        "spring.sql.init.mode=never",
        "spring.ai.google.genai.api-key=unset",
        "spring.ai.google.genai.embedding.api-key=unset",
        "spring.ai.model.chat=none",
        "spring.ai.model.embedding=none",
        "spring.ai.vectorstore.type=none",
        "app.admin-key=test-key",
        "app.uploads-dir=target/test-uploads"
})
@Sql(scripts = "/announcement-test-schema.sql", config = @SqlConfig(encoding = "UTF-8"),
        executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class AnnouncementImageHttpTest {

    private static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4};

    @Value("${local.server.port}")
    int port;

    private final HttpClient http = HttpClient.newHttpClient();

    @Test
    void uploadShowAndAttachToAnnouncement() throws Exception {
        // Anahtarsız yükleme reddedilir
        assertThat(upload(null, PNG).statusCode()).isIn(401, 403);
        // Fotoğraf olmayan dosya reddedilir
        assertThat(upload("test-key", "merhaba".getBytes(StandardCharsets.UTF_8)).statusCode()).isEqualTo(400);

        HttpResponse<String> up = upload("test-key", PNG);
        assertThat(up.statusCode()).isEqualTo(201);
        Matcher m = Pattern.compile("\"imageUrl\"\\s*:\\s*\"([^\"]+)\"").matcher(up.body());
        assertThat(m.find()).isTrue();
        String imageUrl = m.group(1);

        HttpResponse<byte[]> img = http.send(HttpRequest.newBuilder(url(imageUrl)).GET().build(),
                HttpResponse.BodyHandlers.ofByteArray());
        assertThat(img.statusCode()).isEqualTo(200);
        assertThat(img.headers().firstValue("Content-Type")).hasValueSatisfying(v -> assertThat(v).startsWith("image/png"));
        assertThat(img.body()).isEqualTo(PNG);

        String json = "{\"title\":\"Yol çalışması\",\"body\":\"Ana cadde kapalı.\",\"level\":\"INFO\",\"imageUrl\":\""
                + imageUrl + "\"}";
        HttpResponse<String> created = http.send(HttpRequest.newBuilder(url("/api/announcements"))
                        .header("Content-Type", "application/json")
                        .header("X-Admin-Key", "test-key")
                        .POST(HttpRequest.BodyPublishers.ofString(json, StandardCharsets.UTF_8)).build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        assertThat(created.statusCode()).isEqualTo(201);
        assertThat(created.body()).contains(imageUrl);

        String foreign = json.replace(imageUrl, "https://example.com/x.jpg");
        HttpResponse<String> rejected = http.send(HttpRequest.newBuilder(url("/api/announcements"))
                        .header("Content-Type", "application/json")
                        .header("X-Admin-Key", "test-key")
                        .POST(HttpRequest.BodyPublishers.ofString(foreign, StandardCharsets.UTF_8)).build(),
                HttpResponse.BodyHandlers.ofString());
        assertThat(rejected.statusCode()).isEqualTo(400);

        HttpResponse<String> list = http.send(HttpRequest.newBuilder(url("/api/announcements")).GET().build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        assertThat(list.body()).contains(imageUrl);

        assertThat(http.send(HttpRequest.newBuilder(url("/api/announcements/images/yok.jpg")).GET().build(),
                HttpResponse.BodyHandlers.discarding()).statusCode()).isEqualTo(404);
    }

    private URI url(String path) {
        return URI.create("http://localhost:" + port + path);
    }

    private HttpResponse<String> upload(String key, byte[] bytes) throws Exception {
        String boundary = "----panel" + System.nanoTime();
        ByteArrayOutputStream body = new ByteArrayOutputStream();
        body.write(("--" + boundary + "\r\nContent-Disposition: form-data; name=\"photo\"; filename=\"a.png\"\r\n"
                + "Content-Type: application/octet-stream\r\n\r\n").getBytes(StandardCharsets.UTF_8));
        body.write(bytes);
        body.write(("\r\n--" + boundary + "--\r\n").getBytes(StandardCharsets.UTF_8));
        HttpRequest.Builder req = HttpRequest.newBuilder(url("/api/announcements/images"))
                .header("Content-Type", "multipart/form-data; boundary=" + boundary)
                .POST(HttpRequest.BodyPublishers.ofByteArray(body.toByteArray()));
        if (key != null) {
            req.header("X-Admin-Key", key);
        }
        return http.send(req.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }
}
