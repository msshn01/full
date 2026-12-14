package com.bonanzasoft.sehir.panel.twin;

import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.ReportRow;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RiskLevel;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.RoadCondition;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.TrafficLevel;
import com.bonanzasoft.sehir.panel.twin.TwinWeather.RoadWeather;
import java.time.DayOfWeek;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Dijital ikizin kuralları. Saf fonksiyonlar (veritabanı / HTTP yok), açıklanabilir: her sonuç gerekçesiyle döner.
 * Jüri "bu yol neden buz mavisi?" diye sorarsa cevap gerekçe listesinde yazar.
 */
public final class TwinRules {

    private TwinRules() {
    }

    public record Result<T>(T value, List<String> reasons) {
    }

    /** Bir ihbarın yola "yakın" sayılacağı uzaklık. */
    public static final double NEAR_ROAD_M = 150;

    // ---------------- Yol durumu ----------------

    /**
     * @param icyReports yola 150 m içindeki, son 12 saatte gelmiş, çözülmemiş KAR_BUZLANMA ihbarları
     */
    public static Result<RoadCondition> roadCondition(RoadWeather w, int icyReports) {
        List<String> reasons = new ArrayList<>();
        RoadCondition c = RoadCondition.NORMAL;
        Double ground = w.groundTempC();
        if (w.known()) {
            String t = ground == null ? "" : String.format(Locale.ROOT, "Zemin %.1f°C", ground);
            if (w.snow6hCm() >= 0.2) {
                c = RoadCondition.SNOW;
                reasons.add(String.format(Locale.ROOT, "Son 6 saatte %.1f cm kar", w.snow6hCm()));
            } else if (ground != null && ground <= 0.5
                    && (w.precip6hMm() > 0.1 || (w.humidity() != null && w.humidity() >= 90))) {
                c = RoadCondition.ICE_RISK;
                reasons.add(t + (w.precip6hMm() > 0.1
                        ? String.format(Locale.ROOT, ", son 6 saatte %.1f mm yağış", w.precip6hMm())
                        : ", nem %" + w.humidity()));
            } else if (w.precip6hMm() > 0.5) {
                c = RoadCondition.WET;
                reasons.add(String.format(Locale.ROOT, "Son 6 saatte %.1f mm yağış", w.precip6hMm()));
            } else if (ground != null && ground <= 0.5) {
                reasons.add(t + ", kuru: buzlanma riski düşük");
            }
        } else {
            reasons.add("Hava verisi alınamadı");
        }
        if (icyReports > 0) {
            c = RoadCondition.ICE;
            reasons.add(icyReports + " vatandaş buzlanma bildirdi (son 12 saat)");
        }
        return new Result<>(c, reasons);
    }

    // ---------------- Trafik (tahmini) ----------------

    /**
     * Erzincan için ücretsiz canlı trafik verisi yok: saat profili + yol sınıfı + hava + TRAFIK ihbarları +
     * kriz modundan TAHMİN edilir. {@code jitter} 0..1, yol başına sabit (her yol aynı renk olmasın diye).
     */
    public static Result<TrafficLevel> traffic(String roadClass, LocalDateTime local, RoadCondition condition,
                                               int trafficReports, boolean crisis, double jitter) {
        List<String> reasons = new ArrayList<>();
        int major = switch (roadClass == null ? "" : roadClass) {
            case "trunk", "primary" -> 2;
            case "secondary" -> 1;
            default -> 0;
        };
        double minutes = local.getHour() * 60 + local.getMinute();
        boolean weekend = local.getDayOfWeek() == DayOfWeek.SATURDAY || local.getDayOfWeek() == DayOfWeek.SUNDAY;
        double load;
        if (!weekend && minutes >= 7 * 60 + 30 && minutes <= 9 * 60) {
            load = 1.6;
            reasons.add("Sabah işe gidiş saati");
        } else if (!weekend && minutes >= 17 * 60 && minutes <= 19 * 60) {
            load = 1.8;
            reasons.add("Akşam dönüş saati");
        } else if (minutes >= 12 * 60 && minutes <= 14 * 60) {
            load = 1.0;
            reasons.add("Öğle saati");
        } else if (minutes >= 23 * 60 || minutes < 6 * 60) {
            load = 0;
            reasons.add("Gece");
        } else {
            load = 0.6;
        }
        double score = load * (0.5 + major * 0.5) + jitter * 0.8;
        if (condition == RoadCondition.SNOW || condition == RoadCondition.ICE) {
            score += 1;
            reasons.add(condition == RoadCondition.SNOW ? "Karlı yol yavaşlatıyor" : "Buzlu yol yavaşlatıyor");
        }
        if (trafficReports > 0) {
            score += 1.2;
            reasons.add(trafficReports + " trafik ihbarı (son 3 saat)");
        }
        if (crisis && major >= 1) {
            score += 2;
            reasons.add("Kriz modu: tahliye yoğunluğu");
        }
        TrafficLevel level = score >= 3.2 ? TrafficLevel.JAM
                : score >= 2.1 ? TrafficLevel.HEAVY
                : score >= 1.1 ? TrafficLevel.MODERATE
                : TrafficLevel.FREE;
        return new Result<>(level, reasons);
    }

    // ---------------- Mahalle riski ----------------

    public record RiskInput(int openReports, int urgentReports, double avgUrgency, int needHelp, int icyRoads,
                            Double assemblyCapacityRatio, boolean crisis) {
    }

    public static Result<Integer> riskScore(RiskInput in) {
        List<String> reasons = new ArrayList<>();
        double s = 0;
        if (in.openReports() > 0) {
            s += Math.min(25, in.openReports() * 4);
            reasons.add(in.openReports() + " açık ihbar");
        }
        if (in.urgentReports() > 0) {
            s += Math.min(25, in.urgentReports() * 9);
            reasons.add(in.urgentReports() + " yüksek aciliyetli ihbar");
        }
        if (in.needHelp() > 0) {
            s += Math.min(40, in.needHelp() * 10);
            reasons.add(in.needHelp() + " kişi yardım bekliyor");
        }
        if (in.icyRoads() > 0) {
            s += Math.min(10, in.icyRoads() * 3);
            reasons.add(in.icyRoads() + " yolda buzlanma");
        }
        if (in.crisis() && in.assemblyCapacityRatio() != null && in.assemblyCapacityRatio() < 0.5) {
            s += 10;
            reasons.add("En yakın toplanma alanı nüfusun %" + Math.round(in.assemblyCapacityRatio() * 100)
                    + "'ini alabiliyor");
        }
        return new Result<>((int) Math.min(100, Math.round(s)), reasons);
    }

    public static RiskLevel riskLevel(int score) {
        return score >= 55 ? RiskLevel.HIGH : score >= 25 ? RiskLevel.MEDIUM : RiskLevel.LOW;
    }

    // ---------------- Yardımcılar ----------------

    public static boolean isOpen(ReportRow r) {
        return !"RESOLVED".equals(r.status());
    }

    /** Yol başına 0..1 arası sabit sayı. */
    public static double jitter(String id) {
        return (Math.abs((id == null ? 0 : id.hashCode()) * 2654435761L) % 1000) / 1000.0;
    }
}
