package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;

import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Action;
import com.bonanzasoft.sehir.assistant.tools.NavigationTools;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

class NavigationToolsTest {

    @Test
    void reportDraftOpensPrefilledForm() {
        NavigationTools tools = new NavigationTools();
        tools.prepareReportDraft("ariza", "AYDINLATMA", " Sokak lambası 3 gündür yanmıyor ");

        Action a = tools.actions().get(0);
        assertThat(a.type()).isEqualTo("NAVIGATE");
        assertThat(a.label()).isEqualTo("İhbar formunu aç");
        assertThat(a.payload()).containsEntry("screen", "REPORT_FORM");
        assertThat(a.payload().get("prefill")).isEqualTo(Map.of(
                "type", "ARIZA", "category", "AYDINLATMA", "description", "Sokak lambası 3 gündür yanmıyor"));
    }

    @Test
    void dailySectionAndInvalidInputs() {
        NavigationTools tools = new NavigationTools();
        tools.suggestScreen("daily", "outages", null, "Kesintileri gör");
        String invalid = tools.suggestScreen("SETTINGS", null, null, "Ayarlar");
        String reportViaScreen = tools.suggestScreen("REPORT_FORM", null, null, "Form");
        String badLink = tools.suggestLink("http://ornek.com", "Haber");

        assertThat(tools.actions()).hasSize(1);
        assertThat(tools.actions().get(0).payload()).isEqualTo(Map.of("screen", "DAILY", "section", "outages"));
        assertThat(invalid).startsWith("Geçersiz");
        assertThat(reportViaScreen).startsWith("Geçersiz");
        assertThat(badLink).startsWith("Geçersiz");
    }

    @Test
    void duplicatesAndLimitAreEnforced() {
        NavigationTools tools = new NavigationTools();
        tools.suggestScreen("MY_REPORTS", null, null, "İhbarlarım");
        assertThat(tools.suggestScreen("MY_REPORTS", null, null, "İhbarlarım")).contains("zaten");
        tools.suggestScreen("EMERGENCY", null, null, "Acil");
        tools.suggestLink("https://www.erzincan.bel.tr/haber/1", "Haberi oku");
        assertThat(tools.suggestScreen("DAILY", "weather", null, "Hava")).contains("En fazla");
        assertThat(tools.actions()).hasSize(3);
    }

    @Test
    void crisisButtonsAreNotDuplicatedWhenLlmSuggestsSameScreen() {
        NavigationTools tools = new NavigationTools();
        tools.suggestScreen("ASSEMBLY_POINTS", null, null, "Toplanma alanına git");
        List<Action> merged = AssistantService.mergeActions(tools.actions(), AssistantService.crisisActions());

        assertThat(merged).extracting(Action::label).containsExactly("Toplanma alanına git", "112'yi ara");
    }
}
