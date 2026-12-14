package com.bonanzasoft.sehir.panel.twin;

import static org.assertj.core.api.Assertions.assertThat;

import com.bonanzasoft.sehir.panel.twin.TwinDtos.RiskLevel;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RoadCondition;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.TrafficLevel;
import com.bonanzasoft.sehir.panel.twin.TwinWeather.RoadWeather;
import java.time.Instant;
import java.time.LocalDateTime;
import java.util.List;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;

class TwinRulesTest {

    private static RoadWeather w(Double ground, Integer hum, double precip, double snow) {
        return new RoadWeather(ground, ground, hum, precip, snow, Instant.now(), "TEST");
    }

    @Test
    void roadConditionFollowsWeatherAndCitizenReports() {
        assertThat(TwinRules.roadCondition(w(5.0, 60, 0, 0), 0).value()).isEqualTo(RoadCondition.NORMAL);
        assertThat(TwinRules.roadCondition(w(5.0, 80, 2.0, 0), 0).value()).isEqualTo(RoadCondition.WET);
        var risk = TwinRules.roadCondition(w(-3.0, 95, 0, 0), 0);
        assertThat(risk.value()).isEqualTo(RoadCondition.ICE_RISK);
        assertThat(risk.reasons()).anyMatch(s -> s.contains("Zemin -3.0°C"));
        assertThat(TwinRules.roadCondition(w(-3.0, 95, 1.0, 2.0), 0).value()).isEqualTo(RoadCondition.SNOW);
        // kuru ve soğuk: risk yok
        assertThat(TwinRules.roadCondition(w(-3.0, 50, 0, 0), 0).value()).isEqualTo(RoadCondition.NORMAL);
        // vatandaş bildirimi havadan bağımsız "buzlu" yapar
        var ice = TwinRules.roadCondition(w(4.0, 50, 0, 0), 2);
        assertThat(ice.value()).isEqualTo(RoadCondition.ICE);
        assertThat(ice.reasons()).anyMatch(s -> s.contains("2 vatandaş"));
        // hava yoksa sadece bildirimler
        assertThat(TwinRules.roadCondition(RoadWeather.UNKNOWN, 0).value()).isEqualTo(RoadCondition.NORMAL);
    }

    @Test
    void trafficIsHeavierAtRushHourOnMajorRoadsAndInCrisis() {
        LocalDateTime rush = LocalDateTime.of(2026, 12, 14, 17, 45); // pazartesi
        LocalDateTime night = LocalDateTime.of(2026, 12, 14, 2, 0);
        assertThat(TwinRules.traffic("primary", rush, RoadCondition.NORMAL, 0, false, 0.5).value())
                .isIn(TrafficLevel.HEAVY, TrafficLevel.JAM);
        assertThat(TwinRules.traffic("tertiary", night, RoadCondition.NORMAL, 0, false, 0.5).value())
                .isEqualTo(TrafficLevel.FREE);
        assertThat(TwinRules.traffic("primary", night, RoadCondition.NORMAL, 0, true, 0).value())
                .isIn(TrafficLevel.MODERATE, TrafficLevel.HEAVY, TrafficLevel.JAM);
        var withReport = TwinRules.traffic("secondary", night, RoadCondition.ICE, 1, false, 0);
        assertThat(withReport.reasons()).contains("Buzlu yol yavaşlatıyor", "1 trafik ihbarı (son 3 saat)");
    }

    @Test
    void riskScoreExplainsItself() {
        var calm = TwinRules.riskScore(new TwinRules.RiskInput(0, 0, 0, 0, 0, 2.0, false));
        assertThat(calm.value()).isZero();
        assertThat(TwinRules.riskLevel(calm.value())).isEqualTo(RiskLevel.LOW);

        var hot = TwinRules.riskScore(new TwinRules.RiskInput(4, 2, 4.2, 3, 1, 0.3, true));
        assertThat(TwinRules.riskLevel(hot.value())).isEqualTo(RiskLevel.HIGH);
        assertThat(hot.reasons()).contains("3 kişi yardım bekliyor", "2 yüksek aciliyetli ihbar");
        assertThat(hot.reasons()).anyMatch(s -> s.contains("%30"));
    }

    @Test
    void geoDataLoadsRoadsAndNeighborhoods() {
        TwinGeoData geo = new TwinGeoData();
        assertThat(geo.roads()).hasSizeGreaterThan(100);
        assertThat(geo.neighborhoods()).hasSizeGreaterThan(30);
        assertThat(geo.neighborhoods()).extracting(TwinGeoData.Neighborhood::name).contains("Fatih", "Kızılay");
        // Fatih mahallesinin merkez noktası kendi sınırı içinde
        var fatih = geo.neighborhoods().stream().filter(n -> n.name().equals("Fatih")).findFirst().orElseThrow();
        assertThat(geo.neighborhoodAt(fatih.centerLat(), fatih.centerLng()).name()).isEqualTo("Fatih");
        // şehir dışı nokta hiçbir mahalleye düşmez
        assertThat(geo.neighborhoodAt(40.5, 41.0)).isNull();
    }

    @Test
    void distanceToRoadInMeters() {
        List<double[]> line = List.of(new double[] {39.75, 39.48}, new double[] {39.75, 39.50});
        assertThat(Geo.distanceToLineM(39.75, 39.49, line)).isLessThan(1);
        assertThat(Geo.distanceToLineM(39.751, 39.49, line)).isBetween(100.0, 120.0);
    }

    @Test
    void parsesOpenMeteo() {
        var json = JsonMapper.builder().build().readTree("""
                {"current":{"temperature_2m":-2.5,"relative_humidity_2m":91,"precipitation":0,"snowfall":0},
                 "hourly":{"soil_temperature_0cm":[-1.0,-3.2],"precipitation":[0.2,0.3],"snowfall":[0,0.1]}}""");
        RoadWeather w = TwinWeather.parse(json);
        assertThat(w.airTempC()).isEqualTo(-2.5);
        assertThat(w.surfaceTempC()).isEqualTo(-3.2);
        assertThat(w.humidity()).isEqualTo(91);
        assertThat(w.precip6hMm()).isEqualTo(0.5, org.assertj.core.data.Offset.offset(1e-9));
        assertThat(w.snow6hCm()).isEqualTo(0.1);
    }
}
