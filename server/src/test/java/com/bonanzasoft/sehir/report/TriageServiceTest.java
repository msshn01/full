package com.bonanzasoft.sehir.report;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.assistant.llm.LlmText;
import com.bonanzasoft.sehir.report.Classification.Source;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.Test;

/** Triyaj zinciri: model → LLM → yedek. */
class TriageServiceTest {

    private final TriageClient model = mock(TriageClient.class);
    private final LlmText llm = mock(LlmText.class);
    private final TriageService service = new TriageService(model, new LlmClassifier(llm));

    private void modelSays(ReportCategory c, int urgency, double confidence, String... reasons) {
        when(model.classify(anyString(), any(), any(), anyBoolean())).thenReturn(Optional.of(
                new Classification(c, urgency, c.department(), confidence, Source.MODEL, List.of(reasons))));
    }

    private void llmSays(String reply) {
        when(llm.available()).thenReturn(true);
        when(llm.generate(anyString(), anyString())).thenReturn(Optional.ofNullable(reply));
    }

    @Test
    void confidentModelWinsAndLlmIsNotAsked() {
        modelSays(ReportCategory.AYDINLATMA, 2, 0.6);
        llmSays("{\"category\":\"TRAFIK\",\"urgency\":3}");
        assertThat(service.classify("lamba yanmıyor", null, null, false).source()).isEqualTo(Source.MODEL);
        verify(llm, never()).generate(anyString(), anyString());
    }

    @Test
    void unsureModelFallsBackToLlm() {
        modelSays(ReportCategory.YANGIN, 5, 0.24);
        llmSays("```json\n{\"category\":\"ALTYAPI_YOL\",\"urgency\":4}\n```");
        Classification c = service.classify("Fırtınada çatı uçtu yola düştü", null, null, false);
        assertThat(c.source()).isEqualTo(Source.LLM);
        assertThat(c.category()).isEqualTo(ReportCategory.ALTYAPI_YOL);
        assertThat(c.urgency()).isEqualTo(4);
        assertThat(c.department()).isEqualTo("Belediye - Fen İşleri");
    }

    @Test
    void llmCannotLowerLifeThreateningUrgency() {
        modelSays(ReportCategory.AYDINLATMA, 5, 0.4, "Hayati tehlike: sarkan (en az 5)");
        llmSays("{\"category\":\"AYDINLATMA\",\"urgency\":2}");
        assertThat(service.classify("sarkan kablo", null, null, false).urgency()).isEqualTo(5);
    }

    @Test
    void invalidLlmAnswersAreIgnored() {
        modelSays(ReportCategory.TRAFIK, 3, 0.5);
        for (String bad : new String[] {"bilmiyorum", "{\"category\":\"UYDURMA\",\"urgency\":3}",
                "{\"category\":\"TRAFIK\",\"urgency\":9}", "{bozuk}", "{\"category\":\"ENKAZ\",\"urgency\":5}"}) {
            llmSays(bad);
            assertThat(service.classify("kavşak", null, null, false).source()).as(bad).isEqualTo(Source.MODEL);
        }
    }

    @Test
    void rulesAnswerWhenEverythingIsDown() {
        when(model.classify(anyString(), any(), any(), anyBoolean())).thenReturn(Optional.empty());
        Classification c = service.classify("Sokak LAMBASI yanmıyor, çok karanlık", null, null, false);
        assertThat(c.source()).isEqualTo(Source.RULES);
        assertThat(c.category()).isEqualTo(ReportCategory.AYDINLATMA);
        assertThat(c.confidence()).isLessThan(TriageService.MIN_CONFIDENCE);

        assertThat(service.classify("asdf", null, null, false).category()).isEqualTo(ReportCategory.DIGER);
        assertThat(service.classify("Enkaz altında mahsur kaldık", null, null, true))
                .extracting(Classification::category, Classification::urgency)
                .containsExactly(ReportCategory.ENKAZ, 5);
        assertThat(service.classify("Parkta BIÇAKLI kavga", null, null, false).urgency()).isEqualTo(5);
        // "kanalizasyon" içindeki "kan" ve "bakımsız" içindeki "akım" aciliyeti yükseltmez
        assertThat(service.classify("kanalizasyon kokuyor", null, null, false).urgency()).isEqualTo(3);
    }
}
