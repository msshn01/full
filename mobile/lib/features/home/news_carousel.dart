import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/news.dart';
import '../../utils/launch.dart';
import '../../utils/tr_format.dart';

/// Özet ekranındaki fotoğraflı, kendiliğinden kayan Erzincan haberleri.
///
/// - Her 5 saniyede bir sonraki habere kayar, sona gelince başa döner.
/// - Kullanıcı parmağıyla kaydırınca otomatik kayma durur, bırakınca yeniden başlar.
/// - Telefonda "animasyonları kapat" açıksa kendiliğinden kaymaz.
/// - Habere dokununca haberin kendisi tarayıcıda açılır.
class NewsCarousel extends StatelessWidget {
  const NewsCarousel({super.key, required this.future, this.onSeeAll});

  final Future<NewsData> future;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final textScale = (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(
      1.0,
      1.5,
    );
    final height = 236.0 * textScale;

    return FutureBuilder<NewsData>(
      future: future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return _Frame(height: height, child: const _LoadingSlide());
        }
        final data = snap.data;
        if (data == null || data.items.isEmpty) return const SizedBox.shrink();
        // Fotoğraflı haber yeterince varsa yalnız onlar; yoksa hepsi (fotoğrafsızlara şehir görseli).
        final photo = data.withImages;
        final items = photo.length >= 3 ? photo : data.items;
        return _AutoCarousel(
          items: items,
          height: height,
          isSample: data.isSample,
          onSeeAll: onSeeAll,
        );
      },
    );
  }
}

class _AutoCarousel extends StatefulWidget {
  const _AutoCarousel({
    required this.items,
    required this.height,
    required this.isSample,
    this.onSeeAll,
  });

  final List<NewsItem> items;
  final double height;
  final bool isSample;
  final VoidCallback? onSeeAll;

  @override
  State<_AutoCarousel> createState() => _AutoCarouselState();
}

class _AutoCarouselState extends State<_AutoCarousel> {
  static const _interval = Duration(seconds: 5);
  // Sonsuz döngü: ortadan başlar, iki yöne de bitmez.
  static const _loops = 1000;

  late final PageController _controller = PageController(
    viewportFraction: 0.9,
    initialPage: widget.items.length * (_loops ~/ 2),
  );
  Timer? _timer;
  int _index = 0;
  bool _userDragging = false;

  int get _count => widget.items.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_count < 2 || reduceMotion) return;
    _timer = Timer.periodic(_interval, (_) {
      // Ana sayfa başka sekmenin arkasındayken (TickerMode kapalı) boşuna kaydırma.
      if (!mounted ||
          _userDragging ||
          !_controller.hasClients ||
          !TickerMode.valuesOf(context).enabled) {
        return;
      }
      _controller.nextPage(
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification && n.dragDetails != null) {
      _userDragging = true;
      _timer?.cancel();
    } else if (n is ScrollEndNotification && _userDragging) {
      _userDragging = false;
      _restartTimer();
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final width = MediaQuery.sizeOf(context).width * 0.9;
    // Fotoğraf ekranda göründüğü boyutta çözülür: bellek ve kaydırma akıcılığı için.
    final cacheWidth = (width * dpr).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: widget.height,
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: PageView.builder(
              controller: _controller,
              itemCount: _count * _loops,
              onPageChanged: (i) => setState(() => _index = i % _count),
              itemBuilder: (context, i) {
                final item = widget.items[i % _count];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: _NewsSlide(
                    item: item,
                    cacheWidth: cacheWidth,
                    position: i % _count + 1,
                    total: _count,
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              Expanded(
                child: _Dots(count: _count, index: _index),
              ),
              if (widget.isSample)
                Text('Örnek veri', style: Theme.of(context).textTheme.bodySmall)
              else if (widget.onSeeAll != null)
                TextButton.icon(
                  onPressed: widget.onSeeAll,
                  icon: const Icon(Icons.list_alt_rounded, size: 20),
                  label: const Text('Tüm haberler'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NewsSlide extends StatelessWidget {
  const _NewsSlide({
    required this.item,
    required this.cacheWidth,
    required this.position,
    required this.total,
  });

  final NewsItem item;
  final int cacheWidth;
  final int position;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final meta = [
      if (item.source.isNotEmpty) item.source,
      TrFormat.ago(item.published),
    ].join(' · ');

    return Semantics(
      button: item.link.isNotEmpty,
      label:
          'Haber $position / $total: ${item.title}. $meta.'
          '${item.link.isNotEmpty ? ' Açmak için dokunun.' : ''}',
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        child: Material(
          color: AppColors.brandDeep,
          child: InkWell(
            onTap: item.link.isEmpty ? null : () => openWeb(context, item.link),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (item.imageUrl != null)
                  // Yüklenirken ve hata olursa şehir görseli görünür: kart hiç boş kalmaz.
                  Image.network(
                    item.imageUrl!,
                    fit: BoxFit.cover,
                    cacheWidth: cacheWidth,
                    gaplessPlayback: true,
                    loadingBuilder: (context, child, progress) =>
                        progress == null
                        ? child
                        : Stack(
                            fit: StackFit.expand,
                            children: [
                              _CityArt(cacheWidth: cacheWidth),
                              const Align(
                                alignment: Alignment.topRight,
                                child: Padding(
                                  padding: EdgeInsets.all(14),
                                  child: SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                    errorBuilder: (_, error, _) {
                      debugPrint('Haber fotoğrafı yüklenemedi: $error');
                      return _CityArt(cacheWidth: cacheWidth);
                    },
                  )
                else
                  _CityArt(cacheWidth: cacheWidth),
                // Yazı her fotoğrafta okunsun diye alttan koyulaşan geçiş.
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.25, 1],
                      colors: [Color(0x00000000), Color(0xE6061B30)],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.copper,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.labelMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.title,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          shadows: const [
                            Shadow(color: Color(0x99000000), blurRadius: 6),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fotoğrafı olmayan haberlerde şehir görseli.
class _CityArt extends StatelessWidget {
  const _CityArt({required this.cacheWidth});

  final int cacheWidth;

  @override
  Widget build(BuildContext context) => Image.asset(
    AppColors.erzincanArtwork,
    fit: BoxFit.cover,
    cacheWidth: cacheWidth,
    color: const Color(0x66082B47),
    colorBlendMode: BlendMode.darken,
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              width: i == index ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == index ? AppColors.copper : scheme.outlineVariant,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
        ],
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: SizedBox(height: height, child: child),
  );
}

class _LoadingSlide extends StatelessWidget {
  const _LoadingSlide();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                'Haberler alınıyor…',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
