"""OSM yollarını (trunk/primary/secondary/tertiary) sade bir GeoJSON'a çevirir."""
import json, sys
from shapely.geometry import LineString
src, out = sys.argv[1], sys.argv[2]
d = json.load(open(src, encoding='utf-8'))
LABEL = {'trunk': 'Ana yol', 'primary': 'Birincil yol', 'secondary': 'İkincil yol', 'tertiary': 'Bağlantı yolu'}
feats = []
for e in d['elements']:
    g = e.get('geometry') or []
    if len(g) < 2:
        continue
    t = e['tags']
    line = LineString([(p['lon'], p['lat']) for p in g]).simplify(0.00004)
    coords = [[round(x, 5), round(y, 5)] for x, y in line.coords]
    name = t.get('name') or (t.get('ref') and f"{t['ref']} yolu") or LABEL[t['highway']]
    feats.append({'type': 'Feature', 'geometry': {'type': 'LineString', 'coordinates': coords},
                  'properties': {'id': f"w{e['id']}", 'name': name, 'class': t['highway'],
                                 'named': bool(t.get('name'))}})
fc = {'type': 'FeatureCollection',
      'metadata': {'source': 'OpenStreetMap katkıcıları (ODbL), Overpass API ile indirildi',
                   'note': 'Erzincan merkez: trunk/primary/secondary/tertiary yollar, ~4 m sadeleştirildi.',
                   'generated': '2026-12-14'},
      'features': feats}
json.dump(fc, open(out, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
print(len(feats), 'yol', sum(len(f['geometry']['coordinates']) for f in feats), 'nokta')
