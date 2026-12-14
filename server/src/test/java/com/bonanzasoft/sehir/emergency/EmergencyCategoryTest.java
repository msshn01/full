package com.bonanzasoft.sehir.emergency;

import static org.assertj.core.api.Assertions.assertThat;
import static com.bonanzasoft.sehir.emergency.EmergencyCategory.*;
import java.util.List;
import org.junit.jupiter.api.Test;

class EmergencyCategoryTest {
    @Test
    void preservesMultipleNeedsWithoutDuplicateCategories() {
        assertThat(classify("NEED_HELP", List.of("ENKAZ", "MAHSUR", "YANIMDA_YARALI", "ILAC", "SU", "GIDA")))
                .containsExactly(RESCUE, HEALTH, FOOD_WATER);
    }

    @Test
    void handlesHazardsShelterAndAssistance() {
        assertThat(classify("NEED_HELP", List.of("YANGIN", "GAZ", "COKME", "BARINMA", "BEBEK")))
                .containsExactly(HAZARD, SHELTER, OTHER_HELP);
    }

    @Test
    void unspecifiedAndUnknownNeedsStayVisibleAsHelp() {
        assertThat(classify("NEED_HELP", List.of())).containsExactly(OTHER_HELP);
        assertThat(classify("NEED_HELP", List.of("NEW_CODE"))).containsExactly(OTHER_HELP);
        assertThat(classify("SAFE", List.of("ENKAZ"))).isEmpty();
    }
}
