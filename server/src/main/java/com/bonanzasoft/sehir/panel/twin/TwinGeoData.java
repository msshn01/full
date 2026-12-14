package com.bonanzasoft.sehir.panel.twin;

import java.io.IOException;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/**
 * Dijital ikizin sabit coğrafi verisi: ana yollar ve mahalleler ({@code resources/twin/*.geojson}).
 * OpenStreetMap'ten bir kez üretildi (bkz. {@code server/tools/twin/README.md}); çalışırken dış servise gidilmez.
 * Dosya yoksa ya da bozuksa liste boş kalır, sunucu yine açılır.
 */
@Component
public class TwinGeoData {

    /** Noktalar {lat, lng}. */
    public record Road(String id, String name, String roadClass, List<double[]> points, double lengthM) {
    }

    /** rings: ilk halka dış sınır; noktalar {lat, lng}. */
    public record Neighborhood(String id, String name, double centerLat, double centerLng, int population,
                               String populationSource, String boundarySource, List<List<List<double[]>>> polygons) {

        public boolean contains(double lat, double lng) {
            for (List<List<double[]>> rings : polygons) {
                if (Geo.contains(rings, lat, lng)) {
                    return true;
                }
            }
            return false;
        }
    }

    private static final Logger log = LoggerFactory.getLogger(TwinGeoData.class);

    private final List<Road> roads;
    private final List<Neighborhood> neighborhoods;

    public TwinGeoData() {
        JsonMapper mapper = JsonMapper.builder().build();
        this.roads = load(mapper, "twin/roads.geojson", TwinGeoData::parseRoads);
        this.neighborhoods = load(mapper, "twin/neighborhoods.geojson", TwinGeoData::parseNeighborhoods);
        log.info("Dijital ikiz: {} yol, {} mahalle yüklendi", roads.size(), neighborhoods.size());
    }

    public List<Road> roads() {
        return roads;
    }

    public List<Neighborhood> neighborhoods() {
        return neighborhoods;
    }

    /** Noktanın düştüğü mahalle; hiçbirine düşmüyorsa en yakın merkez (yaklaşık sınırlar yüzünden). */
    public Neighborhood neighborhoodAt(double lat, double lng) {
        Neighborhood nearest = null;
        double best = Double.MAX_VALUE;
        for (Neighborhood n : neighborhoods) {
            if (n.contains(lat, lng)) {
                return n;
            }
            double d = Geo.distanceM(lat, lng, n.centerLat(), n.centerLng());
            if (d < best) {
                best = d;
                nearest = n;
            }
        }
        return best < 1500 ? nearest : null;
    }

    private interface Parser<T> {
        List<T> parse(JsonNode root);
    }

    private static <T> List<T> load(JsonMapper mapper, String path, Parser<T> parser) {
        ClassPathResource res = new ClassPathResource(path);
        if (!res.exists()) {
            log.warn("Dijital ikiz verisi yok: {}", path);
            return List.of();
        }
        try (InputStream in = res.getInputStream()) {
            return List.copyOf(parser.parse(mapper.readTree(in)));
        } catch (IOException | RuntimeException e) {
            log.warn("Dijital ikiz verisi okunamadı ({}): {}", path, e.toString());
            return List.of();
        }
    }

    private static List<Road> parseRoads(JsonNode root) {
        List<Road> out = new ArrayList<>();
        for (JsonNode f : root.path("features")) {
            JsonNode p = f.path("properties");
            List<double[]> pts = ring(f.path("geometry").path("coordinates"));
            if (pts.size() < 2) {
                continue;
            }
            out.add(new Road(p.path("id").asString(), p.path("name").asString(), p.path("class").asString(),
                    pts, Geo.lengthM(pts)));
        }
        return out;
    }

    private static List<Neighborhood> parseNeighborhoods(JsonNode root) {
        List<Neighborhood> out = new ArrayList<>();
        for (JsonNode f : root.path("features")) {
            JsonNode p = f.path("properties");
            JsonNode g = f.path("geometry");
            List<List<List<double[]>>> polygons = new ArrayList<>();
            if ("Polygon".equals(g.path("type").asString())) {
                polygons.add(rings(g.path("coordinates")));
            } else {
                for (JsonNode poly : g.path("coordinates")) {
                    polygons.add(rings(poly));
                }
            }
            JsonNode c = p.path("center");
            out.add(new Neighborhood(p.path("id").asString(), p.path("name").asString(),
                    c.path(0).asDouble(), c.path(1).asDouble(), p.path("population").asInt(),
                    p.path("populationSource").asString("ESTIMATE"), p.path("boundarySource").asString(""),
                    polygons));
        }
        return out;
    }

    private static List<List<double[]>> rings(JsonNode coords) {
        List<List<double[]>> rings = new ArrayList<>();
        for (JsonNode r : coords) {
            rings.add(ring(r));
        }
        return rings;
    }

    /** GeoJSON [lng, lat] → {lat, lng}. */
    private static List<double[]> ring(JsonNode coords) {
        List<double[]> pts = new ArrayList<>();
        for (JsonNode xy : coords) {
            pts.add(new double[] {xy.path(1).asDouble(), xy.path(0).asDouble()});
        }
        return pts;
    }
}
