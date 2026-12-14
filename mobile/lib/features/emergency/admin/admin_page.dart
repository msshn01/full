import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme.dart';
import '../../../core/services.dart';
import '../mesh/mesh_protocol.dart';
import '../mesh/mesh_scope.dart';
import '../mesh_widgets.dart';

/// Yetkili ekranı (§12): belediye / AFAD. PIN telefonda saklanmaz, her girişte sorulur.
/// Giriş bağlantıya özeldir: bağlantı koparsa tekrar giriş gerekir.
class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _pin = TextEditingController();
  final _person = TextEditingController();
  final _tc = TextEditingController();
  final _cardName = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    _person.dispose();
    _tc.dispose();
    _cardName.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action, String ok) async {
    setState(() => _busy = true);
    final err = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    showMeshResult(context, err, ok: ok);
  }

  Future<bool> _confirm(String title, String body) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Evet'),
          ),
        ],
      ),
    );
    return r ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final mesh = MeshScope.of(context);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Yetkili')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(connectionSummary(mesh), style: text.labelLarge),
          const SizedBox(height: AppSpacing.md),
          if (!mesh.isAdmin) ...[
            TextField(
              controller: _pin,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Yetkili PIN',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () async {
                      final pin = _pin.text;
                      _pin.clear(); // PIN saklanmaz
                      await _run(
                        () => mesh.adminLogin(pin),
                        'Yetkili girişi yapıldı.',
                      );
                    },
              icon: const Icon(Icons.lock_open_rounded),
              label: const Text('Giriş yap'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              '5 yanlış denemede kart 5 dakika kilitlenir.',
              style: text.bodySmall,
            ),
          ] else ...[
            _Section('Ağın modu', [
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.crisis,
                      ),
                      onPressed: _busy
                          ? null
                          : () async {
                              if (!await _confirm(
                                'ACİL moda al',
                                'Tüm ağ ACİL moda geçecek. Emin misin?',
                              )) {
                                return;
                              }
                              await _run(
                                () => mesh.setNetworkMode(true),
                                'Ağ ACİL moda alındı.',
                              );
                            },
                      child: const Text('ACİL'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              if (!await _confirm(
                                'NORMAL moda al',
                                'Tüm ağ NORMAL moda dönecek. Emin misin?',
                              )) {
                                return;
                              }
                              await _run(
                                () => mesh.setNetworkMode(false),
                                'Ağ NORMAL moda alındı.',
                              );
                            },
                      child: const Text('NORMAL'),
                    ),
                  ),
                ],
              ),
            ]),
            _Section('Kaydı kapat (güvende yap)', [
              TextField(
                controller: _person,
                textCapitalization: TextCapitalization.characters,
                maxLength: 8,
                decoration: const InputDecoration(
                  labelText: 'Kişi kimliği (8 hane)',
                  border: OutlineInputBorder(),
                ),
              ),
              FilledButton.tonal(
                onPressed: _busy
                    ? null
                    : () => _run(
                        () =>
                            mesh.closeRecord(_person.text.trim().toUpperCase()),
                        'Kayıt kapatıldı.',
                      ),
                child: const Text('Kapat'),
              ),
            ]),
            _Section('Toplanma alanında görüldü', [
              TextField(
                controller: _tc,
                keyboardType: TextInputType.number,
                maxLength: 11,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'TC kimlik numarası',
                  border: OutlineInputBorder(),
                ),
              ),
              FilledButton.tonal(
                onPressed: _busy
                    ? null
                    : () async {
                        final tc = _tc.text.trim();
                        _tc.clear(); // TC saklanmaz, sadece kodu gider
                        await _run(
                          () => mesh.markSeen(tc),
                          'Güvende olarak işaretlendi.',
                        );
                      },
                child: const Text('Görüldü'),
              ),
            ]),
            _Section('Kart kurulumu', [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in CardRole.values)
                    ChoiceChip(
                      label: Text(r.label),
                      selected: mesh.info?.role == r,
                      onSelected: _busy
                          ? null
                          : (_) => _run(
                              () => mesh.setupRole(r),
                              'Rol: ${r.label}',
                            ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _cardName,
                maxLength: 23,
                decoration: const InputDecoration(
                  labelText: 'Kartın adı (ör. ACIL-FATIH-12)',
                  border: OutlineInputBorder(),
                ),
              ),
              FilledButton.tonal(
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => mesh.setupName(_cardName.text),
                        'Kart adı kaydedildi.',
                      ),
                child: const Text('Adı kaydet'),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        final loc = await ServicesScope.of(context).location
                            .current(timeout: const Duration(seconds: 10));
                        if (!context.mounted) return;
                        if (loc == null) {
                          showMeshResult(
                            context,
                            'Telefonun konumu alınamadı. GPS açık mı?',
                          );
                          return;
                        }
                        await _run(
                          () => mesh.setupLocation(loc.lat, loc.lng),
                          'Kartın konumu kaydedildi.',
                        );
                      },
                icon: const Icon(Icons.my_location_rounded),
                label: const Text('Kartın konumunu buraya ayarla'),
              ),
              const SizedBox(height: 4),
              Text(
                'Kartın konumu yönlü aktarma için şarttır. Telefonu kartın yanında tut.',
                style: text.bodySmall,
              ),
            ]),
          ],
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.children);
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            ...children,
          ],
        ),
      ),
    );
  }
}
