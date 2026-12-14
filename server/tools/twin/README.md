# Dijital ikiz coğrafi verisi

`src/main/resources/twin/` altındaki dosyalar bu betiklerle **bir kez** üretildi; sunucu çalışırken dış servise gitmez.

| Dosya | Kaynak | Not |
|---|---|---|
| `roads.geojson` | OpenStreetMap (ODbL), Overpass API: Erzincan merkezde `highway=trunk/primary/secondary/tertiary` | ~4 m sadeleştirildi |
| `neighborhoods.geojson` | OpenStreetMap mahalle merkez noktaları (`place=suburb/quarter/neighbourhood`) | **Sınırlar yaklaşıktır**: merkez noktalarından Voronoi. **Nüfus tahminidir**: toplam ~150.000 alan ve merkeze yakınlığa göre dağıtıldı. TÜİK mahalle nüfuslarıyla değiştirilmeli. |

Yeniden üretmek için (Python 3 + numpy, scipy, shapely):

```
# Overpass'tan indir (bkz. sorgular betiklerin başında), sonra:
python build_roads.py roads.json ../../src/main/resources/twin/roads.geojson
python build_hoods.py hoods.json ../../src/main/resources/twin/neighborhoods.geojson
```

Overpass sorguları:
- Yollar: `[out:json];way["highway"~"^(trunk|primary|secondary|tertiary)$"](39.715,39.43,39.785,39.56);out geom tags;`
- Mahalleler: `[out:json];node["place"~"^(neighbourhood|quarter|suburb)$"](39.70,39.40,39.80,39.58);out tags;`

## Supabase'siz yerel demo sunucusu

Bellek içi H2 + örnek veri (`src/test/resources/local-demo-data.sql`, `build_demo_sql.py` ile üretildi). Kapanınca veri silinir.

```powershell
cd server; .\mvnw spring-boot:test-run "-Dspring-boot.run.main-class=com.bonanzasoft.sehir.LocalDemoServer"
```

Buzlu yol provası için sonuna `"-Dspring-boot.run.arguments=--app.twin.demo-weather=icy"` ekleyin (panelde "demo senaryosu" yazar).
Panel: `cd app; flutter run -d chrome -t lib/main_panel.dart --dart-define=API_BASE_URL=http://localhost:8080`
