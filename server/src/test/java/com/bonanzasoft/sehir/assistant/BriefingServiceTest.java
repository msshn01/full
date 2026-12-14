package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.assistant.briefing.BriefingDto;
import com.bonanzasoft.sehir.assistant.briefing.BriefingDto.Highlight;
import com.bonanzasoft.sehir.assistant.briefing.BriefingFact;
import com.bonanzasoft.sehir.assistant.briefing.BriefingFactSource;
import com.bonanzasoft.sehir.assistant.briefing.BriefingService;
import com.bonanzasoft.sehir.assistant.llm.LlmText;
import com.bonanzasoft.sehir.common.citymode.CityMode;
import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.common.citymode.CityModeService.CityStateDto;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.ObjectProvider;

class BriefingServiceTest {

    /** 14.12.2026 08:30 Türkiye saati */
    private static final Clock MORNING = Clock.fixed(Instant.parse("2026-12-14T05:30:00Z"), ZoneOffset.UTC);

    private final LlmText llm = mock(LlmText.class);
    private final CityModeService cityMode = mock(CityModeService.class);
    private final List<BriefingFact> facts = new ArrayList<>();

    @BeforeEach
    void setUp() {
        facts.clear();
        facts.add(new BriefingFact("REPORTS", "Şehirde çözüm bekleyen 5 ihbar var.", "Belediye ihbar kayıtları", 20));
        facts.add(new BriefingFact("ANNOUNCEMENT", "Su kesintisi: Fatih Mahallesi 10:00-14:00.", "Belediye duyuruları", 70));
        when(cityMode.current()).thenReturn(new CityStateDto(CityMode.NORMAL, null, Instant.now()));
    }

    @SuppressWarnings("unchecked")
    private BriefingService service(BriefingFactSource... extra) {
        List<BriefingFactSource> all = new ArrayList<>();
        all.add(() -> List.copyOf(facts));
        all.addAll(List.of(extra));
        ObjectProvider<BriefingFactSource> sources = mock(ObjectProvider.class);
        when(sources.orderedStream()).thenAnswer(i -> all.stream());
        ObjectProvider<Clock> clock = mock(ObjectProvider.class);
        when(clock.getIfAvailable(any())).thenReturn(MORNING);
        return new BriefingService(sources, cityMode, llm, new PromptLibrary(), clock);
    }

    @Test
    void llmSummaryIsCleanedAndCachedUntilFactsChange() {
        when(llm.generate(anyString(), anyString()))
                .thenReturn(Optional.of("Günaydın! **Bugün** Fatih Mahallesi'nde 10:00-14:00 arası su kesintisi var."));
        BriefingService service = service();

        BriefingDto first = service.today();
        BriefingDto second = service.today();

        assertThat(first.greeting()).isEqualTo("Günaydın");
        assertThat(first.summary()).isEqualTo("Bugün Fatih Mahallesi'nde 10:00-14:00 arası su kesintisi var.");
        assertThat(first.source()).isEqualTo("LLM");
        assertThat(first.highlights()).extracting(Highlight::kind).containsExactly("ANNOUNCEMENT", "REPORTS");
        assertThat(first.sources()).hasSize(2);
        assertThat(second.summary()).isEqualTo(first.summary());
        verify(llm, times(1)).generate(anyString(), contains("Su kesintisi"));

        facts.add(new BriefingFact("ANNOUNCEMENT", "Kar uyarısı: Sakaltutan geçidi kapalı.", "Belediye duyuruları", 70));
        service.today();
        verify(llm, times(2)).generate(anyString(), anyString());
    }

    @Test
    void fallsBackToRulesWhenLlmFailsAndSkipsBrokenSource() {
        when(llm.generate(anyString(), anyString())).thenReturn(Optional.empty());
        BriefingFactSource broken = () -> {
            throw new IllegalStateException("hava servisi kapalı");
        };

        BriefingDto dto = service(broken).today();

        assertThat(dto.source()).isEqualTo("RULES");
        assertThat(dto.summary()).startsWith("Su kesintisi").contains("5 ihbar");
    }

    @Test
    void crisisModeNeverCallsLlm() {
        when(cityMode.current()).thenReturn(new CityStateDto(CityMode.CRISIS, "Deprem! Toplanma alanlarına gidin.", Instant.now()));

        BriefingDto dto = service().today();

        assertThat(dto.mode()).isEqualTo("CRISIS");
        assertThat(dto.summary()).contains("kriz modu", "Deprem!", "112");
        verify(llm, never()).generate(anyString(), anyString());
    }

    @Test
    void emptyDayHasFriendlyTextWithoutLlm() {
        facts.clear();

        BriefingDto dto = service().today();

        assertThat(dto.summary()).contains("öne çıkan bir duyuru veya uyarı yok");
        assertThat(dto.highlights()).isEmpty();
        verify(llm, never()).generate(anyString(), anyString());
    }
}
