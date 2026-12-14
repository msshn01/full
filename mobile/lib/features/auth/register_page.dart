import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../utils/phone.dart';

/// İlk açılışta gösterilen kayıt ekranı: ad soyad + cep telefonu.
///
/// Numara, deprem gibi acil durumlarda kullanıcıya ulaşmak ve ihbarlarını
/// takip etmek için alınır. Şimdilik yalnızca telefonda saklanır
/// (SMS doğrulaması yok); sunucu hazır olunca oraya da gönderilecek.
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key, this.initial});

  /// Doluysa "bilgileri düzenle" olarak açılır.
  final UserProfile? initial;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final _phone = TextEditingController(
    text: TrPhone.format(widget.initial?.phone ?? ''),
  );
  late bool _consent = widget.initial != null;
  bool _consentError = false;

  bool get _editing => widget.initial != null;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    final formOk = _formKey.currentState!.validate();
    setState(() => _consentError = !_consent);
    if (!formOk || !_consent) return;

    FocusScope.of(context).unfocus();
    AppScope.read(context).register(
      UserProfile(name: _name.text.trim(), phone: TrPhone.digits(_phone.text)),
    );
    if (_editing) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Bilgileriniz kaydedildi.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: _editing ? AppBar(title: const Text('Bilgilerim')) : null,
      body: SafeArea(
        child: Form(
          key: _formKey,
          // Form kısa: hepsi bir kerede kurulsun (ListView aşağıdakileri geç kurar).
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_editing) ...[
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.location_city_rounded,
                        size: 52,
                        color: scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'CanMobil',
                    textAlign: TextAlign.center,
                    style: text.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    "Erzincan'ın şehir uygulaması",
                    textAlign: TextAlign.center,
                    style: text.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  Text('Kayıt olun', style: text.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Sadece adınız ve telefon numaranız yeterli. Şifre yok.',
                    style: text.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  style: text.titleMedium,
                  decoration: _decoration(
                    context,
                    label: 'Adınız soyadınız',
                    hint: 'Ör. Ayşe Yılmaz',
                    icon: Icons.person_rounded,
                  ),
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'Adınızı yazın.'
                      : null,
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                    TrPhoneInputFormatter(),
                  ],
                  style: text.titleMedium?.copyWith(letterSpacing: 1),
                  decoration: _decoration(
                    context,
                    label: 'Cep telefonunuz',
                    hint: '0532 123 45 67',
                    icon: Icons.phone_rounded,
                  ),
                  validator: (v) => TrPhone.validate(v ?? ''),
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Numaranız deprem gibi acil durumlarda size ulaşmak ve bildirimlerinizi takip etmek için kullanılır.',
                        style: text.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _ConsentBox(
                  value: _consent,
                  error: _consentError,
                  onChanged: (v) => setState(() {
                    _consent = v;
                    if (v) _consentError = false;
                  }),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.check_rounded),
                  label: Text(_editing ? 'Kaydet' : 'Kayıt ol ve devam et'),
                ),
                if (!_editing) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: () => AppScope.read(context).skipRegister(),
                    child: const Text('Şimdilik kayıt olmadan devam et'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _decoration(
    BuildContext context, {
    required String label,
    required String hint,
    required IconData icon,
  }) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 18,
      ),
      border: border(scheme.outline),
      enabledBorder: border(scheme.outline),
      focusedBorder: border(scheme.primary, 2),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 2),
      errorMaxLines: 2,
    );
  }
}

/// Büyük dokunma alanlı onay kutusu (KVKK).
class _ConsentBox extends StatelessWidget {
  const _ConsentBox({
    required this.value,
    required this.error,
    required this.onChanged,
  });

  final bool value;
  final bool error;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Material(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: error ? scheme.error : scheme.outlineVariant,
              width: error ? 2 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onChanged(!value),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Checkbox(
                    value: value,
                    onChanged: (v) => onChanged(v ?? false),
                  ),
                  Expanded(
                    child: Text(
                      'Bilgilerimin şehir hizmetleri ve acil durum bildirimleri için kullanılmasını kabul ediyorum (KVKK).',
                      style: text.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (error)
          Padding(
            padding: const EdgeInsets.only(
              top: AppSpacing.xs,
              left: AppSpacing.md,
            ),
            child: Text(
              'Devam etmek için onay kutusunu işaretleyin.',
              style: text.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
      ],
    );
  }
}
