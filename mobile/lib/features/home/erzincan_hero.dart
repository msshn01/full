import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app.dart';
import '../../app/theme.dart';
import '../../data/earthquakes.dart';
import '../../data/outages.dart';
import '../../data/prayer_times.dart';
import '../../data/roads.dart';
import '../../data/weather.dart';
import '../../utils/tr_format.dart';
import '../../widgets/motion.dart';

/// Ana sayfa kategori filtresi.
/// Varsayılan olarak [overview] açılır; bir kategori seçilince ekranda
/// yalnızca o kategorinin detaylı bilgileri görünür.
enum HomeCategory {
  overview('Özet', Icons.dashboard_rounded, AppColors.brand),
  weather('Hava', Icons.wb_sunny_rounded, AppColors.weatherAccent),
  roads('Yollar', Icons.directions_car_rounded, AppColors.roadAccent),
  outages('Kesinti', Icons.bolt_rounded, AppColors.warning),
  quakes('Deprem', Icons.waves_rounded, AppColors.crisis),
  transit('Ulaşım', Icons.directions_bus_rounded, AppColors.transitAccent),
  pharmacies('Eczane', Icons.local_pharmacy_rounded, AppColors.success),
  prayer('Namaz', Icons.mosque_rounded, AppColors.prayerAccent),
  city('Şehir', Icons.explore_rounded, AppColors.eventAccent);

  const HomeCategory(this.label, this.icon, this.accent);
  final String label;
  final IconData icon;
  final Color accent;
}

/// Ana sayfanın üstündeki Erzincan Hero bölümü:
/// - Munzur Dağları silüeti, kişisel selamlama + canlı hava rozeti
/// - Buzlu cam dokulu, esnek kaydırmalı (BouncingScrollPhysics), kenar geçişli,
///   otomatik ortalama animasyonlu ve canlı kaydırma çubuklu kategori seçici
class ErzincanHeroHeader extends StatefulWidget {
  const ErzincanHeroHeader({
    super.key,
    required this.now,
    required this.selected,
    required this.onSelect,
    required this.weatherFuture,
    required this.roadsFuture,
    required this.outagesFuture,
    required this.quakesFuture,
    required this.prayerFuture,
  });

  final DateTime now;
  final HomeCategory selected;
  final ValueChanged<HomeCategory> onSelect;
  final Future<WeatherData> weatherFuture;
  final Future<RoadsData> roadsFuture;
  final Future<OutagesData> outagesFuture;
  final Future<EarthquakeData> quakesFuture;
  final Future<PrayerTimesData> prayerFuture;

  @override
  State<ErzincanHeroHeader> createState() => _ErzincanHeroHeaderState();
}

