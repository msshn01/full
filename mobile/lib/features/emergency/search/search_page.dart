import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme.dart';
import '../../../widgets/ui.dart';
import '../mesh/mesh_codec.dart';
import '../mesh/mesh_scope.dart';

/// Yakınını ara (§13): TC → 6 haneli kod → kart sadece durumu söyler, konum ASLA dönmez.
/// TC numarası saklanmaz; ekrandan çıkınca silinir.
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _tc = TextEditingController();
  bool _busy = false;
  SonucLine? _result;
  String? _error;

  @override
  void dispose() {
    _tc.clear();
    _tc.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    final r = await MeshScope.read(context).search(_tc.text.trim());
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = r.result;
      _error = r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Yakınını ara')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(
            'Yakınının TC kimlik numarasını gir. Numara telefonundan çıkmaz: ağa sadece ondan '
            'türetilen 6 haneli kod gider. Kart konum bilgisi vermez, sadece durumu söyler.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _tc,
            keyboardType: TextInputType.number,
            maxLength: 11,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'TC kimlik numarası',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _search(),
          ),
          FilledButton.icon(
            onPressed: _busy ? null : _search,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search_rounded),
            label: const Text('Sor'),
          ),
          const SizedBox(height: AppSpacing.md),
          if (_error != null)
            AlertBox(level: StatusLevel.warning, title: _error!),
          if (r != null) ...[
            switch (r.result) {
              SearchResult.iyi => AlertBox(
                level: StatusLevel.ok,
                title: 'Güvende olarak işaretlenmiş',
                message: r.minutesAgo == null
                    ? null
                    : '${r.minutesAgo} dk önce',
              ),
              SearchResult.yardimBekliyor => const AlertBox(
                level: StatusLevel.danger,
                title: 'Yardım bekliyor',
                message: 'Ekipler haberdar.',
              ),
              SearchResult.ekipYolda => const AlertBox(
                level: StatusLevel.warning,
                title: 'Kurtarma ekibi yolda',
              ),
              SearchResult.haberYok => const AlertBox(
                level: StatusLevel.info,
                title: 'Bu kartta henüz haber yok',
              ),
            },
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Sonuç sadece bağlı olduğun kartın bildikleridir. Başka bir karta yakınken tekrar deneyebilirsin.',
              style: text.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
