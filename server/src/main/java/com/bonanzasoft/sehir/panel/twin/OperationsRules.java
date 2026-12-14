package com.bonanzasoft.sehir.panel.twin;

import java.time.Instant;
import java.time.ZoneId;
import java.util.*;
import com.bonanzasoft.sehir.panel.twin.TwinDtos.*;
import com.bonanzasoft.sehir.panel.twin.TwinDataRepository.ReportRow;

/** Deterministic, explainable decision support. No model invents fleet or occupancy data. */
public final class OperationsRules {
    private OperationsRules() {}

    public record SaltTask(String roadId, String name, int priority, String condition,
                           double lengthMeters, List<double[]> points, List<String> reasons) {}
    public record Incident(String category, double lat, double lng, int count, int openCount,
                           int distinctDays, boolean recurring, int priority, List<Long> reportIds,
                           String recommendation, List<String> reasons) {}
    public record Occupancy(int people, Instant observedAt) {}
    public record AssemblyLoad(long id, String name, double lat, double lng, Integer capacity,
                               Integer people, Integer available, String status, Instant observedAt) {}
    public record Transfer(long fromId, String fromName, long toId, String toName, int people,
                           double distanceMeters, String note) {}
    public record AssemblyPlan(List<AssemblyLoad> areas, List<Transfer> transfers, int unassigned,
                               List<String> notes) {}
    public record QueuePoint(int minute, int withoutExtra, int withExtra) {}
    public record Forecast(List<QueuePoint> timeline, int demand, int servedWithout, int servedWith,
                           int waitingWithout, int waitingWith, int passengerMinutesWithout,
                           int passengerMinutesWith, double averageWaitWithout, double averageWaitWith) {}

    public static List<SaltTask> salt(List<RoadDto> roads, List<ReportRow> reports) {
        List<SaltTask> tasks = new ArrayList<>();
        for (var road : roads) {
            int score = switch (road.condition()) {
                case ICE -> 55; case ICE_REPORTED -> 45; case SNOW -> 40; case ICE_RISK -> 25; default -> 0;
            };
            if (score == 0) continue; // Closed roads require field assessment, not automatic dispatch.
            var reasons = new ArrayList<>(road.conditionReasons());
            if (Set.of("primary", "secondary", "trunk").contains(road.roadClass())) {
                score += 15; reasons.add("Ana ulaşım yolu: +15");
            }
            if (road.traffic() == TrafficLevel.HEAVY || road.traffic() == TrafficLevel.JAM) {
                score += 10; reasons.add("Tahmini trafik yoğun: +10");
            }
            if (road.name().toLowerCase(Locale.forLanguageTag("tr")).contains("hastane")) {
                score += 15; reasons.add("Yol adında hastane bağlantısı: +15 (sahada doğrulanmalı)");
            }
            long nearby = reports.stream().filter(r -> !"RESOLVED".equals(r.status()))
                    .filter(r -> "KAR_BUZLANMA".equals(r.category()))
                    .filter(r -> Geo.distanceToLineM(r.lat(), r.lng(), road.points()) <= 150).count();
            if (nearby > 0) { score += (int) Math.min(15, nearby * 5); reasons.add(nearby + " yakın buzlanma ihbarı"); }
            tasks.add(new SaltTask(road.id(), road.name(), Math.min(100, score), road.condition().name(),
                    Math.round(Geo.lengthM(road.points())), road.points(), reasons));
        }
        tasks.sort(Comparator.comparingInt(SaltTask::priority).reversed().thenComparing(SaltTask::roadId));
        return tasks.stream().limit(30).toList();
    }

