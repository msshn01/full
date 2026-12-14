package com.bonanzasoft.sehir.assistant.tools;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.panel.twin.TwinDtos.MapLayers;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RoadCondition;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RoadDto;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.TrafficLevel;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.WeatherDto;
import com.bonanzasoft.sehir.panel.twin.TwinService;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;

class RoadToolsTest {

    private static RoadDto road(String id, String name, RoadCondition c, TrafficLevel t, String reason) {
        return new RoadDto(id, name, "primary", List.of(new double[] {39.75, 39.49}, new double[] {39.751, 39.49}),
                c, List.of(reason), t, List.of("Tahmini"), null);
    }

    @Test
    void summarisesClosedIcyAndTrafficWithoutGenericNames() {
        TwinService twin = mock(TwinService.class);
        when(twin.publicLayers()).thenReturn(new MapLayers(Instant.now(), "NORMAL",
                new WeatherDto(-2.0, -3.5, 92, 0.4, 0, Instant.now(), "OPEN_METEO"),
                List.of(road("a", "Fevzi Paşa Caddesi", RoadCondition.CLOSED, TrafficLevel.CLOSED, "Belediye kapattı"),
                        road("b", "Fevzi Paşa Caddesi", RoadCondition.ICE, TrafficLevel.HEAVY, "2 vatandaş bildirdi"),
                        road("c", "Ordu Caddesi", RoadCondition.ICE, TrafficLevel.JAM, "1 vatandaş bildirdi"),
                        road("d", "Birincil yol", RoadCondition.ICE, TrafficLevel.FREE, "x"),
                        road("e", "Halitpaşa Caddesi", RoadCondition.ICE_RISK, TrafficLevel.MODERATE, "Zemin")),
                List.of(), List.of(), List.of("Trafik tahminidir")));
        RoadTools tools = new RoadTools(twin);

        var all = tools.getRoadConditions(null);
        assertThat(all.closed()).extracting(RoadTools.RoadInfo::name).containsExactly("Fevzi Paşa Caddesi");
        assertThat(all.closed().get(0).condition()).isEqualTo("kapalı");
        assertThat(all.icyOrSnowy()).extracting(RoadTools.RoadInfo::name).containsExactly("Ordu Caddesi");
        assertThat(all.heavyTraffic()).contains("Ordu Caddesi");
        assertThat(all.unnamedProblemSegments()).isEqualTo(1);
        assertThat(all.weather()).contains("Hava -2.0°C", "zemin -3.5°C");
        assertThat(all.notes()).anyMatch(n -> n.contains("buzlanma riski"));
        assertThat(tools.sources()).hasSize(1);

        var one = tools.getRoadConditions("fevzi paşa");
        assertThat(one.matching()).hasSize(1);
        assertThat(one.matching().get(0).condition()).isEqualTo("kapalı"); // en kötü parça
    }
}
