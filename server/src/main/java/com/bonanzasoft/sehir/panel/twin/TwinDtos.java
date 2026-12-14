package com.bonanzasoft.sehir.panel.twin;

import java.time.Instant;
import java.util.List;

/** Dijital ikiz cevapları. Koordinatlar {@code [lat, lng]}. */
public final class TwinDtos {

    private TwinDtos() {
    }

    /**
     * NORMAL, WET (ıslak), SNOW (karlı), ICE_RISK (buzlanma riski), ICE_REPORTED (doğrulanmamış ihbar), ICE (yetkili işareti), CLOSED (belediye kapattı).
     */
    public enum RoadCondition { UNKNOWN, NORMAL, WET, SNOW, ICE_RISK, ICE_REPORTED, ICE, CLOSED }

    /** Tahmini trafik yoğunluğu; CLOSED: yol kapalı. */
    public enum TrafficLevel { UNKNOWN, FREE, MODERATE, HEAVY, JAM, CLOSED }

    /** Panelden elle konmuş işaret (kind: CLOSED, ICE, SNOW). */
    public record RoadMarkDto(long id, String roadId, String roadName, String kind, String note, Instant createdAt,
                              Instant expiresAt) {
    }

    public enum RiskLevel { LOW, MEDIUM, HIGH }

    public record RoadDto(String id, String name, String roadClass, List<double[]> points,
                          RoadCondition condition, List<String> conditionReasons,
                          TrafficLevel traffic, List<String> trafficReasons, RoadMarkDto mark) {
    }

    public record WeatherDto(Double airTempC, Double surfaceTempC, Integer humidity, Double precip6hMm,
                             Double snow6hCm, Instant fetchedAt, String source, Instant observedAt) {
        public WeatherDto(Double airTempC, Double surfaceTempC, Integer humidity, double precip6hMm,
                          double snow6hCm, Instant fetchedAt, String source) {
            this(airTempC, surfaceTempC, humidity, precip6hMm, snow6hCm, fetchedAt, source, fetchedAt);
        }
    }

    /** Herkese açık ihbar noktası: açıklama ve cihaz bilgisi yok. */
    public record PublicReportDto(long id, String type, String category, int urgency, String status,
                                  double lat, double lng, Instant createdAt) {
    }

    /** Panel için ihbar noktası. */
    public record ReportDto(long id, String type, String category, String description, int urgency, String status,
                            double lat, double lng, String neighborhood, int supportCount, Instant createdAt) {
    }

    /** Yardım bekleyen kişinin konumu (KVKK: sadece panelde). */
    public record HelpPointDto(double lat, double lng, List<String> needs, Instant createdAt) {
    }

    public record AssemblyDto(long id, String name, String neighborhood, double lat, double lng, Integer capacity) {
    }

    public record NeighborhoodDto(String id, String name, double[] center, List<List<List<double[]>>> polygons,
                                  int population, String populationSource,
                                  int openReports, int urgentReports, double avgUrgency,
                                  int needHelp, int safe, int icyRoads, int heavyTrafficRoads,
                                  String nearestAssembly, Double nearestAssemblyKm, Double assemblyCapacityRatio,
                                  int riskScore, RiskLevel riskLevel, List<String> riskReasons) {
    }

    public record SummaryDto(int openReports, int urgentReports, int needHelp, int safe, int icyRoads,
                             int heavyTrafficRoads, int highRiskNeighborhoods, int closedRoads) {
    }

    /** {@code GET /api/panel/twin} */
    public record TwinSnapshot(Instant at, boolean live, String mode, WeatherDto weather, SummaryDto summary,
                               List<NeighborhoodDto> neighborhoods, List<RoadDto> roads, List<ReportDto> reports,
                               List<HelpPointDto> helpPoints, List<AssemblyDto> assemblyPoints, List<String> notes) {
    }

    /** Zaman çizelgesinde bir dilim: o aralıkta gelen ihbarlar ve güvenlik bildirimleri. */
    public record TimelineBucket(Instant start, int newReports, int urgentReports, int needHelp, int safe) {
    }

    /** Zaman çubuğunda işaretlenecek acil ihbar. */
    public record TimelineEvent(Instant at, long reportId, String category, int urgency) {
    }

    /** {@code GET /api/panel/twin/timeline} */
    public record Timeline(Instant from, Instant to, int bucketMinutes, List<TimelineBucket> buckets,
                           List<TimelineEvent> events, List<String> notes) {
    }

    /** {@code GET /api/map/layers} (herkese açık) */
    public record MapLayers(Instant at, String mode, WeatherDto weather, List<RoadDto> roads,
                            List<PublicReportDto> reports, List<AssemblyDto> assemblyPoints, List<String> notes) {
    }
}
