package com.bonanzasoft.sehir.panel.twin;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.*;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class TwinWeatherTest {
    private static final Instant NOW = Instant.parse("2026-12-14T12:15:00Z");
    private static final String RESPONSE = """
            {"utc_offset_seconds":0,
             "current":{"time":"2026-12-14T12:15","temperature_2m":-2.5,"relative_humidity_2m":91},
             "hourly":{"time":["2026-12-14T06:00","2026-12-14T07:00","2026-12-14T08:00",
                       "2026-12-14T09:00","2026-12-14T10:00","2026-12-14T11:00","2026-12-14T12:00","2026-12-14T13:00"],
                       "soil_temperature_0cm":[-1,-1,-1,-1,-1,-1,-3.2,99],
                       "precipitation":[100,1,1,1,1,1,1,100],"snowfall":[100,0,0,0,0,0,0.1,100]}}
            """;

    @Test void sumsExactlySixCompletedHoursAndUsesCurrentSoilTemperature() {
        var w = TwinWeather.parse(JsonMapper.builder().build().readTree(RESPONSE), NOW);
        assertThat(w.known()).isTrue();
        assertThat(w.precip6hMm()).isEqualTo(6);
        assertThat(w.snow6hCm()).isEqualTo(0.1);
        assertThat(w.surfaceTempC()).isEqualTo(-3.2);
        assertThat(w.observedAt()).isEqualTo(NOW);
    }

    @Test void missingHourOrNullReadingDoesNotMeanNoRain() {
        for (String bad : new String[]{RESPONSE.replace("2026-12-14T10:00", "2026-12-14T05:00"),
                RESPONSE.replace("[100,1,1,1,1,1,1,100]", "[100,1,1,null,1,1,1,100]"), "{}"}) {
            var w = TwinWeather.parse(JsonMapper.builder().build().readTree(bad), NOW);
            assertThat(w.known()).isFalse();
            assertThat(w.source()).isEqualTo("INCOMPLETE");
        }
    }

    @Test void failedRefreshCanReuseFreshDataButExpiresAtThirtyMinutes() {
        MutableClock clock = new MutableClock(NOW);
        AtomicInteger calls = new AtomicInteger();
        TwinWeather weather = new TwinWeather("none", clock, () -> {
            if (calls.getAndIncrement() > 0) throw new IllegalStateException("offline");
            return new TwinWeather.RoadWeather(-2.0, -3.0, 90, 1, 0, NOW, "OPEN_METEO", NOW);
        });
        assertThat(weather.current().known()).isTrue();
        clock.now = NOW.plusSeconds(11 * 60);
        assertThat(weather.current().known()).isTrue();
        clock.now = NOW.plusSeconds(30 * 60);
        assertThat(weather.current().known()).isFalse();
        assertThat(weather.current().source()).isEqualTo("STALE");
    }

    @Test void newlyFetchedOldObservationIsStillStale() {
        TwinWeather weather = new TwinWeather("none", Clock.fixed(NOW, ZoneOffset.UTC),
                () -> new TwinWeather.RoadWeather(-2.0,-3.0,90,1,0,NOW,"OPEN_METEO",NOW.minusSeconds(86400)));
        assertThat(weather.current().known()).isFalse();
        assertThat(weather.current().source()).isEqualTo("STALE");
    }

    private static final class MutableClock extends Clock {
        Instant now;
        MutableClock(Instant now) { this.now = now; }
        public ZoneId getZone() { return ZoneOffset.UTC; }
        public Clock withZone(ZoneId zone) { return this; }
        public Instant instant() { return now; }
    }
}
