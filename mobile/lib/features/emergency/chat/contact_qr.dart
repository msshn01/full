import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/theme.dart';
import '../mesh/identity.dart';
import '../mesh/mesh_protocol.dart';
import '../mesh/mesh_scope.dart';
import '../mesh_widgets.dart';

/// "Kodumu göster": başkası okutup beni kişi olarak ekler (§6.1).
class MyCodePage extends StatelessWidget {
  const MyCodePage({super.key});

  @override
  Widget build(BuildContext context) {
    final mesh = MeshScope.of(context);
    final text = Theme.of(context).textTheme;
    final qr = mesh.myQr;
    return Scaffold(
      appBar: AppBar(title: const Text('Kişi kodum')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppSpacing.radius),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: QrImageView(
                data: qr,
                size: 240,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            displayName(mesh.name),
            textAlign: TextAlign.center,
            style: text.headlineSmall,
          ),
          SelectableText(
            mesh.personId,
            textAlign: TextAlign.center,
            style: text.titleLarge?.copyWith(
              letterSpacing: 3,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            mesh.myCard == null
                ? 'Henüz bir karta bağlanmadın. Bağlandıktan sonra kodun, mesajların sana daha hızlı '
                      'ulaşması için kartının bilgisini de taşır.'
                : 'Yakınların bu kodu okutunca internet olmadan sana mesaj atabilir.',
            textAlign: TextAlign.center,
            style: text.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: qr));
              showMeshResult(context, null, ok: 'Kod kopyalandı.');
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Metin olarak kopyala'),
          ),
        ],
      ),
    );
  }
}

/// "Kişi ekle": QR okut ya da 8 haneli kimliği elle gir.
class AddContactPage extends StatefulWidget {
  const AddContactPage({super.key});

  @override
  State<AddContactPage> createState() => _AddContactPageState();
}

class _AddContactPageState extends State<AddContactPage> {
  final _id = TextEditingController();
  final _name = TextEditingController();
  bool _done = false;
  bool _camera = true;

  @override
  void dispose() {
    _id.dispose();
    _name.dispose();
    super.dispose();
  }

  void _add(String raw, {String? name}) {
    if (_done) return;
    final c = parseContactQr(raw);
    if (c == null) {
      showMeshResult(
        context,
        'Kod tanınmadı. Acil durum ağı kişi kodu ya da 8 haneli kimlik olmalı.',
      );
      return;
    }
    final mesh = MeshScope.read(context);
    if (c.person == mesh.personId) {
      showMeshResult(context, 'Bu senin kendi kodun.');
      return;
    }
    _done = true;
    final n = (name != null && name.trim().isNotEmpty)
        ? meshName(name)
        : c.name;
    final contact = mesh.addContact(
      c.person,
      name: n,
      card: c.card,
      location: c.location,
    );
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(contact.person);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Kişi ekle')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          if (_camera)
            ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radius),
              child: SizedBox(
                height: 280,
                child: MobileScanner(
                  onDetect: (capture) {
                    for (final b in capture.barcodes) {
                      final v = b.rawValue;
                      if (v != null && v.startsWith('acilmesh:')) {
                        _add(v);
                        return;
                      }
                    }
                  },
                  errorBuilder: (context, error) => Container(
                    color: AppColors.canvas,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: const Text(
                      'Kamera açılamadı. Kimliği aşağıya elle yazabilirsin.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            )
          else
            OutlinedButton.icon(
              onPressed: () => setState(() => _camera = true),
              icon: const Icon(Icons.qr_code_scanner_rounded),
              label: const Text('QR okut'),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Karşındakinin "Kişi kodum" ekranındaki QR\'ı okut.',
            style: text.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const Divider(height: AppSpacing.xl),
          Text('Elle ekle', style: text.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _id,
            textCapitalization: TextCapitalization.characters,
            maxLength: 8,
            decoration: const InputDecoration(
              labelText: '8 haneli kişi kimliği (ör. 4AC93586)',
              border: OutlineInputBorder(),
            ),
            onTap: () => setState(() => _camera = false),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Ad (isteğe bağlı)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: () => _add(_id.text.trim(), name: _name.text),
            icon: const Icon(Icons.person_add_rounded),
            label: const Text('Ekle'),
          ),
        ],
      ),
    );
  }
}
