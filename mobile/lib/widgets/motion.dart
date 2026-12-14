import 'dart:async';

import 'package:flutter/material.dart';

/// Yumuşak giriş animasyonu: kart ve bölümler ekrana hafifçe kayarak ve
/// belirerek yerleşir. Bir kez çalışır, testlerde sonsuz döngü oluşturmaz.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
    this.offsetY = 18,
  });

  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final Animation<double> _slide = Tween<double>(
    begin: widget.offsetY,
    end: 0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // FadeTransition + AnimatedBuilder(yalnız Transform): içerik her karede yeniden kurulmaz.
    return FadeTransition(
      opacity: _opacity,
      child: AnimatedBuilder(
        animation: _slide,
        builder: (context, child) =>
            Transform.translate(offset: Offset(0, _slide.value), child: child),
        child: widget.child,
      ),
    );
  }
}

/// Dokunulunca hafifçe içeri yaylanan mikro etkileşim sarmalayıcısı.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null
          ? null
          : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null
          ? null
          : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Canlı durum göstergesi (kriz modu, aktif kesinti vb.) için yumuşak nabız noktası.
class PulseDot extends StatefulWidget {
  const PulseDot({super.key, required this.color, this.size = 10});

  final Color color;
  final double size;

  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Telefonda "animasyonları kapat" açıksa nabız hiç başlamaz.
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      return;
    }
    if (!_started) {
      _started = true;
      // Dikkat çekmek için 3 kez atar, sonra sabit kalır. Sonsuz nabız ekranı
      // saniyede 90 kez yeniden çizdiriyor, pili ve telefonu yoruyordu.
      _controller.repeat(reverse: true, count: 6);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // RepaintBoundary: nabız yalnız kendi küçük alanını yeniden çizer, bütün sayfayı değil.
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_controller.value);
          return SizedBox(
            width: widget.size * 2,
            height: widget.size * 2,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: widget.size * (1.2 + t * 0.8),
                  height: widget.size * (1.2 + t * 0.8),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color.withValues(
                      alpha: 0.35 * (1 - t * 0.65),
                    ),
                  ),
                ),
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: widget.color,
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

/// Yükleniyor durumunda sade ve akıcı parıltılı iskelet (shimmer) çubuğu.
class ShimmerBar extends StatefulWidget {
  const ShimmerBar({
    super.key,
    this.width = double.infinity,
    this.height = 16,
    this.radius = 10,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<ShimmerBar> createState() => _ShimmerBarState();
}

class _ShimmerBarState extends State<ShimmerBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).colorScheme.surfaceContainerHighest;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final alpha =
              0.45 + Curves.easeInOut.transform(_controller.value) * 0.45;
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: base.withValues(alpha: alpha),
              borderRadius: BorderRadius.circular(widget.radius),
            ),
          );
        },
      ),
    );
  }
}

/// Munzur ve Ergan Dağları silüeti — Erzincan'ın coğrafi kimliğini taşıyan
/// hafif katmanlı vektör arka plan çizici.
class MunzurMountainBackdrop extends StatelessWidget {
  const MunzurMountainBackdrop({super.key, required this.isCrisis});

  final bool isCrisis;

  @override
  Widget build(BuildContext context) {
    // Sabit çizim: üstündeki animasyonlar yüzünden tekrar tekrar boyanmasın.
    return RepaintBoundary(
      child: CustomPaint(
        painter: _MunzurPainter(isCrisis: isCrisis),
        size: Size.infinite,
      ),
    );
  }
}

class _MunzurPainter extends CustomPainter {
  const _MunzurPainter({required this.isCrisis});

  final bool isCrisis;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Uzak zirve silüeti (Munzur sıradağları)
    final farPaint = Paint()
      ..color = Colors.white.withValues(alpha: isCrisis ? 0.08 : 0.10)
      ..style = PaintingStyle.fill;

    final farPath = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.68)
      ..lineTo(w * 0.16, h * 0.42)
      ..lineTo(w * 0.32, h * 0.58)
      ..lineTo(w * 0.54, h * 0.24)
      ..lineTo(w * 0.72, h * 0.50)
      ..lineTo(w * 0.88, h * 0.34)
      ..lineTo(w, h * 0.52)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(farPath, farPaint);

    // Karlı zirve ışıltısı (orta zirve)
    final snowPaint = Paint()
      ..color = Colors.white.withValues(alpha: isCrisis ? 0.10 : 0.18)
      ..style = PaintingStyle.fill;

    final snowCap = Path()
      ..moveTo(w * 0.54, h * 0.24)
      ..lineTo(w * 0.46, h * 0.37)
      ..lineTo(w * 0.51, h * 0.35)
      ..lineTo(w * 0.55, h * 0.38)
      ..lineTo(w * 0.61, h * 0.35)
      ..close();
    canvas.drawPath(snowCap, snowPaint);

    // Ön dağ silüeti (Ergan etekleri)
    final nearPaint = Paint()
      ..color = Colors.white.withValues(alpha: isCrisis ? 0.06 : 0.07)
      ..style = PaintingStyle.fill;

    final nearPath = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.80)
      ..quadraticBezierTo(w * 0.22, h * 0.58, w * 0.44, h * 0.76)
      ..quadraticBezierTo(w * 0.70, h * 0.54, w, h * 0.72)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(nearPath, nearPaint);

    // Sıcak Erzincan bakır gün batımı parıltısı (sağ üst)
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.85, -0.7),
        radius: 0.9,
        colors: [
          (isCrisis ? const Color(0xFFFF8A80) : const Color(0xFFE8934A))
              .withValues(alpha: 0.24),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), glowPaint);
  }

  @override
  bool shouldRepaint(covariant _MunzurPainter oldDelegate) =>
      oldDelegate.isCrisis != isCrisis;
}
