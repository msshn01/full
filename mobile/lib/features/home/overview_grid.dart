import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../data/air_quality.dart';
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
import '../../widgets/motion.dart';
import '../../widgets/ui.dart';
import 'erzincan_hero.dart';
import 'news_carousel.dart';

/// Ana sayfa "Özet" görünümü: kalabalık metinler yerine her kategori için
/// tek bakışta okunan sade özet kartları.
/// Herhangi bir karta dokununca yalnızca o kategorinin detaylı ekranı açılır.
class HomeOverviewGrid extends StatelessWidget {
  const HomeOverviewGrid({
    super.key,
    required this.now,
    required this.onSelectCategory,
    required this.weatherFuture,
    required this.airFuture,
    required this.roadsFuture,
    required this.outagesFuture,
    required this.quakesFuture,
    required this.transitFuture,
    required this.pharmaciesFuture,
    required this.prayerFuture,
    required this.eventsFuture,
    required this.newsFuture,
  });

  final DateTime now;
  final ValueChanged<HomeCategory> onSelectCategory;
  final Future<WeatherData> weatherFuture;
  final Future<AirQualityData> airFuture;
  final Future<RoadsData> roadsFuture;
  final Future<OutagesData> outagesFuture;
  final Future<EarthquakeData> quakesFuture;
  final Future<TransitData> transitFuture;
  final Future<PharmaciesData> pharmaciesFuture;
  final Future<PrayerTimesData> prayerFuture;
  final Future<EventsData> eventsFuture;
  final Future<NewsData> newsFuture;

  void _open(HomeCategory c) {
    HapticFeedback.selectionClick();
    onSelectCategory(c);
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Büyük yazı boyutunda veya çok dar ekranda tek sütun: taşma sıfır, okuma rahat.
        final twoCols = constraints.maxWidth >= 320 && textScale < 1.45;

        final criticalCards = <Widget>[
          _WeatherSummaryTile(
            weatherFuture: weatherFuture,
            airFuture: airFuture,
            onTap: () => _open(HomeCategory.weather),
          ),
          _RoadsSummaryTile(
            future: roadsFuture,
            onTap: () => _open(HomeCategory.roads),
          ),
          _OutagesSummaryTile(
            future: outagesFuture,
            now: now,
            onTap: () => _open(HomeCategory.outages),
          ),
          _QuakesSummaryTile(
            future: quakesFuture,
            onTap: () => _open(HomeCategory.quakes),
          ),
        ];

        final dailyCards = <Widget>[
          _TransitSummaryTile(
            future: transitFuture,
            now: now,
            onTap: () => _open(HomeCategory.transit),
          ),
          _PharmaciesSummaryTile(
            future: pharmaciesFuture,
            onTap: () => _open(HomeCategory.pharmacies),
          ),
          _PrayerSummaryTile(
            future: prayerFuture,
            now: now,
            onTap: () => _open(HomeCategory.prayer),
          ),
          _CitySummaryTile(
            eventsFuture: eventsFuture,
            newsFuture: newsFuture,
            now: now,
            onTap: () => _open(HomeCategory.city),
          ),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: "Erzincan'dan Haberler",
              subtitle: 'Kendiliğinden kayar · okumak için habere dokunun',
              icon: Icons.newspaper_rounded,
              accent: AppColors.copper,
            ),
            NewsCarousel(future: newsFuture, onSeeAll: () => _open(HomeCategory.city)),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(
              title: 'Önemli Şehir Durumu',
              subtitle: 'Detay görmek için herhangi bir karta dokunun',
              icon: Icons.shield_outlined,
              accent: AppColors.brand,
            ),
            _TileGrid(cards: criticalCards, twoCols: twoCols),
            const SizedBox(height: AppSpacing.lg),
            const SectionHeader(
              title: 'Günlük Yaşam & Hizmetler',
              subtitle: 'Ulaşım, sağlık, vakitler ve şehir gündemi',
              icon: Icons.explore_outlined,
              accent: AppColors.alpineTeal,
            ),
            _TileGrid(cards: dailyCards, twoCols: twoCols),
          ],
        );
      },
    );
  }
}

