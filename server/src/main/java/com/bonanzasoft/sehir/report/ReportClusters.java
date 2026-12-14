package com.bonanzasoft.sehir.report;

import com.bonanzasoft.sehir.report.ReportRepository.Row;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.EnumSet;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;

/**
 * Aynı sorunu anlatan ihbarları tek iş olarak gösterir: "çukuru 10 kişi bildirdi".
 *
 * <p>Hiçbir ihbar silinmez ya da değişmez, gruplar listelenirken hesaplanır. Böylece herkes kendi ihbarını
 * "Bildirimlerim"de görür ve yanlış birleşme veri kaybettirmez.
 *
 * <p>Aynı sayılma kuralı: aynı kategori ve durum, en çok {@value #RADIUS_M} m ve 14 gün ara, ikisi de tehlikeli
 * (aciliyet 4-5) ya da ikisi de sıradan. Yani tehlikeli ihbar sıradan bir ihbarın içinde kaybolmaz.
 */
final class ReportClusters {

    static final int RADIUS_M = 50;
    private static final Duration WINDOW = Duration.ofDays(14);
    private static final int DANGEROUS = 4;
    private static final int MAX_OTHER_TEXTS = 5;

    /** Kişiye ya da olaya özel kategoriler birleşmez: aynı binada iki yaralı iki ayrı iştir. */
    private static final Set<ReportCategory> MERGEABLE = EnumSet.of(ReportCategory.ALTYAPI_YOL,
            ReportCategory.AYDINLATMA, ReportCategory.SU_KANALIZASYON, ReportCategory.COP_CEVRE, ReportCategory.TRAFIK,
            ReportCategory.PARK_BAHCE, ReportCategory.GURULTU, ReportCategory.CEVRE_DUZENI, ReportCategory.KAR_BUZLANMA);

    /** {@code members.get(0)} grubun görünen ihbarıdır: en acil, eşitse en eski olan. */
    record Cluster(List<Row> members) {

        Row head() {
            return members.get(0);
        }

        /** Bu ihbarın sahibi dışında sorunu bildiren + destekleyen kişi sayısı. */
        int supportersExcept(Row row) {
            int supports = 0;
            int anonymous = 0;
            Set<String> devices = new HashSet<>();
            for (Row m : members) {
                supports += m.report().supportCount();
                if (m.deviceId() != null) {
                    devices.add(m.deviceId());
                } else if (m.report().id() != row.report().id()) {
                    anonymous++;
                }
            }
            devices.remove(row.deviceId());
            return supports + devices.size() + anonymous;
        }

        boolean reportedBy(String deviceId) {
            return members.stream().anyMatch(m -> Objects.equals(m.deviceId(), deviceId));
        }

        /** Yalnızca panel için: görünen ihbarın metni + diğer kişilerin yazdıkları. */
        String allTexts() {
            List<String> others = members.stream().skip(1).map(m -> m.report().description())
                    .filter(d -> d != null && !d.isBlank()).distinct().toList();
            String own = head().report().description();
            if (others.isEmpty()) {
                return own;
            }
            StringBuilder sb = new StringBuilder(own == null ? "" : own + "\n\n").append("Aynı sorunu bildirenler:");
            others.stream().limit(MAX_OTHER_TEXTS).forEach(d -> sb.append("\n• ").append(d));
            if (others.size() > MAX_OTHER_TEXTS) {
                sb.append("\n• … ve ").append(others.size() - MAX_OTHER_TEXTS).append(" bildirim daha");
            }
            return sb.toString();
        }
    }

    private final Map<Long, Cluster> byId = new HashMap<>();

    ReportClusters(List<Row> rows) {
        List<Row> sorted = rows.stream().sorted(Comparator.comparingInt((Row r) -> -r.report().urgency())
                .thenComparing(r -> r.report().createdAt()).thenComparing(r -> r.report().id())).toList();
        Map<String, List<Cluster>> byKind = new HashMap<>();
        for (Row row : sorted) {
            ReportDto r = row.report();
            List<Cluster> sameKind = byKind.computeIfAbsent(
                    r.category() + "|" + r.status() + "|" + (r.urgency() >= DANGEROUS), k -> new ArrayList<>());
            Cluster cluster = sameKind.stream().filter(c -> same(c.head().report(), r)).findFirst().orElse(null);
            if (cluster == null) {
                cluster = new Cluster(new ArrayList<>());
                sameKind.add(cluster);
            }
            cluster.members().add(row);
            byId.put(r.id(), cluster);
        }
    }

    /** Listede yoksa (çok eski) tek başına bir grup sayılır. */
    Cluster of(Row row) {
        Cluster c = byId.get(row.report().id());
        return c == null ? new Cluster(List.of(row)) : c;
    }

    /** Durum hariç aynı sorun mu? */
    static boolean same(ReportDto a, ReportDto b) {
        return mergeable(a) && mergeable(b) && a.category().equals(b.category())
                && (a.urgency() >= DANGEROUS) == (b.urgency() >= DANGEROUS)
                && Duration.between(a.createdAt(), b.createdAt()).abs().compareTo(WINDOW) <= 0
                && ReportService.distanceM(a.lat(), a.lng(), b) <= RADIUS_M;
    }

    private static boolean mergeable(ReportDto r) {
        // Konumsuz ihbarların hepsi şehir merkezinde durur, aynı yerde oldukları anlamına gelmez.
        return ("IHBAR".equals(r.type()) || "ARIZA".equals(r.type()))
                && !ReportService.NO_LOCATION.equals(r.neighborhood())
                && ReportCategory.parse(r.category()).filter(MERGEABLE::contains).isPresent();
    }
}
