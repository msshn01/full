import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../core/app_navigator.dart';
import '../../core/services.dart';
import '../../data/air_quality.dart';
import '../../data/announcements.dart';
import '../../data/briefing.dart';
import '../../data/earthquakes.dart';
import '../../data/events.dart';
import '../../data/news.dart';
import '../../data/outages.dart';
import '../../data/pharmacies.dart';
import '../../data/prayer_times.dart';
import '../../data/roads.dart';
import '../../data/transit.dart';
import '../../data/weather.dart';
import 'air_quality_card.dart';
import 'announcements_banner.dart';
import 'briefing_card.dart';
import 'earthquake_card.dart';
import 'erzincan_hero.dart';
import 'events_card.dart';
import 'news_card.dart';
import 'outages_card.dart';
import 'overview_grid.dart';
import 'pharmacies_card.dart';
import 'prayer_card.dart';
import 'roads_card.dart';
import 'transit_card.dart';
import 'weather_card.dart';

/// Ana sayfa (Emircan):
/// - Varsayılan olarak sade, tek bakışta okunan "Özet" ekranı açılır.
/// - Üstteki kaydırmalı kategori şeridinden (veya bir özet kartından) bir kategori
///   seçilince ana sayfada YALNIZCA o kategorinin detaylı kartları görünür.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _scrollController = ScrollController();
  HomeCategory _selected = HomeCategory.overview;
  int _slideDirection = 1;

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
  late Future<Briefing?> _briefing;

  AppNavigator? _navigator;
  Timer? _announcementTimer;

  /// Panelden yeni duyuru yayınlanınca ana sayfaya bu sürede gelir.
  static const announcementRefresh = Duration(seconds: 20);

  @override
  void initState() {
    super.initState();
    _load();
    _announcementTimer = Timer.periodic(
      announcementRefresh,
      (_) => _refreshAnnouncements(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_navigator == null) {
      _navigator = ServicesScope.of(context).navigator;
      _navigator!.addListener(_onNavigate);
    }
  }

  @override
  void dispose() {
    _announcementTimer?.cancel();
    _navigator?.removeListener(_onNavigate);
    _scrollController.dispose();
    super.dispose();
  }

  /// Uygulama öndeyken duyuruları sessizce yeniler (eski veri yenisi gelene kadar ekranda kalır).
  void _refreshAnnouncements() {
    if (!mounted) return;
    final life = WidgetsBinding.instance.lifecycleState;
    if (life != null && life != AppLifecycleState.resumed) return;
    setState(() => _announcements = getAnnouncements());
  }

  /// Asistanın "ilgili karta git" isteği: bölümü kategoriye çevirip açar.
  void _onNavigate() {
    final section = _navigator?.takeSection(AppTab.home);
    if (section == null || !mounted) return;
    _selectCategory(categoryForSection(section));
  }

  /// API sözleşmesindeki `DAILY` bölüm adları → ana sayfa kategorileri.
  static HomeCategory categoryForSection(String section) =>
      switch (section.toLowerCase()) {
        'weather' || 'air_quality' => HomeCategory.weather,
        'roads' => HomeCategory.roads,
        'outages' => HomeCategory.outages,
        'earthquakes' => HomeCategory.quakes,
        'pharmacies' => HomeCategory.pharmacies,
        'transit' => HomeCategory.transit,
        'prayer' => HomeCategory.prayer,
        'news' || 'events' => HomeCategory.city,
        _ => HomeCategory.overview,
      };

  void _load({bool force = false}) {
    _weather = getWeather(forceRefresh: force);
    _outages = getOutages(forceRefresh: force);
    _roads = getRoads(); // _weather bekleyen isteğini paylaşır (TimedCache)
    _air = getAirQuality(forceRefresh: force);
    _quakes = getEarthquakes(forceRefresh: force);
    _pharmacies = getPharmacies(forceRefresh: force);
    _news = getNews(forceRefresh: force);
    _announcements = getAnnouncements(forceRefresh: force);
    _prayer = getPrayerTimes(forceRefresh: force);
    _events = getEvents(forceRefresh: force);
    _transit = getTransit(forceRefresh: force);
    _briefing = getBriefing();
  }

  void _reload() => setState(() => _load(force: true));

  Future<void> _refresh() async {
    _reload();
    await Future.wait<Object>([
      _weather,
      _outages,
      _roads,
      _air,
      _quakes,
      _pharmacies,
      _news,
      _announcements,
      _prayer,
      _events,
      _transit,
    ]);
  }

  void _selectCategory(HomeCategory category) {
    if (_selected == category) return;
    setState(() {
      _slideDirection = category.index >= _selected.index ? 1 : -1;
      _selected = category;
    });
    if (_scrollController.hasClients && _scrollController.offset > 24) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        controller: _scrollController,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          ErzincanHeroHeader(
            now: now,
            selected: _selected,
            onSelect: _selectCategory,
            weatherFuture: _weather,
            roadsFuture: _roads,
            outagesFuture: _outages,
            quakesFuture: _quakes,
            prayerFuture: _prayer,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              0,
            ),
            child: AnimatedSwitcher(
              // Kısa ve hafif geçiş: büyük içerikte ölçekleme (Scale) kasma yapıyordu.
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              // Eski içerik üstte kalmasın, yeni içerik hemen yerleşsin.
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, animation) {
                final isIncoming = child.key == ValueKey(_selected);
                final dx = isIncoming
                    ? 0.05 * _slideDirection
                    : -0.03 * _slideDirection;
                final slide = Tween<Offset>(
                  begin: Offset(dx, 0),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(position: slide, child: child),
                );
              },
              child: KeyedSubtree(
                key: ValueKey(_selected),
                child: _buildCategoryBody(context, now),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBody(BuildContext context, DateTime now) {
    if (_selected == HomeCategory.overview) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tek uyarı alanı: duyuru ve hava uyarılarından yalnız en önemlisi, bir kez.
          HomeAlert(announcements: _announcements, weather: _weather),
          // Sunucudaki "Günün özeti" (sunucuya ulaşılamazsa görünmez)
          BriefingCard(future: _briefing),
          // Sade, tek bakışta okunabilir özet kartları
          HomeOverviewGrid(
            now: now,
            onSelectCategory: _selectCategory,
            weatherFuture: _weather,
            airFuture: _air,
            roadsFuture: _roads,
            outagesFuture: _outages,
            quakesFuture: _quakes,
            transitFuture: _transit,
            pharmaciesFuture: _pharmacies,
            prayerFuture: _prayer,
            eventsFuture: _events,
            newsFuture: _news,
          ),
        ],
      );
    }

    // Seçilen kategorinin odaklı detaylı görünümü
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FocusedCategoryBar(
          category: _selected,
          onBack: () {
            HapticFeedback.selectionClick();
            _selectCategory(HomeCategory.overview);
          },
        ),
        const SizedBox(height: 12),
        ...switch (_selected) {
          HomeCategory.overview => const <Widget>[],
          HomeCategory.weather => [
            WeatherWarnings(future: _weather),
            WeatherCard(future: _weather, onRetry: _reload),
            const SizedBox(height: AppSpacing.md),
            AirQualityCard(future: _air, onRetry: _reload),
          ],
          HomeCategory.roads => [RoadsCard(future: _roads, onRetry: _reload)],
          HomeCategory.outages => [OutagesCard(future: _outages)],
          HomeCategory.quakes => [
            EarthquakeCard(future: _quakes, onRetry: _reload),
          ],
          HomeCategory.transit => [TransitCard(future: _transit)],
          HomeCategory.pharmacies => [PharmaciesCard(future: _pharmacies)],
          HomeCategory.prayer => [
            PrayerCard(future: _prayer, onRetry: _reload),
          ],
          HomeCategory.city => [
            EventsCard(future: _events),
            const SizedBox(height: AppSpacing.md),
            NewsCard(future: _news, onRetry: _reload),
          ],
        },
      ],
    );
  }
}

/// Bir kategori seçildiğinde üstte görünen sade "Özete dön" çubuğu.
class _FocusedCategoryBar extends StatelessWidget {
  const _FocusedCategoryBar({required this.category, required this.onBack});

  final HomeCategory category;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        Material(
          color: AppColors.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onBack,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.arrow_back_rounded,
                    size: 19,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Özete dön',
                    style: text.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontSize: 14.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            '${category.label} · Detaylı Görünüm',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: text.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
