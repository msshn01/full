import 'package:flutter/material.dart';

import 'app.dart';
import 'app_state.dart';
import 'theme.dart';

/// Yazı boyutu seçimi + (demo için) kriz modu önizleme.
Future<void> showSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _SettingsSheet(),
  );
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Yazı boyutu', style: text.titleLarge),
            const SizedBox(height: AppSpacing.sm),
            Text('Okuması rahat olan boyutu seçin.', style: text.bodyMedium),
            const SizedBox(height: AppSpacing.md),
            for (final option in TextSizeOption.values)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _TextSizeTile(
                  option: option,
                  selected: state.textSize == option,
                  onTap: () => AppScope.read(context).setTextSize(option),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            // Firebase bağlanana kadar kriz modunu denemek için. Gerçekte panel açar.
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Kriz modu önizleme'),
              subtitle: const Text('Demo için. Gerçekte belediye/AFAD panelinden açılır.'),
              value: state.isCrisis,
              onChanged: (on) {
                AppScope.read(context).setCityMode(on ? CityMode.crisis : CityMode.normal);
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _TextSizeTile extends StatelessWidget {
  const _TextSizeTile({required this.option, required this.selected, required this.onTap});

  final TextSizeOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = Theme.of(context).textTheme.bodyLarge!;

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? scheme.primaryContainer : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                    color: selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
                  // Seçeneğin adı kendi boyutunda yazılır: kullanıcı farkı hemen görür.
                  Expanded(
                    child: Text(
                      option.label,
                      style: base.copyWith(
                        fontSize: base.fontSize! * option.scale,
                        fontWeight: FontWeight.w700,
                        color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
                      ),
                    ),
                  ),
                  if (selected) Icon(Icons.check_rounded, color: scheme.onPrimaryContainer),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
