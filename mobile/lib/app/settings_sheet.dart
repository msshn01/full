import 'package:flutter/material.dart';

import '../features/auth/register_page.dart';
import '../utils/phone.dart';
import 'app.dart';
import 'app_state.dart';
import 'theme.dart';

/// Hesap bilgisi, yazı boyutu seçimi + (demo için) kriz modu önizleme.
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
            const _AccountSection(),
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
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

class _AccountSection extends StatelessWidget {
  const _AccountSection();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    if (user == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Hesabım', style: text.titleLarge),
          const SizedBox(height: AppSpacing.xs),
          Text('Henüz kayıt olmadınız.', style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.sm),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              AppScope.read(context).signOut(); // atlama kaydını siler → kayıt ekranı açılır
            },
            icon: const Icon(Icons.person_add_rounded),
            label: const Text('Kayıt ol'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Hesabım', style: text.titleLarge),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: scheme.primaryContainer,
              child: Text(
                user.firstName.characters.first.toUpperCase(),
                style: text.titleLarge?.copyWith(color: scheme.onPrimaryContainer),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: text.titleMedium),
                  Text(TrPhone.format(user.phone), style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RegisterPage(initial: user)));
              },
              icon: const Icon(Icons.edit_rounded),
              label: const Text('Bilgilerimi düzenle'),
            ),
            TextButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Çıkış yapılsın mı?'),
                    content: const Text('Adınız ve numaranız bu telefondan silinir.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Çıkış yap')),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  Navigator.of(context).pop();
                  AppScope.read(context).signOut();
                }
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Çıkış yap'),
            ),
          ],
        ),
      ],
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
