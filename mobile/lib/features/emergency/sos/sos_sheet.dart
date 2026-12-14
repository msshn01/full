import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app.dart';
import '../../../app/theme.dart';
import '../mesh/mesh_protocol.dart';
import '../mesh/mesh_scope.dart';
import '../mesh_widgets.dart';
import 'quick_sos.dart';

/// "YARDIM İSTE" formu (§7). Her alan isteğe bağlı: tek dokunuşla da gönderilebilir.
/// Aktif SOS varsa form onun değerleriyle açılır ve gönderince SOS güncellenir.
Future<void> showSosSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _SosForm(),
  );
}

class _SosForm extends StatefulWidget {
  const _SosForm();

  @override
  State<_SosForm> createState() => _SosFormState();
}

class _SosFormState extends State<_SosForm> {
  int _needs = 0;
  int _people = 1;
  int? _floor;
  final _note = TextEditingController();
  bool _sending = false;
  bool _update = false;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final sos = MeshScope.read(context).mySos;
    if (sos != null && !sos.closed) {
      _update = true;
      _needs = sos.needs;
      _people = sos.people;
      _floor = sos.floor;
      _note.text = sos.note;
    } else {
      // Engelli modu: "Engelli / yatalak birey" ve kişinin notu hazır gelir.
      final defaults = accessibleSosDefaults(AppScope.read(context));
      _needs |= defaults.needs;
      _note.text = defaults.note;
    }
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    HapticFeedback.heavyImpact();
    final mesh = MeshScope.read(context);
    final err = await mesh.sendSos(
      needs: _needs,
      people: _people,
      floor: _floor,
      note: _note.text,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (err == null) {
      Navigator.of(context).pop();
      showMeshResult(context, null, ok: 'Yardım çağrın iletildi.');
    } else {
      showMeshResult(context, err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final noteBytes = utf8Length(_note.text);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _update ? 'Yardım çağrını güncelle' : 'Yardım iste',
              style: text.headlineSmall?.copyWith(
                color: AppColors.crisis,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Hepsi isteğe bağlı. Hiçbir şey seçmeden de gönderebilirsin; bulunduğun bina kartının '
              'konumu otomatik eklenir.',
              style: text.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Durumun ve ihtiyaçların', style: text.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in meshNeeds)
                  FilterChip(
                    avatar: Icon(n.icon, size: 18),
                    label: Text(n.label),
                    selected: _needs & n.mask != 0,
                    selectedColor: AppColors.dangerBg,
                    onSelected: (v) => setState(
                      () => _needs = v ? _needs | n.mask : _needs & ~n.mask,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _Stepper(
                    label: 'Kaç kişisiniz',
                    value: '$_people',
                    onMinus: _people > 1
                        ? () => setState(() => _people--)
                        : null,
                    onPlus: _people < 255
                        ? () => setState(() => _people++)
                        : null,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _Stepper(
                    label: 'Kat',
                    value: _floor == null ? 'Bilinmiyor' : '$_floor',
                    onMinus: (_floor ?? 1) > -10
                        ? () => setState(() => _floor = (_floor ?? 1) - 1)
                        : null,
                    onPlus: (_floor ?? -1) < 100
                        ? () => setState(() => _floor = (_floor ?? -1) + 1)
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Kısa not (ör. sol daire, kapı sıkıştı)',
                counterText: '$noteBytes/$meshTextMaxBytes',
                counterStyle: TextStyle(
                  color: noteBytes > meshTextMaxBytes ? AppColors.danger : null,
                ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (v) {
                if (utf8Length(v) > meshTextMaxBytes) {
                  final cut = truncateUtf8(v, meshTextMaxBytes);
                  _note.value = TextEditingValue(
                    text: cut,
                    selection: TextSelection.collapsed(offset: cut.length),
                  );
                }
                setState(() {});
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: 64,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.crisis,
                  textStyle: text.titleLarge?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.sos_rounded, size: 30),
                label: Text(
                  _sending
                      ? 'Gönderiliyor…'
                      : (_update ? 'GÜNCELLE' : 'YARDIM ÇAĞRISI GÖNDER'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    this.onMinus,
    this.onPlus,
  });
  final String label;
  final String value;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Column(
        children: [
          Text(label, style: text.labelMedium),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                onPressed: onMinus,
                icon: const Icon(Icons.remove_circle_outline_rounded),
              ),
              Flexible(
                child: Text(
                  value,
                  style: text.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                onPressed: onPlus,
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
