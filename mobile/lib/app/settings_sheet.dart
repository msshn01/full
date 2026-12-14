import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/settings/settings_page.dart';
import 'app.dart';
import 'app_state.dart';
import 'theme.dart';

/// Tam ekran Ayarlar ve Profil sayfasını açar.
Future<void> showSettingsSheet(BuildContext context) => openSettingsPage(context);

/// Üst çubuktaki "Aa" düğmesi için hızlı yazı boyutu seçici.
Future<void> showTextSizeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (_) => const _QuickTextSizeSheet(),
  );
}

class _QuickTextSizeSheet extends StatelessWidget {
  const _QuickTextSizeSheet();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.text_fields_rounded, color: scheme.primary),
                const SizedBox(width: 8),
                Text('Yazı boyutu', style: text.titleLarge),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Okuması en rahat olan boyutu seçin.',
              style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final option in TextSizeOption.values)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: TextSizeOptionTile(
                  option: option,
                  selected: state.textSize == option,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    AppScope.read(context).setTextSize(option);
                  },
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                openSettingsPage(context);
              },
              icon: const Icon(Icons.tune_rounded),
              label: const Text('Tüm ayarlar ve profil'),
            ),
          ],
        ),
      ),
    );
  }
}