class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.cards, required this.twoCols});

  final List<Widget> cards;
  final bool twoCols;

  @override
  Widget build(BuildContext context) {
    if (!twoCols) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            FadeSlideIn(
              delay: Duration(milliseconds: i * 45),
              child: cards[i],
            ),
            if (i != cards.length - 1) const SizedBox(height: 12),
          ],
        ],
      );
    }

    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += 2) {
      final left = cards[i];
      final right = i + 1 < cards.length ? cards[i + 1] : null;
      rows.add(
        FadeSlideIn(
          delay: Duration(milliseconds: (i ~/ 2) * 55),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: left),
                const SizedBox(width: 12),
                Expanded(child: right ?? const SizedBox.shrink()),
              ],
            ),
          ),
        ),
      );
      if (i + 2 < cards.length) rows.add(const SizedBox(height: 12));
    }
    return Column(children: rows);
  }
}

/// Tek bakışta okunabilir sade özet kartı şablonu.
class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.headline,
    required this.caption,
    required this.onTap,
    this.badge,
    this.badgeLevel,
    this.live = false,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String headline;
  final String caption;
  final VoidCallback onTap;
  final String? badge;
  final StatusLevel? badgeLevel;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      button: true,
      label: '$title: $headline. $caption. Detayları açmak için dokunun.',
      excludeSemantics: true,
      child: PressableScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.cardSurface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: badgeLevel == StatusLevel.danger
                  ? AppColors.danger.withValues(alpha: 0.45)
                  : scheme.outlineVariant,
              width: badgeLevel == StatusLevel.danger ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.brandDeep.withValues(alpha: 0.05),
                blurRadius: 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(icon, color: accent, size: 22),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: (badge != null && badgeLevel != null)
                          ? Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                              decoration: BoxDecoration(
                                color: badgeLevel!.background,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (live)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 2),
                                      child: PulseDot(color: badgeLevel!.color, size: 5),
                                    ),
                                  Flexible(
                                    child: Text(
                                      badge!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.bodySmall?.copyWith(
                                        color: badgeLevel!.color,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Icon(Icons.arrow_forward_ios_rounded, size: 15, color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                headline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                caption,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeatherSummaryTile extends StatelessWidget {
  const _WeatherSummaryTile({
    required this.weatherFuture,
    required this.airFuture,
    required this.onTap,
  });

  final Future<WeatherData> weatherFuture;
  final Future<AirQualityData> airFuture;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WeatherData>(
      future: weatherFuture,
      builder: (context, snap) {
        final w = snap.data;
        return FutureBuilder<AirQualityData>(
          future: airFuture,
          builder: (context, airSnap) {
            final aqi = airSnap.data;
            final headline = w == null ? '—' : '${w.current.temperature.round()}° · ${WeatherCode.label(w.current.code)}';
            final caption = w == null
                ? 'Hava durumu alınıyor…'
                : 'Hissedilen ${w.current.feelsLike.round()}°${aqi != null ? ' · Hava ${aqi.category.label}' : ''}';
            return _SummaryTile(
              icon: w == null ? Icons.wb_sunny_rounded : WeatherCode.icon(w.current.code),
              accent: AppColors.weatherAccent,
              title: 'Hava & Kalite',
              headline: headline,
              caption: caption,
              onTap: onTap,
            );
          },
        );
      },
    );
  }
}

class _RoadsSummaryTile extends StatelessWidget {
  const _RoadsSummaryTile({required this.future, required this.onTap});

  final Future<RoadsData> future;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RoadsData>(
      future: future,
      builder: (context, snap) {
        final roads = snap.data?.roads ?? const <Road>[];
        final closed = roads.where((r) => r.status == RoadStatus.closed).length;
        final caution = roads.where((r) => r.status == RoadStatus.caution).length;

        final headline = roads.isEmpty
            ? '—'
            : closed > 0
                ? '$closed yol kapalı'
                : caution > 0
                    ? '$caution geçitte dikkat'
                    : 'Tüm yollar açık';
        final caption = roads.isEmpty
            ? 'Geçit durumu alınıyor…'
            : 'Sakaltutan, Kızıldağ ve Kemah';
        final level = roads.isEmpty
            ? null
            : closed > 0
                ? StatusLevel.danger
                : caution > 0
                    ? StatusLevel.warning
                    : StatusLevel.ok;
        final badge = roads.isEmpty
            ? null
            : closed > 0
                ? 'Kapalı'
                : caution > 0
                    ? 'Dikkat'
                    : 'Açık';

        return _SummaryTile(
          icon: Icons.directions_car_rounded,
          accent: AppColors.roadAccent,
          title: 'Yol & Geçitler',
          headline: headline,
          caption: caption,
          badge: badge,
          badgeLevel: level,
          live: closed > 0,
          onTap: onTap,
        );
      },
    );
  }
}

class _OutagesSummaryTile extends StatelessWidget {
  const _OutagesSummaryTile({required this.future, required this.now, required this.onTap});

  final Future<OutagesData> future;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OutagesData>(
      future: future,
      builder: (context, snap) {
        final d = snap.data;
        final items = d?.items ?? const <Outage>[];
        final ongoing = items.where((o) => o.isOngoing(now)).toList();

        final headline = d == null
            ? '—'
            : ongoing.isNotEmpty
                ? '${ongoing.length} aktif kesinti'
                : items.isEmpty
                    ? 'Kesinti yok'
                    : '${items.length} planlı kesinti';
        final caption = d == null
            ? 'Kesintiler alınıyor…'
            : ongoing.isNotEmpty
                ? '${ongoing.first.type.label} · ${ongoing.first.area}'
                : items.isNotEmpty
                    ? '${items.first.type.label} · ${items.first.area}'
                    : 'Elektrik, su ve doğalgaz normal';
        final level = d == null
            ? null
            : ongoing.isNotEmpty
                ? StatusLevel.danger
                : items.isEmpty
                    ? StatusLevel.ok
                    : StatusLevel.warning;
        final badge = d == null
            ? null
            : ongoing.isNotEmpty
                ? 'Aktif'
                : items.isEmpty
                    ? 'Normal'
                    : 'Planlı';

        return _SummaryTile(
          icon: Icons.bolt_rounded,
          accent: AppColors.warning,
          title: 'Kesintiler',
          headline: headline,
          caption: caption,
          badge: badge,
          badgeLevel: level,
          live: ongoing.isNotEmpty,
          onTap: onTap,
        );
      },
    );
  }
}

class _QuakesSummaryTile extends StatelessWidget {
  const _QuakesSummaryTile({required this.future, required this.onTap});

  final Future<EarthquakeData> future;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EarthquakeData>(
      future: future,
      builder: (context, snap) {
        final d = snap.data;
        final alert = d?.recentNearAlert;
        final latest = (d != null && d.near.isNotEmpty) ? d.near.first : null;
        String mag(double m) => m.toStringAsFixed(1).replaceAll('.', ',');

        final headline = d == null
            ? '—'
            : alert != null
                ? 'M ${mag(alert.magnitude)} Uyarı'
                : latest != null
                    ? 'Son M ${mag(latest.magnitude)}'
                    : 'Sakin';
        final caption = d == null
            ? 'AFAD verisi alınıyor…'
            : alert != null
                ? '${alert.place} · ${TrFormat.ago(alert.time)}'
                : latest != null
                    ? '${latest.place} · ${TrFormat.ago(latest.time)}'
                    : 'Erzincan çevresinde kayıt yok';

        return _SummaryTile(
          icon: Icons.waves_rounded,
          accent: AppColors.crisis,
          title: 'Son Depremler',
          headline: headline,
          caption: caption,
          badge: alert != null ? 'Dikkat' : (d != null ? 'AFAD' : null),
          badgeLevel: alert != null ? StatusLevel.danger : (d != null ? StatusLevel.info : null),
          live: alert != null,
          onTap: onTap,
        );
      },
    );
  }
}

