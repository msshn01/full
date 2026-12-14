package com.bonanzasoft.sehir.panel.twin;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.AssemblyRow;
import java.util.List;
import org.junit.jupiter.api.Test;

class QuakeModelTest {

    @Test
    void illustrativeIndicatorFallsWithDistanceAndGrowsWithMagnitude() {
        // Yalnızca demo davranışını sınar; geçmiş olaya uyum testi veya bilimsel doğrulama değildir.
        double city = QuakeModel.mmi(6.8, 12.8, 10);
        assertThat(city).isBetween(1.0, 10.0);
        assertThat(QuakeModel.mmi(5, 12.8, 10)).isLessThan(city);
        assertThat(QuakeModel.mmi(6.8, 40, 10)).isLessThan(city);
        assertThat(QuakeModel.mmi(8, 0, 2)).isEqualTo(10);
    }

    @Test
    void damageGrowsWithIntensityAndNightIsWorse() {
        assertThat(QuakeModel.heavyDamageShare(5)).isZero();
        assertThat(QuakeModel.heavyDamageShare(8.5)).isBetween(0.05, 0.15);
        assertThat(QuakeModel.heavyDamageShare(9)).isGreaterThan(QuakeModel.heavyDamageShare(8));
        assertThat(QuakeModel.trapped(10_000, 9, 3)).isGreaterThan(QuakeModel.trapped(10_000, 9, 14));
        assertThat(QuakeModel.needShelter(1000, 10)).isLessThanOrEqualTo(1000);
    }

    private QuakeSimulation sim(List<AssemblyRow> assembly) {
        TwinDataRepository repo = mock(TwinDataRepository.class);
        when(repo.assemblyPoints()).thenReturn(assembly);
        return new QuakeSimulation(new TwinGeoData(), repo);
    }

    @Test
    void illustrativeScenarioDoesNotConfuseAssemblyAndShelter() {
        var r = sim(List.of(new AssemblyRow(1, "Alan A", null, 39.75, 39.49, 2000)))
                .run(new QuakeSimulation.Request("ERZINCAN_1992", null, null, null, null, null));
        assertThat(r.scenario().preset()).isEqualTo("ERZINCAN_1992");
        assertThat(r.scenario().cityCenterRoman()).isIn("VIII", "IX");
        assertThat(r.totals().trapped()).isPositive();
        assertThat(r.totals().shelterGap()).isNull();
        assertThat(r.totals().shelterCapacity()).isNull();
        assertThat(r.totals().knownAssemblyCapacity()).isEqualTo(2000);
        assertThat(r.totals().assemblyCapacityComplete()).isTrue();
        assertThat(r.modelStatus()).isEqualTo("ILLUSTRATIVE_UNVALIDATED");
        assertThat(r.neighborhoods().get(0).rank()).isEqualTo(1);
        assertThat(r.neighborhoods().get(0).trapped()).isGreaterThanOrEqualTo(r.neighborhoods().get(1).trapped());
        assertThat(r.roads()).hasSize(new TwinGeoData().roads().size());
        assertThat(r.assemblyPoints().get(0).loadRatio()).isGreaterThan(1);
        assertThat(r.priorities()).anyMatch(p -> p.startsWith("Temsili senaryoda inceleme sırası"))
                .anyMatch(p -> p.contains("Barınma kapasitesi ve açığı bilinmiyor"));
        assertThat(r.notes().get(0)).startsWith("TEMSİLİ SENARYO");
    }

    @Test
    void customValuesAndValidation() {
        var s = sim(List.of());
        var small = s.run(new QuakeSimulation.Request(null, 39.9, 39.9, 4.5, 20.0, 12));
        assertThat(small.scenario().preset()).isEqualTo("CUSTOM");
        assertThat(small.totals().trapped()).isZero();
        assertThat(small.totals().shelterGap()).isNull();
        assertThat(small.totals().assemblyCapacityComplete()).isFalse();
        assertThat(small.priorities()).noneMatch(p -> p.contains("hasar beklenmiyor"));
        assertThatThrownBy(() -> s.run(new QuakeSimulation.Request(null, Double.NaN, null, null, null, null)))
                .isInstanceOf(IllegalArgumentException.class);
        // boş istek: 1992
        assertThat(s.run(null).scenario().preset()).isEqualTo("ERZINCAN_1992");
        assertThatThrownBy(() -> s.run(new QuakeSimulation.Request(null, null, null, 9.5, null, null)))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> s.run(new QuakeSimulation.Request(null, 41.0, 39.5, null, null, null)))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void approximatesLargeNumbers() {
        assertThat(QuakeSimulation.approx(37)).isEqualTo("37");
        assertThat(QuakeSimulation.approx(1234)).isEqualTo("1230");
    }
}
