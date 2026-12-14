import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../accessibility/assistive.dart';
import '../emergency/mesh/mesh_protocol.dart';

/// Ayarlar → Engelli modu. Seçim telefonda saklanır, sunucuya gitmez.
class AccessibilityModeCard extends StatefulWidget {
  const AccessibilityModeCard({super.key, required this.state});

  final AppState state;

  @override
  State<AccessibilityModeCard> createState() => _AccessibilityModeCardState();
}

class _AccessibilityModeCardState extends State<AccessibilityModeCard> {
  late final _note = TextEditingController(text: widget.state.disabilityNote);

  static const _icons = {
    DisabilityKind.vision: Icons.visibility_rounded,
    DisabilityKind.hearing: Icons.hearing_disabled_rounded,
    DisabilityKind.motor: Icons.accessible_rounded,
  };

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _toggle(DisabilityKind kind, bool on) {
    HapticFeedback.selectionClick();
    AppScope.read(context).setDisability(kind, on);
    if (on && kind == DisabilityKind.vision) {
      Assistive.say(
        'Görme desteği açıldı. Yazılar büyüdü, kriz uyarıları sesli okunacak.',
      );
    }
    if (on && kind == DisabilityKind.hearing) {
      Assistive.vibrate(Assistive.noticePattern);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: AppColors.cardSurface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final kind in DisabilityKind.values)
              SwitchListTile(
                key: ValueKey('disability-${kind.name}'),
                secondary: Icon(_icons[kind], size: 30, color: scheme.primary),
                title: Text(kind.label),
                subtitle: Text(kind.description),
                value: state.hasDisability(kind),
                onChanged: (on) => _toggle(kind, on),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const ValueKey('disability-note'),
                    controller: _note,
                    maxLength: meshTextMaxBytes,
                    decoration: const InputDecoration(
                      labelText: 'Kurtarıcıya not (isteğe bağlı)',
                      hintText: 'Ör. tekerlekli sandalye, işaret dili',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (v) {
                      if (utf8Length(v) > meshTextMaxBytes) {
                        final cut = truncateUtf8(v, meshTextMaxBytes);
                        _note.value = TextEditingValue(
                          text: cut,
                          selection: TextSelection.collapsed(
                            offset: cut.length,
                          ),
                        );
                      }
                    },
                    onSubmitted: AppScope.read(context).setDisabilityNote,
                    onTapOutside: (_) {
                      AppScope.read(context).setDisabilityNote(_note.text);
                      FocusScope.of(context).unfocus();
                    },
                  ),
                  Text(
                    state.accessibleMode
                        ? 'Açık. Yardım çağrına "Engelli birey" ve bu not otomatik eklenir.'
                        : 'Kapalı. Birini seçince yardım çağrına "Engelli birey" eklenir.',
                    style: text.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
