package com.bonanzasoft.sehir.panel.twin;

/**
 * Deprem senaryosu için KABA, açıklanabilir bir model. Planlama ve tatbikat içindir, bilimsel tahmin değildir.
 *
 * <ul>
 *   <li><b>Şiddet (MMI):</b> Bakun ve Wentworth (1997) azalım bağıntısı: {@code 3.67 + 1.17·M − 3.19·log10(R)},
 *       R = hiposantr uzaklığı (km). Erzincan yumuşak zeminli bir havzada: +{@value #BASIN_AMPLIFICATION} şiddet
 *       eklenir. Bu değerle 1992 depremi için şehir merkezinde ~IX çıkar; 1992'de gözlenen şiddet de IX idi.</li>
 *   <li><b>Hasar oranları:</b> şiddete göre ağır ve orta hasarlı bina payı (basit kırılganlık eğrisi, doğrusal
 *       ara değer).</li>
 *   <li><b>İnsan etkisi:</b> içeride bulunma oranı (gece yüksek) × hasar payı. Enkaz altında kalma riski, yaralı ve
 *       barınma ihtiyacı bu oranlardan çıkar.</li>
 * </ul>
 */
public final class QuakeModel {

    private QuakeModel() {
    }

    public static final double BASIN_AMPLIFICATION = 1.0;

    /** Şiddet → [ağır hasar payı, orta hasar payı]. */
    private static final double[][] FRAGILITY = {
            // MMI, ağır, orta
            {5.5, 0.000, 0.000},
            {6.0, 0.000, 0.020},
            {7.0, 0.010, 0.080},
            {8.0, 0.050, 0.180},
            {9.0, 0.150, 0.300},
            {10.0, 0.300, 0.350},
    };

    public static double mmi(double magnitude, double epicentralKm, double depthKm) {
        double r = Math.max(1, Math.hypot(epicentralKm, depthKm));
        double v = 3.67 + 1.17 * magnitude - 3.19 * Math.log10(r) + BASIN_AMPLIFICATION;
        return Math.max(1, Math.min(10, v));
    }

    public static double heavyDamageShare(double mmi) {
        return interpolate(mmi, 1);
    }

    public static double moderateDamageShare(double mmi) {
        return interpolate(mmi, 2);
    }

    /** İçeride bulunma oranı: gece çok yüksek, gündüz daha düşük. */
    public static double indoorShare(int localHour) {
        if (localHour >= 23 || localHour < 7) {
            return 0.85;
        }
        if (localHour >= 18) {
            return 0.75;
        }
        return 0.55;
    }

    /** Enkaz altında kalma riski taşıyan kişi: ağır hasarlı binalardaki kişilerin %15'i. */
    public static int trapped(int population, double mmi, int hour) {
        return (int) Math.round(population * indoorShare(hour) * heavyDamageShare(mmi) * 0.15);
    }

    public static int injured(int population, double mmi, int hour) {
        double occ = population * indoorShare(hour);
        return (int) Math.round(occ * (heavyDamageShare(mmi) * 0.25 + moderateDamageShare(mmi) * 0.03));
    }

    /** Evine giremeyecek kişi: ağır hasarın tamamı, orta hasarın %70'i. */
    public static int needShelter(int population, double mmi) {
        return (int) Math.round(population * Math.min(1, heavyDamageShare(mmi) + 0.7 * moderateDamageShare(mmi)));
    }

    /** Roma rakamıyla şiddet (raporlarda bilinen gösterim). */
    public static String roman(double mmi) {
        String[] r = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"};
        return r[(int) Math.max(1, Math.min(10, Math.round(mmi))) - 1];
    }

    private static double interpolate(double mmi, int col) {
        if (mmi <= FRAGILITY[0][0]) {
            return 0;
        }
        for (int i = 1; i < FRAGILITY.length; i++) {
            if (mmi <= FRAGILITY[i][0]) {
                double[] a = FRAGILITY[i - 1];
                double[] b = FRAGILITY[i];
                double t = (mmi - a[0]) / (b[0] - a[0]);
                return a[col] + t * (b[col] - a[col]);
            }
        }
        return FRAGILITY[FRAGILITY.length - 1][col];
    }
}
