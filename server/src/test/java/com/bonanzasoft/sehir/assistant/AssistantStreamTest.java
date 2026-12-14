package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.request;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Action;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.ChatResponse;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import java.util.function.Consumer;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;

/** Akışlı sohbet ucu: parçalar "delta", tam cevap "done" olayıyla, bu sırayla gider. */
class AssistantStreamTest {

    @Test
    @SuppressWarnings("unchecked")
    void streamsDeltasThenFullResponse() throws Exception {
        AssistantService service = mock(AssistantService.class);
        when(service.chatStream(any(), any())).thenAnswer(inv -> {
            Consumer<String> onDelta = inv.getArgument(1);
            onDelta.accept("Deprem anında ");
            onDelta.accept("çök, kapan, tutun.");
            return new ChatResponse("Deprem anında çök, kapan, tutun.",
                    List.of(new Source("Deprem rehberi", null, "14.12.2026")),
                    List.of(new Action("CALL", "112'yi ara", Map.of("number", "112"))), "NORMAL", false);
        });
        MockMvc mvc = MockMvcBuilders.standaloneSetup(new AssistantController(service, mock(com.bonanzasoft.sehir.assistant.llm.ChatModels.class))).build();

        MvcResult started = mvc.perform(post("/api/assistant/chat/stream")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"messages\":[{\"role\":\"user\",\"content\":\"Deprem olursa?\"}]}"))
                .andExpect(request().asyncStarted())
                .andReturn();
        started.getAsyncResult(5_000);
        String body = started.getResponse().getContentAsString(StandardCharsets.UTF_8);

        assertThat(started.getResponse().getContentType()).startsWith("text/event-stream");
        int first = body.indexOf("event:delta");
        int done = body.indexOf("event:done");
        assertThat(first).isNotNegative();
        assertThat(done).isGreaterThan(first);
        assertThat(body).contains("{\"text\":\"Deprem anında \"}", "{\"text\":\"çök, kapan, tutun.\"}");
        assertThat(body.substring(done)).contains("\"reply\":\"Deprem anında çök, kapan, tutun.\"",
                "\"title\":\"Deprem rehberi\"", "\"number\":\"112\"");
    }
}
