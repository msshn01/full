"""OSM mahalle merkez noktalarından yaklaşık mahalle sınırları (Voronoi) + tahmini nüfus."""
import json, sys, math
from collections import defaultdict
import numpy as np
from scipy.spatial import Voronoi
from shapely.geometry import Polygon, MultiPoint, box, mapping
from shapely.ops import unary_union

src, out = sys.argv[1], sys.argv[2]
d = json.load(open(src, encoding='utf-8'))
LAT0, LAT1, LON0, LON1 = 39.722, 39.780, 39.440, 39.545   # Erzincan merkez yerleşim alanı
pts = defaultdict(list)
for e in d['elements']:
    n = e['tags'].get('name')
    if not n or n == '?':
        continue
    n = n.replace(' Mah.', '')
    if LAT0 <= e['lat'] <= LAT1 and LON0 <= e['lon'] <= LON1:
        pts[n].append((e['lon'], e['lat']))
names = sorted(pts)
xy = np.array([np.mean(pts[n], axis=0) for n in names])

# Uzak noktalar ekleyerek her hücreyi sonlu yap
far = [[LON0 - 1, LAT0 - 1], [LON0 - 1, LAT1 + 1], [LON1 + 1, LAT0 - 1], [LON1 + 1, LAT1 + 1]]
vor = Voronoi(np.vstack([xy, far]))
clip = MultiPoint([tuple(p) for p in xy]).convex_hull.buffer(0.007, join_style=2).intersection(
    box(LON0 - 0.004, LAT0 - 0.004, LON1 + 0.004, LAT1 + 0.004))

center = np.array([39.4920, 39.7380])   # Çarşı
TOTAL = 150000  # varsayım: Erzincan merkez kent nüfusu (yaklaşık), mahallelere dağıtılır
cells = []
for i, n in enumerate(names):
    region = vor.regions[vor.point_region[i]]
    poly = Polygon([vor.vertices[j] for j in region]).intersection(clip)
    if poly.is_empty:
        continue
    poly = poly.simplify(0.0002)
    # merkeze yakın mahalleler daha yoğun kabul edilir
    km = math.dist(xy[i], center) * 95
    weight = poly.area * (1.6 if km < 1.5 else 1.0 if km < 3.5 else 0.55)
    cells.append((n, poly, weight, xy[i]))
wsum = sum(c[2] for c in cells)
feats = []
for n, poly, w, c in cells:
    geom = mapping(poly)
    def r(coords): return [[round(x, 5), round(y, 5)] for x, y in coords]
    if geom['type'] == 'Polygon':
        geom = {'type': 'Polygon', 'coordinates': [r(ring) for ring in geom['coordinates']]}
    else:
        geom = {'type': 'MultiPolygon', 'coordinates': [[r(ring) for ring in p] for p in geom['coordinates']]}
    feats.append({'type': 'Feature', 'geometry': geom, 'properties': {
        'id': n.lower().replace(' ', '-'), 'name': n,
        'center': [round(c[1], 5), round(c[0], 5)],
        'population': int(round(TOTAL * w / wsum, -1)), 'populationSource': 'ESTIMATE',
        'boundarySource': 'VORONOI_FROM_OSM_POINTS'}})
fc = {'type': 'FeatureCollection',
      'metadata': {'source': 'OpenStreetMap katkıcıları (ODbL) — mahalle merkez noktaları',
                   'note': 'Sınırlar yaklaşıktır (merkez noktalarından Voronoi). Nüfus tahminidir: toplam ~150.000 alan ve merkeze yakınlıkla dağıtıldı; TÜİK verisiyle değiştirilmelidir.',
                   'generated': '2026-12-14'},
      'features': feats}
json.dump(fc, open(out, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print(len(feats), 'mahalle', sum(f['properties']['population'] for f in feats), 'kişi')
