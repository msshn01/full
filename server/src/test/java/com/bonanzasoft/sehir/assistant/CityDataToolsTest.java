package com.bonanzasoft.sehir.assistant;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.assistant.data.AssistantDataRepository;
import com.bonanzasoft.sehir.assistant.dto.ChatDtos.Source;
import com.bonanzasoft.sehir.assistant.tools.CityDataTools;
import com.bonanzasoft.sehir.assistant.tools.CityDataTools.AssemblyPointInfo;
import com.bonanzasoft.sehir.assistant.tools.CityDataTools.ReportInfo;
import com.bonanzasoft.sehir.common.citymode.CityMode;
import com.bonanzasoft.sehir.common.citymode.CityModeService;
import com.bonanzasoft.sehir.common.citymode.CityModeService.CityStateDto;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.datasource.embedded.EmbeddedDatabase;
import org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseBuilder;
import org.springframework.jdbc.datasource.embedded.EmbeddedDatabaseType;

/** Asistan veritabanı araçları, bellek içi H2 (PostgreSQL modu) ile. */
class CityDataToolsTest {

    private static EmbeddedDatabase db;
    private static AssistantDataRepository repository;
    private static final CityModeService cityMode = mock(CityModeService.class);

    @BeforeAll
    static void setUp() {
        db = new EmbeddedDatabaseBuilder()
                .setType(EmbeddedDatabaseType.H2)
                .setScriptEncoding("UTF-8")
                .setName("assistant;MODE=PostgreSQL;DATABASE_TO_LOWER=TRUE")
                .addScript("assistant-test-data.sql")
                .build();
        repository = new AssistantDataRepository(new NamedParameterJdbcTemplate(db));
        when(cityMode.current()).thenReturn(new CityStateDto(CityMode.CRISIS, "Deprem!", Instant.now()));
    }

    @AfterAll
    static void tearDown() {
        db.shutdown();
    }

    @Test
    void reportsAreFilteredAndTranslatedWithoutPersonalData() {
        CityDataTools tools = new CityDataTools(repository, cityMode, null, null);

        List<ReportInfo> fatihOpen = tools.getRecentReports("fatih", null, true);
        List<ReportInfo> lighting = tools.getRecentReports(null, "aydinlatma", false);

        assertThat(fatihOpen).extracting(ReportInfo::description).containsExactly("Lamba yanmıyor");
        assertThat(fatihOpen.get(0).status()).isEqualTo("alındı");
        assertThat(lighting).hasSize(1);
        assertThat(tools.sources()).extracting(Source::title).containsExactly("Belediye ihbar kayıtları");
    }

    @Test
    void nearestAssemblyPointsAreSortedByDistance() {
        CityDataTools tools = new CityDataTools(repository, cityMode, 39.7501, 39.4901);

        List<AssemblyPointInfo> nearest = tools.getNearestAssemblyPoints();

        assertThat(nearest).hasSize(3);
        assertThat(nearest.get(0).name()).isEqualTo("Yakın Alan");
        assertThat(nearest.get(0).distanceKm()).isLessThan(0.1);
        assertThat(nearest).extracting(AssemblyPointInfo::distanceKm).isSorted();
        assertThat(nearest.get(0).directionsUrl()).startsWith("https://www.google.com/maps/dir/");
    }

    @Test
    void withoutLocationAllPointsAreReturnedWithoutDistance() {
        CityDataTools tools = new CityDataTools(repository, cityMode, null, null);

        assertThat(tools.getNearestAssemblyPoints()).hasSize(4).allMatch(p -> p.distanceKm() == null);
    }

    @Test
    void announcementsAndCityStatus() {
        CityDataTools tools = new CityDataTools(repository, cityMode, null, null);

        assertThat(tools.getAnnouncements()).extracting(CityDataTools.AnnouncementInfo::title)
                .containsExactly("Yeni duyuru", "Eski duyuru");
        assertThat(tools.getCityStatus().mode()).isEqualTo("CRISIS");
        assertThat(tools.sources()).hasSize(2);
    }
}