    public static List<Incident> incidents(List<ReportRow> input, Instant now) {
        var rows = input.stream().filter(r -> r.createdAt() != null && !r.createdAt().isAfter(now)
                        && r.createdAt().isAfter(now.minusSeconds(30L * 86400)))
                .filter(r -> Double.isFinite(r.lat()) && Double.isFinite(r.lng()) && r.lat() != 0 && r.lng() != 0)
                .sorted(Comparator.comparing(ReportRow::createdAt).thenComparingLong(ReportRow::id)).toList();
        Set<Long> used = new HashSet<>();
        List<Incident> result = new ArrayList<>();
        for (var seed : rows) {
            if (used.contains(seed.id())) continue;
            var group = rows.stream().filter(r -> !used.contains(r.id()) && Objects.equals(seed.category(), r.category())
                    && Geo.distanceM(seed.lat(), seed.lng(), r.lat(), r.lng()) <= 250).toList();
            group.forEach(r -> used.add(r.id()));
            if (group.size() < 3) continue;
            int days = (int) group.stream().map(r -> r.createdAt().atZone(ZoneId.of("Europe/Istanbul")).toLocalDate()).distinct().count();
            int open = (int) group.stream().filter(r -> !"RESOLVED".equals(r.status())).count();
            int maxUrgency = group.stream().mapToInt(ReportRow::urgency).max().orElse(1);
            result.add(new Incident(seed.category(), seed.lat(), seed.lng(), group.size(), open, days, days >= 2,
                    Math.min(100, group.size() * 5 + days * 5 + maxUrgency * 8),
                    group.stream().map(ReportRow::id).toList(),
                    days >= 2 ? "Tekrarlayan sorun: saha incelemesi ve kök neden araştırması planlayın."
                            : "Aynı gün yoğunlaşan bildirimler: tek olay / mükerrer kayıt olasılığını inceleyin.",
                    List.of("Aynı kategori, ilk kayda en fazla 250 metre", group.size() + " kayıt, " + days + " farklı gün",
                            "Kayıt sayısı bağımsız kişi sayısı değildir; neden veya arıza kesinleşmiş değildir.")));
        }
        result.sort(Comparator.comparingInt(Incident::priority).reversed());
        return result;
    }

    public static AssemblyPlan assembly(List<AssemblyDto> areas, Map<Long, Occupancy> counts,
                                        List<RoadDto> roads, Instant now) {
        List<AssemblyLoad> loads = new ArrayList<>();
        Map<Long, Integer> remaining = new HashMap<>();
        for (var area : areas) {
            var count = counts.get(area.id());
            boolean fresh = count != null && !count.observedAt().isAfter(now)
                    && count.observedAt().isAfter(now.minusSeconds(1800));
            Integer people = fresh ? count.people() : null;
            Integer available = people == null || area.capacity() == null || area.capacity() <= 0
                    ? null : Math.max(0, area.capacity() - people);
            String status = available == null ? "UNKNOWN" : people > area.capacity() ? "OVERFLOW"
                    : available == 0 ? "FULL" : "AVAILABLE";
            loads.add(new AssemblyLoad(area.id(), area.name(), area.lat(), area.lng(), area.capacity(), people,
                    available, status, count == null ? null : count.observedAt()));
            if (available != null) remaining.put(area.id(), available);
        }
        List<Transfer> transfers = new ArrayList<>();
        int unassigned = 0;
        for (var from : loads) {
            if (!"OVERFLOW".equals(from.status())) continue;
            int excess = from.people() - from.capacity();
            var candidates = loads.stream().filter(to -> to.id() != from.id() && remaining.getOrDefault(to.id(), 0) > 0)
                    .filter(to -> !blockedCorridor(from, to, roads))
                    .sorted(Comparator.comparingDouble(to -> Geo.distanceM(from.lat(), from.lng(), to.lat(), to.lng()))).toList();
            for (var to : candidates) {
                int assigned = Math.min(excess, remaining.get(to.id()));
                if (assigned <= 0) continue;
                transfers.add(new Transfer(from.id(), from.name(), to.id(), to.name(), assigned,
                        Math.round(Geo.distanceM(from.lat(), from.lng(), to.lat(), to.lng())),
                        "Kuş uçuşu aday eşleştirme; yürünebilir rota ve saha güvenliği yetkili tarafından doğrulanmalı."));
                remaining.put(to.id(), remaining.get(to.id()) - assigned);
                excess -= assigned;
                if (excess == 0) break;
            }
            unassigned += excess;
        }
        return new AssemblyPlan(loads, transfers, unassigned, List.of(
                "Doluluk ayrı saha sayımıdır; Güvendeyim bildirimleri doluluk olarak sayılmaz.",
                "30 dakikadan eski veya eksik sayımlar bilinmiyor kabul edilir; kapasite ayrılmaz.",
                "Kapalı, buzlanma işareti/ihbarı olan veya durumu bilinmeyen yolun yakınından geçen düz koridorlar elenir. Bu bir güvenli rota hesabı değildir."));
    }

