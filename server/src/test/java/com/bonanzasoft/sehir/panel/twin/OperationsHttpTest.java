package com.bonanzasoft.sehir.panel.twin;

import static org.assertj.core.api.Assertions.*;
import java.net.URI;
import java.net.http.*;
import java.time.Instant;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.jdbc.*;
import tools.jackson.databind.json.JsonMapper;

@SpringBootTest(webEnvironment=SpringBootTest.WebEnvironment.RANDOM_PORT, properties={
    "spring.datasource.url=jdbc:h2:mem:operations;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1",
    "spring.datasource.username=sa", "spring.datasource.password=", "spring.sql.init.mode=never",
    "spring.ai.google.genai.api-key=unset", "spring.ai.google.genai.embedding.api-key=unset",
    "spring.ai.model.chat=none", "spring.ai.model.embedding=none", "spring.ai.vectorstore.type=none",
    "app.admin-key=test-key", "app.twin.demo-weather=icy"
})
@Sql(scripts="/twin-test-data.sql",config=@SqlConfig(encoding="UTF-8"),executionPhase=Sql.ExecutionPhase.BEFORE_TEST_CLASS)
class OperationsHttpTest {
    @Value("${local.server.port}") int port;
    final HttpClient http=HttpClient.newHttpClient();
    final JsonMapper json=JsonMapper.builder().build();
    HttpResponse<String> call(String path,String body,boolean admin) throws Exception {
        var builder=HttpRequest.newBuilder(URI.create("http://localhost:"+port+path));
        if(admin) builder.header("X-Admin-Key","test-key");
        if(body==null) builder.GET(); else builder.header("Content-Type","application/json").POST(HttpRequest.BodyPublishers.ofString(body));
        return http.send(builder.build(),HttpResponse.BodyHandlers.ofString());
    }
    @Test void demoEndToEndAndAllMutationsRequireAdmin() throws Exception {
        assertThat(call("/api/panel/operations",null,false).statusCode()).isIn(401,403);
        for (String action : new String[]{"demo/reset","transit/approve","transit/count","assembly/count","transit/reset"})
            assertThat(call("/api/panel/operations/"+action,"{}",false).statusCode()).isIn(401,403);
        assertThat(call("/api/panel/operations/demo/reset","{}",true).statusCode()).isEqualTo(200);
        var dashboard=call("/api/panel/operations?demo=true",null,true);
        assertThat(dashboard.statusCode()).isEqualTo(200);
        var root=json.readTree(dashboard.body());
        assertThat(root.path("salting").size()).isEqualTo(3);
        assertThat(root.path("incidents").get(0).path("recurring").asBoolean()).isTrue();
        assertThat(root.path("assembly").path("transfers").size()).isEqualTo(2);
        String approval="{\"stopId\":\"university\",\"busId\":\"DEMO-01\",\"demo\":true}";
        assertThat(call("/api/panel/operations/transit/approve",approval,true).statusCode()).isEqualTo(200);
        var publicData=call("/api/transit/operations?demo=true",null,false);
        assertThat(publicData.statusCode()).isEqualTo(200);
        assertThat(publicData.body()).contains("SIMULATED_FLEET","APPROVED").doesNotContain("description","deviceId","reportIds","helpPoints");
        assertThat(call("/api/panel/operations/assembly/count","{\"areaId\":9002,\"people\":80,\"demo\":true}",true).statusCode()).isEqualTo(200);
        var updated=json.readTree(call("/api/panel/operations?demo=true",null,true).body());
        assertThat(updated.path("assembly").path("unassigned").asInt()).isEqualTo(30);
    }
    @Test void observedCountFlowsToPublicProjectionWithoutFakingFleet() throws Exception {
        String count="{\"stopId\":\"hospital\",\"people\":37,\"source\":\"VIDEO\",\"observedAt\":\""+Instant.now()+"\"}";
        assertThat(call("/api/panel/operations/transit/count",count,true).statusCode()).isEqualTo(200);
        var data=json.readTree(call("/api/transit/operations",null,false).body());
        assertThat(data.path("source").asString()).isEqualTo("SIMULATED_FLEET");
        assertThat(data.path("stops").get(2).path("waiting").asInt()).isEqualTo(37);
        assertThat(data.path("stops").get(2).path("countSource").asString()).isEqualTo("VIDEO");
        assertThat(call("/api/panel/operations/transit/count",count.replace("37","-1"),true).statusCode()).isEqualTo(400);
        assertThat(call("/api/panel/operations/transit/approve","{\"stopId\":\"missing\",\"busId\":\"DEMO-01\"}",true).statusCode()).isEqualTo(404);
        var current=json.readTree(call("/api/panel/operations",null,true).body());
        assertThat(current.path("demo").asBoolean()).isFalse();
        assertThat(current.path("assembly").path("areas").get(0).path("status").asString()).isEqualTo("UNKNOWN");
    }
}