class _TransitSummaryTile extends StatelessWidget {
  const _TransitSummaryTile({required this.future, required this.now, required this.onTap});

  final Future<TransitData> future;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<TransitData>(
      future: future,
      builder: (context, snap) {
        final lines = snap.data?.lines ?? const <BusLine>[];
        BusLine? soonestLine;
        int? soonestMin;
        for (final l in lines) {
          final next = l.nextDepartures(now);
          if (next.isEmpty) continue;
          final mins = next.first.difference(now).inMinutes;
          if (soonestMin == null || mins < soonestMin) {
            soonestMin = mins;
            soonestLine = l;
          }
        }

        final headline = lines.isEmpty
            ? '—'
            : soonestMin != null
                ? (soonestMin == 0 ? 'Şimdi kalkıyor' : '$soonestMin dk sonra')
                : 'Seferler bitti';
        final caption = lines.isEmpty
            ? 'Hatlar yükleniyor…'
            : soonestLine != null
                ? 'Hat ${soonestLine.code} · ${soonestLine.name}'
                : '${lines.length} belediye otobüs hattı';

        return _SummaryTile(
          icon: Icons.directions_bus_rounded,
          accent: AppColors.transitAccent,
          title: 'Toplu Taşıma',
          headline: headline,
          caption: caption,
          onTap: onTap,
        );
      },
    );
  }
}

