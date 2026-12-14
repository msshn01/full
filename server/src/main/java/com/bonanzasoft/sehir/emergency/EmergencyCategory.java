package com.bonanzasoft.sehir.emergency;

import java.util.LinkedHashSet;
import java.util.List;

/** Acil durum sınıfları; günlük ihbar kategorilerinden bağımsızdır. */
public enum EmergencyCategory {
    RESCUE, HEALTH, HAZARD, FOOD_WATER, SHELTER, OTHER_HELP;

    public static List<EmergencyCategory> classify(String status, List<String> needs) {
        if ("SAFE".equals(status)) return List.of();
        var categories = new LinkedHashSet<EmergencyCategory>();
        for (String need : needs) {
            categories.add(switch (need) {
                case "ENKAZ", "MAHSUR" -> RESCUE;
                case "YARALI", "YANIMDA_YARALI", "ILAC", "ILAC_SAGLIK" -> HEALTH;
                case "YANGIN", "GAZ", "GAZ_KACAGI", "COKME" -> HAZARD;
                case "SU", "GIDA", "SU_GIDA" -> FOOD_WATER;
                case "BARINMA" -> SHELTER;
                default -> OTHER_HELP;
            });
        }
        if (categories.isEmpty()) categories.add(OTHER_HELP);
        return List.copyOf(categories);
    }
}
