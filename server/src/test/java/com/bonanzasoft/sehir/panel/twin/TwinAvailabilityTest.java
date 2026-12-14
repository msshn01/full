package com.bonanzasoft.sehir.panel.twin;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.*;

import com.bonanzasoft.sehir.common.citymode.CityModeService;
import java.time.*;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.web.server.ResponseStatusException;

class TwinAvailabilityTest {
    private static final Instant NOW = Instant.parse("2026-12-14T12:15:00Z");

    @Test void databaseReadFailureNeverBecomesAnEmptyList() {
        var jdbc = mock(NamedParameterJdbcTemplate.class, invocation -> { throw new IllegalStateException("offline"); });
        var repo = new TwinDataRepository(jdbc);
        for (Runnable read : List.<Runnable>of(() -> repo.reports(NOW), () -> repo.latestSafetyChecks(NOW),
                () -> repo.safetyChecksBetween(NOW.minusSeconds(60), NOW), repo::assemblyPoints,
                () -> new RoadMarkRepository(jdbc).activeAt(NOW))) {
            assertThatThrownBy(read::run).isInstanceOfSatisfying(ResponseStatusException.class,
                    e -> assertThat(e.getStatusCode().value()).isEqualTo(503));
        }
    }

    @Test void recentHistoricalRequestDoesNotUseCurrentWeatherOrMode() {
        var weather = mock(TwinWeather.class);
        var mode = mock(CityModeService.class);
        var service = new TwinService(new TwinGeoData(), weather, mock(TwinDataRepository.class), mode,
                mock(RoadMarkRepository.class), Clock.fixed(NOW, ZoneOffset.UTC));
        var snapshot = service.snapshot(NOW.minusSeconds(30));
        assertThat(snapshot.live()).isFalse();
        assertThat(snapshot.mode()).isEqualTo("UNKNOWN");
        assertThat(snapshot.weather().precip6hMm()).isNull();
        assertThat(snapshot.roads()).allMatch(r -> r.traffic() == TwinDtos.TrafficLevel.UNKNOWN);
        verifyNoInteractions(weather, mode);
    }

    @Test void modeReadFailureCannotBecomeNormal() {
        var mode = mock(CityModeService.class);
        when(mode.current()).thenThrow(new IllegalStateException("offline"));
        var service = new TwinService(new TwinGeoData(), mock(TwinWeather.class), mock(TwinDataRepository.class),
                mode, mock(RoadMarkRepository.class));
        assertThatThrownBy(() -> service.snapshot(null)).isInstanceOfSatisfying(ResponseStatusException.class,
                e -> assertThat(e.getStatusCode().value()).isEqualTo(503));
    }

    @Test void laterUpdatesDoNotInventPastReportStatus() {
        var report = new TwinDataRepository.ReportRow(1,"IHBAR","DIGER","",39.75,39.49,null,2,"RECEIVED",0,
                NOW.minusSeconds(3600), NOW);
        assertThat(report.asOf(NOW.minusSeconds(60)).status()).isEqualTo("UNKNOWN");
        assertThat(report.asOf(NOW).status()).isEqualTo("RECEIVED");
    }
}
