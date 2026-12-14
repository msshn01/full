package com.bonanzasoft.sehir.panel.twin;

import java.util.List;

/** Küçük coğrafya yardımcıları. Şehir ölçeğinde düz (eşdikdörtgen) izdüşüm yeterli. Noktalar {lat, lng}. */
final class Geo {

    private static final double M_PER_DEG_LAT = 111_320.0;

    private Geo() {
    }

    static double metersPerDegLng(double lat) {
        return M_PER_DEG_LAT * Math.cos(Math.toRadians(lat));
    }

    static double distanceM(double lat1, double lng1, double lat2, double lng2) {
        double dy = (lat2 - lat1) * M_PER_DEG_LAT;
        double dx = (lng2 - lng1) * metersPerDegLng((lat1 + lat2) / 2);
        return Math.hypot(dx, dy);
    }

    /** Noktanın bir çizgiye (nokta listesi) en kısa uzaklığı, metre. */
    static double distanceToLineM(double lat, double lng, List<double[]> line) {
        if (line.isEmpty()) {
            return Double.MAX_VALUE;
        }
        if (line.size() == 1) {
            return distanceM(lat, lng, line.get(0)[0], line.get(0)[1]);
        }
        double kx = metersPerDegLng(lat);
        double best = Double.MAX_VALUE;
        for (int i = 1; i < line.size(); i++) {
            double[] a = line.get(i - 1);
            double[] b = line.get(i);
            double ax = (a[1] - lng) * kx;
            double ay = (a[0] - lat) * M_PER_DEG_LAT;
            double bx = (b[1] - lng) * kx;
            double by = (b[0] - lat) * M_PER_DEG_LAT;
            double dx = bx - ax;
            double dy = by - ay;
            double len2 = dx * dx + dy * dy;
            double t = len2 == 0 ? 0 : Math.max(0, Math.min(1, -(ax * dx + ay * dy) / len2));
            best = Math.min(best, Math.hypot(ax + t * dx, ay + t * dy));
        }
        return best;
    }

    static double lengthM(List<double[]> line) {
        double sum = 0;
        for (int i = 1; i < line.size(); i++) {
            sum += distanceM(line.get(i - 1)[0], line.get(i - 1)[1], line.get(i)[0], line.get(i)[1]);
        }
        return sum;
    }

    /** Çok halkalı çokgen (ilk halka dış sınır, diğerleri delik) içinde mi? Işın atma yöntemi. */
    static boolean contains(List<List<double[]>> rings, double lat, double lng) {
        boolean inside = false;
        for (List<double[]> ring : rings) {
            if (inRing(ring, lat, lng)) {
                inside = !inside;
            }
        }
        return inside;
    }

    private static boolean inRing(List<double[]> ring, double lat, double lng) {
        boolean in = false;
        for (int i = 0, j = ring.size() - 1; i < ring.size(); j = i++) {
            double yi = ring.get(i)[0];
            double xi = ring.get(i)[1];
            double yj = ring.get(j)[0];
            double xj = ring.get(j)[1];
            if ((yi > lat) != (yj > lat) && lng < (xj - xi) * (lat - yi) / (yj - yi) + xi) {
                in = !in;
            }
        }
        return in;
    }
}