class _ErzincanHeroHeaderState extends State<ErzincanHeroHeader> {
  final _scrollController = ScrollController();
  final _chipKeys = {for (final c in HomeCategory.values) c: GlobalKey()};
  double _scrollProgress = 0.0;
  bool _canScrollLeft = false;
  bool _canScrollRight = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant ErzincanHeroHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _centerSelectedChip(widget.selected));
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final max = pos.maxScrollExtent;
    final nextProgress = max <= 0 ? 0.0 : (pos.pixels / max).clamp(0.0, 1.0);
    final left = pos.pixels > 6;
    final right = max > 0 && pos.pixels < max - 6;
    if ((nextProgress - _scrollProgress).abs() > 0.01 || left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _scrollProgress = nextProgress;
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _centerSelectedChip(HomeCategory category) {
    final chipCtx = _chipKeys[category]?.currentContext;
    if (chipCtx == null || !mounted || !_scrollController.hasClients) return;
    final chipBox = chipCtx.findRenderObject() as RenderBox?;
    final listBox = context.findRenderObject() as RenderBox?;
    if (chipBox == null || listBox == null) return;
    final chipLeft = chipBox.localToGlobal(Offset.zero, ancestor: listBox).dx;
    final chipCenter = chipLeft + chipBox.size.width / 2;
    final viewportCenter = listBox.size.width / 2;
    final pos = _scrollController.position;
    final target = (pos.pixels + (chipCenter - viewportCenter)).clamp(0.0, pos.maxScrollExtent);
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  void _pick(HomeCategory category) {
    if (widget.selected == category) return;
    HapticFeedback.selectionClick();
    widget.onSelect(category);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final isCrisis = state.isCrisis;
    final text = Theme.of(context).textTheme;
    final greeting = [
      TrFormat.greeting(widget.now),
      if (state.user != null) state.user!.firstName,
    ].join(', ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 2),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isCrisis
                ? const [Color(0xFF9B1C1C), AppColors.crisis, Color(0xFFD84315)]
                : const [Color(0xFF104A7A), Color(0xFF156996), AppColors.alpineTeal],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.22),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: (isCrisis ? AppColors.crisis : AppColors.brandDeep)
                  .withValues(alpha: 0.24),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              Positioned.fill(child: MunzurMountainBackdrop(isCrisis: isCrisis)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.terrain_rounded,
                                      size: 14,
                                      color: Color(0xFFFFD599),
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        state.neighborhood ??
                                            'Erzincan · Munzur Etekleri',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.bodySmall?.copyWith(
                                          color: Colors.white.withValues(
                                            alpha: 0.95,
                                          ),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                greeting,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.headlineSmall?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.calendar_today_rounded,
                                    size: 13,
                                    color: Colors.white.withValues(alpha: 0.78),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      TrFormat.longDate(widget.now),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: text.bodySmall?.copyWith(
                                        color: Colors.white.withValues(
                                          alpha: 0.86,
                                        ),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        _HeroWeatherBadge(
                          future: widget.weatherFuture,
                          selected: widget.selected == HomeCategory.weather,
                          onTap: () => _pick(HomeCategory.weather),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Selamlama ile kategori şeridi arasında zarif ışık çizgisi
                    Container(
                      height: 1,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.white.withValues(alpha: 0.0),
                            Colors.white.withValues(alpha: 0.24),
                            Colors.white.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Modern buzlu cam kategori şeridi (yumuşak kenar geçişi + yaylı kaydırma)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.15),
                        ),
                      ),
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            _canScrollLeft ? Colors.transparent : Colors.white,
                            Colors.white,
                            Colors.white,
                            _canScrollRight ? Colors.transparent : Colors.white,
                          ],
                          stops: const [0.0, 0.05, 0.93, 1.0],
                        ).createShader(bounds),
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          child: Row(
                            children: [
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.overview],
                                child: _CategoryPill(
                                  category: HomeCategory.overview,
                                  sublabel: 'Önemli',
                                  selected:
                                      widget.selected == HomeCategory.overview,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.overview),
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.weather],
                                child: _WeatherPill(
                                  future: widget.weatherFuture,
                                  selected:
                                      widget.selected == HomeCategory.weather,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.weather),
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.roads],
                                child: _RoadsPill(
                                  future: widget.roadsFuture,
                                  selected:
                                      widget.selected == HomeCategory.roads,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.roads),
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.outages],
                                child: _OutagesPill(
                                  future: widget.outagesFuture,
                                  now: widget.now,
                                  selected:
                                      widget.selected == HomeCategory.outages,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.outages),
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.quakes],
                                child: _QuakesPill(
                                  future: widget.quakesFuture,
                                  selected:
                                      widget.selected == HomeCategory.quakes,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.quakes),
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.transit],
                                child: _CategoryPill(
                                  category: HomeCategory.transit,
                                  sublabel: 'Otobüs',
                                  selected:
                                      widget.selected == HomeCategory.transit,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.transit),
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.pharmacies],
                                child: _CategoryPill(
                                  category: HomeCategory.pharmacies,
                                  sublabel: 'Nöbetçi',
                                  selected:
                                      widget.selected ==
                                      HomeCategory.pharmacies,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.pharmacies),
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.prayer],
                                child: _PrayerPill(
                                  future: widget.prayerFuture,
                                  now: widget.now,
                                  selected:
                                      widget.selected == HomeCategory.prayer,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.prayer),
                                ),
                              ),
                              const SizedBox(width: 8),
                              KeyedSubtree(
                                key: _chipKeys[HomeCategory.city],
                                child: _CategoryPill(
                                  category: HomeCategory.city,
                                  sublabel: 'Haber & Pazar',
                                  selected:
                                      widget.selected == HomeCategory.city,
                                  isCrisis: isCrisis,
                                  onTap: () => _pick(HomeCategory.city),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 8),
                    // Kaydırdıkça akıcı şekilde kayan ince konum göstergesi
                    Center(
                      child: Container(
                        width: 60,
                        height: 3.5,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Align(
                          alignment: Alignment(-1.0 + _scrollProgress * 2.0, 0),
                          child: Container(
                            width: 22,
                            height: 3.5,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD599),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroWeatherBadge extends StatelessWidget {
  const _HeroWeatherBadge({
    required this.future,
    required this.selected,
    required this.onTap,
  });

  final Future<WeatherData> future;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return PressableScale(
      onTap: onTap,
      child: FutureBuilder<WeatherData>(
        future: future,
        builder: (context, snap) {
          final w = snap.data;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            constraints: const BoxConstraints(minWidth: 96),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: selected
                    ? [
                        Colors.white.withValues(alpha: 0.34),
                        Colors.white.withValues(alpha: 0.22),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.22),
                        Colors.white.withValues(alpha: 0.11),
                      ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.28),
                width: selected ? 1.8 : 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: w == null
                ? const SizedBox(
                    height: 52,
                    width: 68,
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      ),
                    ),
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(WeatherCode.icon(w.current.code), color: const Color(0xFFFFD599), size: 28),
                          const SizedBox(width: 6),
                          Text(
                            '${w.current.temperature.round()}°',
                            style: text.headlineMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        WeatherCode.label(w.current.code),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

/// Yuvarlak ikon küreli, seçilince yaylanıp parlayan modern kategori kapsülü.
class _CategoryPill extends StatelessWidget {
  const _CategoryPill({
    required this.category,
    required this.sublabel,
    required this.selected,
    required this.isCrisis,
    required this.onTap,
    this.dotColor,
    this.pulse = false,
  });

  final HomeCategory category;
  final String sublabel;
  final bool selected;
  final bool isCrisis;
  final VoidCallback onTap;
  final Color? dotColor;
  final bool pulse;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = isCrisis ? AppColors.crisis : category.accent;
    final titleColor = selected ? const Color(0xFF0B1C2C) : Colors.white;
    final subColor = selected ? const Color(0xFF475B70) : Colors.white.withValues(alpha: 0.80);

    return Semantics(
      selected: selected,
      button: true,
      label: '${category.label}, $sublabel',
      child: PressableScale(
        onTap: onTap,
        pressedScale: 0.95,
        child: AnimatedScale(
          scale: selected ? 1.02 : 0.98,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 50),
            padding: const EdgeInsets.fromLTRB(7, 6, 14, 6),
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.white.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? Colors.white : Colors.white.withValues(alpha: 0.14),
                width: selected ? 1.4 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.18),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: selected ? accent : Colors.white.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    category.icon,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 9),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      category.label,
                      style: text.labelMedium?.copyWith(
                        color: titleColor,
                        fontSize: 13.5,
                        fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (dotColor != null) ...[
                          if (pulse)
                            PulseDot(color: dotColor!, size: 5)
                          else
                            Container(
                              width: 6.5,
                              height: 6.5,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                            ),
                          if (pulse) const SizedBox(width: 2),
                        ],
                        Text(
                          sublabel,
                          style: text.bodySmall?.copyWith(
                            color: subColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeatherPill extends StatelessWidget {
  const _WeatherPill({
    required this.future,
    required this.selected,
    required this.isCrisis,
    required this.onTap,
  });

  final Future<WeatherData> future;
  final bool selected;
  final bool isCrisis;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WeatherData>(
      future: future,
      builder: (context, snap) {
        final w = snap.data;
        final sub = w == null ? 'Durum' : '${w.current.temperature.round()}° · HKİ';
        return _CategoryPill(
          category: HomeCategory.weather,
          sublabel: sub,
          selected: selected,
          isCrisis: isCrisis,
          onTap: onTap,
        );
      },
    );
  }
}

class _RoadsPill extends StatelessWidget {
  const _RoadsPill({
    required this.future,
    required this.selected,
    required this.isCrisis,
    required this.onTap,
  });

  final Future<RoadsData> future;
  final bool selected;
  final bool isCrisis;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<RoadsData>(
      future: future,
      builder: (context, snap) {
        final roads = snap.data?.roads ?? const <Road>[];
        final hasClosed = roads.any((r) => r.status == RoadStatus.closed);
        final hasCaution = roads.any((r) => r.status == RoadStatus.caution);
        final sub = roads.isEmpty
            ? 'Geçitler'
            : hasClosed
                ? 'Kapalı'
                : hasCaution
                    ? 'Dikkat'
                    : 'Açık';
        final dot = roads.isEmpty
            ? null
            : hasClosed
                ? (selected ? AppColors.danger : const Color(0xFFFF8A80))
                : hasCaution
                    ? (selected ? AppColors.warning : const Color(0xFFFFD54F))
                    : (selected ? AppColors.success : const Color(0xFF69F0AE));
        return _CategoryPill(
          category: HomeCategory.roads,
          sublabel: sub,
          dotColor: dot,
          pulse: hasClosed,
          selected: selected,
          isCrisis: isCrisis,
          onTap: onTap,
        );
      },
    );
  }
}

class _OutagesPill extends StatelessWidget {
  const _OutagesPill({
    required this.future,
    required this.now,
    required this.selected,
    required this.isCrisis,
    required this.onTap,
  });

  final Future<OutagesData> future;
  final DateTime now;
  final bool selected;
  final bool isCrisis;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<OutagesData>(
      future: future,
      builder: (context, snap) {
        final items = snap.data?.items ?? const <Outage>[];
        final ongoing = items.where((o) => o.isOngoing(now)).length;
        final sub = snap.data == null
            ? 'Durum'
            : ongoing > 0
                ? '$ongoing aktif'
                : items.isEmpty
                    ? 'Yok'
                    : '${items.length} planlı';
        final dot = snap.data == null
            ? null
            : ongoing > 0
                ? (selected ? AppColors.danger : const Color(0xFFFF8A80))
                : items.isEmpty
                    ? (selected ? AppColors.success : const Color(0xFF69F0AE))
                    : (selected ? AppColors.warning : const Color(0xFFFFD54F));
        return _CategoryPill(
          category: HomeCategory.outages,
          sublabel: sub,
          dotColor: dot,
          pulse: ongoing > 0,
          selected: selected,
          isCrisis: isCrisis,
          onTap: onTap,
        );
      },
    );
  }
}

class _QuakesPill extends StatelessWidget {
  const _QuakesPill({
    required this.future,
    required this.selected,
    required this.isCrisis,
    required this.onTap,
  });

  final Future<EarthquakeData> future;
  final bool selected;
  final bool isCrisis;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<EarthquakeData>(
      future: future,
      builder: (context, snap) {
        final d = snap.data;
        final alert = d?.recentNearAlert;
        final latest = (d != null && d.near.isNotEmpty) ? d.near.first : null;
        final sub = d == null
            ? 'AFAD'
            : alert != null
                ? 'M ${alert.magnitude.toStringAsFixed(1).replaceAll('.', ',')}!'
                : latest != null
                    ? 'M ${latest.magnitude.toStringAsFixed(1).replaceAll('.', ',')}'
                    : 'Sakin';
        final dot = d == null
            ? null
            : alert != null
                ? (selected ? AppColors.danger : const Color(0xFFFF8A80))
                : (selected ? AppColors.success : const Color(0xFF69F0AE));
        return _CategoryPill(
          category: HomeCategory.quakes,
          sublabel: sub,
          dotColor: dot,
          pulse: alert != null,
          selected: selected,
          isCrisis: isCrisis,
          onTap: onTap,
        );
      },
    );
  }
}

class _PrayerPill extends StatelessWidget {
  const _PrayerPill({
    required this.future,
    required this.now,
    required this.selected,
    required this.isCrisis,
    required this.onTap,
  });

  final Future<PrayerTimesData> future;
  final DateTime now;
  final bool selected;
  final bool isCrisis;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PrayerTimesData>(
      future: future,
      builder: (context, snap) {
        final next = snap.data?.next(now);
        final sub = next == null ? 'Vakitler' : '${next.name} ${TrFormat.time(next.time)}';
        return _CategoryPill(
          category: HomeCategory.prayer,
          sublabel: sub,
          selected: selected,
          isCrisis: isCrisis,
          onTap: onTap,
        );
      },
    );
  }
}