    private static boolean blockedCorridor(AssemblyLoad from, AssemblyLoad to, List<RoadDto> roads) {
        var corridor = List.of(new double[]{from.lat(), from.lng()}, new double[]{to.lat(), to.lng()});
        // Sample the corridor every ~50 m so long road segments crossing it are also detected.
        int steps = Math.max(1, (int) Math.ceil(Geo.distanceM(from.lat(), from.lng(), to.lat(), to.lng()) / 50));
        for (var road : roads) {
            if (road.condition() != RoadCondition.CLOSED && road.condition() != RoadCondition.ICE
                    && road.condition() != RoadCondition.ICE_REPORTED && road.condition() != RoadCondition.UNKNOWN) continue;
            for (int i = 0; i <= steps; i++) {
                double t = (double) i / steps;
                if (Geo.distanceToLineM(from.lat() + (to.lat() - from.lat()) * t,
                        from.lng() + (to.lng() - from.lng()) * t, road.points()) < 100) return true;
            }
            if (road.points().stream().anyMatch(p -> Geo.distanceToLineM(p[0], p[1], corridor) < 100)) return true;
        }
        return false;
    }

    /** Approximate approach corridor only, never a navigable or safety-certified route. */
    public static int approachDelay(double lat, double lng, double toLat, double toLng, List<RoadDto> roads) {
        int delay = 0;
        int steps = Math.max(1, (int) Math.ceil(Geo.distanceM(lat, lng, toLat, toLng) / 50));
        for (var road : roads) {
            if (road.condition() == RoadCondition.NORMAL || road.condition() == RoadCondition.WET) continue;
            boolean near = false;
            for (int i = 0; i <= steps; i++) {
                double t = (double) i / steps;
                if (Geo.distanceToLineM(lat + (toLat - lat) * t, lng + (toLng - lng) * t, road.points()) < 100) {
                    near = true; break;
                }
            }
            if (!near) continue;
            if (road.condition() == RoadCondition.CLOSED || road.condition() == RoadCondition.UNKNOWN) return -1;
            delay = Math.max(delay, road.condition() == RoadCondition.ICE || road.condition() == RoadCondition.ICE_REPORTED ? 3 : road.condition() == RoadCondition.SNOW ? 2 : 1);
        }
        return delay;
    }

    /** Discrete minute simulation. Identical demand/scheduled services in both branches. */
    public static Forecast forecast(int initial, int arrivalsPerMinute, int regularSeats, int regularEta,
                                     int extraSeats, int extraEta) {
        if (initial < 0 || arrivalsPerMinute < 0 || regularSeats < 0 || extraSeats < 0 || regularEta < 1 || extraEta < 1)
            throw new IllegalArgumentException("Geçersiz kuyruk parametresi");
        int before = initial, after = initial, demand = initial, servedBefore = 0, servedAfter = 0;
        int waitBefore = 0, waitAfter = 0;
        List<QueuePoint> points = new ArrayList<>();
        points.add(new QueuePoint(0, before, after));
        for (int minute = 1; minute <= 30; minute++) {
            waitBefore += before; waitAfter += after;
            before += arrivalsPerMinute; after += arrivalsPerMinute; demand += arrivalsPerMinute;
            if (minute >= regularEta && (minute - regularEta) % 12 == 0) {
                int a = Math.min(before, regularSeats), b = Math.min(after, regularSeats);
                before -= a; after -= b; servedBefore += a; servedAfter += b;
            }
            if (minute == extraEta) {
                int boarded = Math.min(after, extraSeats); after -= boarded; servedAfter += boarded;
            }
            points.add(new QueuePoint(minute, before, after));
        }
        return new Forecast(points, demand, servedBefore, servedAfter, before, after, waitBefore, waitAfter,
                demand == 0 ? 0 : Math.round(waitBefore * 10.0 / demand) / 10.0,
                demand == 0 ? 0 : Math.round(waitAfter * 10.0 / demand) / 10.0);
    }
}