class _PharmaciesSummaryTile extends StatelessWidget {
  const _PharmaciesSummaryTile({required this.future, required this.onTap});

  final Future<PharmaciesData> future;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PharmaciesData>(
      future: future,
      builder: (context, snap) {
        final items = snap.data?.items ?? const <Pharmacy>[];
        final headline = items.isEmpty ? 'Nöbetçi liste' : '${items.length} eczane açık';
        final caption = items.isEmpty ? 'e-Devlet resmî liste' : '${items.first.name} ve diğerleri';
        return _SummaryTile(
          icon: Icons.local_pharmacy_rounded,
          accent: AppColors.success,
          title: 'Nöbetçi Eczane',
          headline: headline,
          caption: caption,
          onTap: onTap,
        );
      },
    );
  }
}

class _PrayerSummaryTile extends StatelessWidget {
  const _PrayerSummaryTile({required this.future, required this.now, required this.onTap});

  final Future<PrayerTimesData> future;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PrayerTimesData>(
      future: future,
      builder: (context, snap) {
        final next = snap.data?.next(now);
        final left = next?.time.difference(now);
        final leftText = left == null
            ? 'Vakitler alınıyor…'
            : left.inHours == 0
                ? '${left.inMinutes % 60} dk kaldı'
                : '${left.inHours} sa ${left.inMinutes % 60} dk kaldı';

        return _SummaryTile(
          icon: Icons.mosque_rounded,
          accent: AppColors.prayerAccent,
          title: 'Namaz Vakitleri',
          headline: next == null ? '—' : '${next.name} ${TrFormat.time(next.time)}',
          caption: leftText,
          onTap: onTap,
        );
      },
    );
  }
}

class _CitySummaryTile extends StatelessWidget {
  const _CitySummaryTile({
    required this.eventsFuture,
    required this.newsFuture,
    required this.now,
    required this.onTap,
  });

  final Future<EventsData> eventsFuture;
  final Future<NewsData> newsFuture;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EventsData>(
      future: eventsFuture,
      builder: (context, evSnap) {
        return FutureBuilder<NewsData>(
          future: newsFuture,
          builder: (context, newsSnap) {
            final marketsToday = evSnap.data?.marketsOn(now).length ?? 0;
            final newsCount = newsSnap.data?.items.length ?? 0;
            final headline = marketsToday > 0 ? '$marketsToday semt pazarı' : 'Haber & Etkinlik';
            final caption = newsCount > 0 ? '$newsCount Erzincan haberi ve etkinlikler' : 'Pazarlar, etkinlikler, haberler';
            return _SummaryTile(
              icon: Icons.explore_rounded,
              accent: AppColors.eventAccent,
              title: 'Şehirde Bugün',
              headline: headline,
              caption: caption,
              onTap: onTap,
            );
          },
        );
      },
    );
  }
}
