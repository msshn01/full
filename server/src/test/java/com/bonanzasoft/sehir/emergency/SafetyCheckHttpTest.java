package com.bonanzasoft.sehir.emergency;

import static org.assertj.core.api.Assertions.assertThat;
import java.net.URI;
import java.net.http.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.jdbc.Sql;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT, properties = {
        "spring.datasource.url=jdbc:h2:mem:safety_panel;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
        "spring.datasource.username=sa", "spring.datasource.password=", "spring.sql.init.mode=never",
        "spring.ai.google.genai.api-key=unset", "spring.ai.google.genai.embedding.api-key=unset",
        "spring.ai.model.chat=none", "spring.ai.model.embedding=none", "spring.ai.vectorstore.type=none",
        "app.admin-key=test-key"
})
@Sql(scripts = "/safety-test-schema.sql", executionPhase = Sql.ExecutionPhase.BEFORE_TEST_CLASS)
@Sql(statements = "DELETE FROM safety_checks")
class SafetyCheckHttpTest {
    @Value("${local.server.port}") int port;
    final HttpClient http = HttpClient.newHttpClient();

    @Test
    void meshMessageIsListedAndSafeReplacesActiveHelp() throws Exception {
        var created = post("mesh-ABC12345", """
                {"status":"NEED_HELP","lat":39.75,"lng":39.49,"needs":["ENKAZ","SU_GIDA","ENKAZ"]}
                """);
        assertThat(created.statusCode()).isEqualTo(201);
        assertThat(created.body()).contains("\"categories\":[\"RESCUE\",\"FOOD_WATER\"]");
        assertThat(get("?status=NEED_HELP", true).body()).contains("mesh-ABC12345", "ENKAZ", "39.75");
        assertThat(get("/summary", true).body()).contains("\"needHelp\":1", "\"ENKAZ\":1");
        assertThat(post("mesh-ABC12345", "{\"status\":\"SAFE\"}").statusCode()).isEqualTo(201);
        assertThat(get("?status=NEED_HELP", true).body()).isEqualTo("[]");
        assertThat(get("?status=SAFE", true).body()).contains("\"categories\":[]");
        assertThat(get("/summary", true).body()).contains("\"safe\":1", "\"needHelp\":0", "\"needs\":{}");
    }

    @Test
    void rejectsInvalidInputAndProtectsPersonalData() throws Exception {
        assertThat(post(null, "{\"status\":\"SAFE\"}").statusCode()).isEqualTo(400);
        assertThat(post("phone", "{\"status\":\"INVALID\"}").statusCode()).isEqualTo(400);
        assertThat(post("phone", "{\"status\":\"NEED_HELP\",\"lat\":91,\"lng\":0}").statusCode()).isEqualTo(400);
        assertThat(post("phone", "{\"status\":\"NEED_HELP\",\"lat\":39}").statusCode()).isEqualTo(400);
        assertThat(get("", false).statusCode()).isEqualTo(401);
        assertThat(get("/summary", false).statusCode()).isEqualTo(401);
        for (String query : new String[]{"?status=INVALID", "?limit=0", "?limit=501", "?offset=-1", "?limit=abc"}) {
            assertThat(get(query, true).statusCode()).isEqualTo(400);
        }
    }

    @Test
    void paginationAndSummaryIncludeDevicesWithoutLocation() throws Exception {
        post("first", "{\"status\":\"NEED_HELP\"}");
        post("second", "{\"status\":\"SAFE\"}");
        assertThat(get("?limit=1", true).body()).contains("second").doesNotContain("first");
        assertThat(get("?limit=1&offset=1", true).body()).contains("first").doesNotContain("second");
        assertThat(get("/summary", true).body()).contains("\"safe\":1", "\"needHelp\":1", "\"helpPoints\":[]");
    }

    HttpResponse<String> post(String device, String body) throws Exception {
        var request = HttpRequest.newBuilder(uri("")).header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body));
        if (device != null) request.header("X-Device-Id", device);
        return http.send(request.build(), HttpResponse.BodyHandlers.ofString());
    }

    HttpResponse<String> get(String suffix, boolean admin) throws Exception {
        var request = HttpRequest.newBuilder(uri(suffix)).GET();
        if (admin) request.header("X-Admin-Key", "test-key");
        return http.send(request.build(), HttpResponse.BodyHandlers.ofString());
    }

    URI uri(String suffix) { return URI.create("http://localhost:" + port + "/api/safety-checks" + suffix); }
}
