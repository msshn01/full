import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/air_quality.dart';
import '../../data/earthquakes.dart';
import '../../data/weather.dart';
import '../../utils/tr_format.dart';
import 'air_quality_card.dart';
import 'earthquake_card.dart';
import 'weather_card.dart';

/// Ana sayfa (Emircan): günlük şehir bilgileri kartları.
/// Aşağı çekince (pull-to-refresh) tüm kartlar yenilenir.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<WeatherData> _weather;
  late Future<EarthquakeData> _quakes;
  late Future<AirQualityData> _air;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load({bool force = false}) {
    _weather = getWeather(forceRefresh: force);
    _quakes = getEarthquakes(forceRefresh: force);
    _air = getAirQuality(forceRefresh: force);
  }

  Future<void> _refresh() async {
    setState(() => _load(force: true));
    await Future.wait<Object>([_weather, _quakes, _air]);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
        children: [
          Text(TrFormat.greeting(now), style: text.headlineSmall),
          Text(TrFormat.longDate(now), style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.md),
          WeatherWarnings(future: _weather),
          WeatherCard(
            future: _weather,
            onRetry: () => setState(() => _load(force: true)),
          ),
          const SizedBox(height: AppSpacing.md),
          AirQualityCard(
            future: _air,
            onRetry: () => setState(() => _load(force: true)),
          ),
          const SizedBox(height: AppSpacing.md),
          EarthquakeCard(
            future: _quakes,
            onRetry: () => setState(() => _load(force: true)),
          ),
        ],
      ),
    );
  }
}
