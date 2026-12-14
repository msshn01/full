import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app.dart';
import '../../../app/app_state.dart';
import '../../../app/theme.dart';
import '../../accessibility/assistive.dart';
import '../mesh/mesh_protocol.dart';
import '../mesh/mesh_scope.dart';
import '../mesh_widgets.dart';

/// Kartın "Engelli / yatalak birey" ihtiyacı (protocol.h ihtiyaç biti 12).
final int disabledNeedMask = meshNeeds.firstWhere((n) => n.bit == 12).mask;

/// Engelli modunda SOS'a eklenecek ihtiyaç ve not.
({int needs, String note}) accessibleSosDefaults(AppState state) => (
  needs: state.accessibleMode ? disabledNeedMask : 0,
  note: truncateUtf8(state.disabilityNote, meshTextMaxBytes),
);

/// Bedensel engelli için tek dokunuşla yardım: form açılmaz, kısa bir geri sayımdan
/// sonra (yanlışlıkla basmaya karşı) gönderilir. İptal düğmesi ekranın çoğunu kaplar.
Future<void> quickSos(BuildContext context, {int seconds = 5}) async {
  final state = AppScope.read(context);
  final mesh = MeshScope.read(context);
  final vision = state.hasDisability(DisabilityKind.vision);
  if (vision) {
    Assistive.say(
      'Yardım çağrısı $seconds saniye içinde gönderilecek. '
      'İptal etmek için ekranın ortasındaki büyük düğmeye dokun.',
    );
  }
  final go = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CountdownDialog(seconds: seconds),
  );
  if (go != true || !context.mounted) {
    if (vision) Assistive.say('Yardım çağrısı iptal edildi.');
    return;
  }
  HapticFeedback.heavyImpact();
  final defaults = accessibleSosDefaults(state);
  final active = mesh.mySos;
  final keep = active != null && !active.closed;
  final err = await mesh.sendSos(
    needs: (keep ? active.needs : 0) | defaults.needs,
    people: keep ? active.people : 1,
    floor: keep ? active.floor : null,
    note: keep && active.note.isNotEmpty ? active.note : defaults.note,
  );
  if (vision) {
    Assistive.say(err ?? 'Yardım çağrın gönderildi. Olduğun yerde kal.');
  }
  if (context.mounted) {
    showMeshResult(context, err, ok: 'Yardım çağrın iletildi.');
  }
}

class _CountdownDialog extends StatefulWidget {
  const _CountdownDialog({required this.seconds});
  final int seconds;

  @override
  State<_CountdownDialog> createState() => _CountdownDialogState();
}

class _CountdownDialogState extends State<_CountdownDialog> {
  late int _left = widget.seconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
        Navigator.of(context).pop(true);
      } else {
        setState(() => _left--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Dialog(
      insetPadding: const EdgeInsets.all(AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                'Yardım çağrısı $_left sn içinde gidiyor',
                textAlign: TextAlign.center,
                style: text.headlineSmall,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              width: double.infinity,
              height: 140,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.black87,
                  textStyle: text.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                onPressed: () {
                  _timer?.cancel();
                  Navigator.of(context).pop(false);
                },
                icon: const Icon(Icons.close_rounded, size: 40),
                label: const Text('İPTAL'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              width: double.infinity,
              height: 72,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.crisis,
                ),
                onPressed: () {
                  _timer?.cancel();
                  Navigator.of(context).pop(true);
                },
                child: const Text('Hemen gönder'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
