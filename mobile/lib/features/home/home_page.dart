import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../data/air_quality.dart';
import '../../data/announcements.dart';
import '../../data/earthquakes.dart';
import '../../data/events.dart';
import '../../data/news.dart';
import '../../data/outages.dart';
import '../../data/pharmacies.dart';
import '../../data/prayer_times.dart';
import '../../data/roads.dart';
import '../../data/transit.dart';
import '../../data/weather.dart';
import '../../utils/tr_format.dart';
import 'air_quality_card.dart';
import 'announcements_banner.dart';
import 'earthquake_card.dart';
import 'events_card.dart';
import 'news_card.dart';
import 'outages_card.dart';
import 'pharmacies_card.dart';
import 'prayer_card.dart';
import 'roads_card.dart';
import 'transit_card.dart';
import 'weather_card.dart';

/// Ana sayfa (Emircan): günlük şehir bilgileri kartları.
/// Aşağı çekince (pull-to-refresh) tüm kartlar yenilenir.
/// Her kart kendi verisini bağımsız yükler: biri hata verse diğerleri etkilenmez.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<WeatherData> _weather;
  late Future<OutagesData> _outages;
  late Future<RoadsData> _roads;
  late Future<AirQualityData> _air;
  late Future<EarthquakeData> _quakes;
  late Future<PharmaciesData> _pharmacies;
  late Future<NewsData> _news;
  late Future<AnnouncementsData> _announcements;
  late Future<PrayerTimesData> _prayer;
  late Future<EventsData> _events;
  late Future<TransitData> _transit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load({bool force = false}) {
    _weather = getWeather(forceRefresh: force);
    _outages = getOutages(forceRefresh: force);
    _roads = getRoads(); // hava durumunu önbellekten kullanır
    _air = getAirQuality(forceRefresh: force);
    _quakes = getEarthquakes(forceRefresh: force);
    _pharmacies = getPharmacies(forceRefresh: force);
    _news = getNews(forceRefresh: force);
    _announcements = getAnnouncements(forceRefresh: force);
    _prayer = getPrayerTimes(forceRefresh: force);
    _events = getEvents(forceRefresh: force);
    _transit = getTransit(forceRefresh: force);
  }

  void _reload() => setState(() => _load(force: true));

  Future<void> _refresh() async {
    _reload();
    await Future.wait<Object>([_weather, _outages, _roads, _air, _quakes, _pharmacies, _news, _announcements, _prayer, _events, _transit]);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    const gap = SizedBox(height: AppSpacing.md);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
        children: [
          Text(
            [TrFormat.greeting(now), if (AppScope.of(context).user != null) AppScope.of(context).user!.firstName].join(', '),
            style: text.headlineSmall,
          ),
          Text(TrFormat.longDate(now), style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
          gap,
          AnnouncementsBanner(future: _announcements),
          WeatherWarnings(future: _weather),
          WeatherCard(future: _weather, onRetry: _reload),
          gap,
          PrayerCard(future: _prayer, onRetry: _reload),
          gap,
          OutagesCard(future: _outages),
          gap,
          RoadsCard(future: _roads, onRetry: _reload),
          gap,
          TransitCard(future: _transit),
          gap,
          AirQualityCard(future: _air, onRetry: _reload),
          gap,
          EarthquakeCard(future: _quakes, onRetry: _reload),
          gap,
          PharmaciesCard(future: _pharmacies),
          gap,
          EventsCard(future: _events),
          gap,
          NewsCard(future: _news, onRetry: _reload),
        ],
      ),
    );
  }
}
