import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import 'assistive.dart';

/// Kriz modu açılınca engelli moduna göre uyarır:
/// - Görme: uyarı sesli okunur.
/// - İşitme: güçlü titreşim + birkaç saniye yanıp sönen kırmızı çerçeve ve bant.
class AccessibilityAlerts extends StatefulWidget {
  const AccessibilityAlerts({super.key, required this.child});

  final Widget child;

  /// Yanıp sönen uyarının süresi.
  static const flashDuration = Duration(seconds: 8);

  @override
  State<AccessibilityAlerts> createState() => _AccessibilityAlertsState();
}

class _AccessibilityAlertsState extends State<AccessibilityAlerts>
    with SingleTickerProviderStateMixin {
  bool? _wasCrisis;
  Timer? _flashTimer;
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  bool get _flashing => _flashTimer?.isActive ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final state = AppScope.of(context);
    final crisis = state.isCrisis;
    final was = _wasCrisis;
    _wasCrisis = crisis;
    if (was == null || was == crisis || !state.accessibleMode) return;

    if (crisis) {
      if (state.hasDisability(DisabilityKind.hearing)) {
        Assistive.vibrate(Assistive.crisisPattern);
        _startFlash();
      }
      if (state.hasDisability(DisabilityKind.vision)) {
        final msg = state.crisisMessage;
        Assistive.say(
          'Dikkat. Kriz modu açıldı. ${msg == null || msg.isEmpty ? '' : '$msg. '}'
          'Uygulama acil durum ekranına geçti. Yardım için ekranın üstündeki '
          'büyük, Yardım iste düğmesine bas.',
        );
      }
    } else {
      _stopFlash();
      if (state.hasDisability(DisabilityKind.vision)) {
        Assistive.say('Kriz modu kapandı.');
      }
    }
  }

  void _startFlash() {
    _flashTimer?.cancel();
    _blink.repeat(reverse: true);
    _flashTimer = Timer(AccessibilityAlerts.flashDuration, _stopFlash);
    setState(() {});
  }

  void _stopFlash() {
    _flashTimer?.cancel();
    _flashTimer = null;
    _blink
      ..stop()
      ..value = 0;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_flashing) return widget.child;
    final message = AppScope.of(context).crisisMessage;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: FadeTransition(
              opacity: _blink,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: const Color(0xFFD50000), width: 14),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: SafeArea(
            child: Material(
              color: const Color(0xFFB71C1C),
              child: InkWell(
                onTap: _stopFlash,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_rounded,
                        color: Colors.white,
                        size: 36,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'KRİZ MODU AÇILDI${message == null || message.isEmpty ? '' : '\n$message'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const Icon(Icons.close_rounded, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
