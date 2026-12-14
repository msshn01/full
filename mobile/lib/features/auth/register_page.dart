import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../utils/phone.dart';
import '../../widgets/motion.dart';

/// İlk açılışta gösterilen kayıt ekranı: Erzincan karşılama + ad soyad + cep telefonu.
///
/// Numara, deprem gibi acil durumlarda kullanıcıya ulaşmak ve ihbarlarını
/// takip etmek için alınır. Şimdilik yalnızca telefonda saklanır.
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

    // Üstteki koyu mavi alanın üzerinde saat/pil simgeleri beyaz olsun.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _editing ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        appBar: _editing ? AppBar(title: const Text('Bilgilerim')) : null,
        body: Form(
          key: _formKey,
          // Form kısa: hepsi bir kerede kurulsun (ListView aşağıdakileri geç kurar).
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_editing)
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppColors.brandDeep,
                          AppColors.brand,
                          AppColors.alpineTeal,
                        ],
                      ),
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(34),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(34),
                      ),
                      child: Stack(
                        children: [
                          const Positioned.fill(
                            child: MunzurMountainBackdrop(isCrisis: false),
                          ),
                          SafeArea(
                            bottom: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.lg,
                                AppSpacing.lg,
                                AppSpacing.lg,
                                28,
                              ),
                              child: Column(
                                children: [
                                  FadeSlideIn(
                                    child: Container(
                                      width: 112,
                                      height: 112,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white.withValues(
                                            alpha: 0.7,
                                          ),
                                          width: 3,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: 0.28,
                                            ),
                                            blurRadius: 20,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: ClipOval(
                                        child: Image.asset(
                                          AppColors.erzincanArtwork,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            color: AppColors.alpineTeal,
                                            child: const Icon(
                                              Icons.location_city_rounded,
                                              size: 52,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  FadeSlideIn(
                                    delay: const Duration(milliseconds: 60),
                                    child: Text(
                                      'CanMobil',
                                      textAlign: TextAlign.center,
                                      style: text.headlineMedium?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  FadeSlideIn(
                                    delay: const Duration(milliseconds: 100),
                                    child: Text(
                                      "Erzincan'ın akıllı şehir ve acil durum uygulaması",
                                      textAlign: TextAlign.center,
                                      style: text.bodyMedium?.copyWith(
                                        color: Colors.white.withValues(
                                          alpha: 0.88,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SafeArea(
                  top: _editing,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.xl,
                    ),
                    child: FadeSlideIn(
                      delay: const Duration(milliseconds: 120),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        decoration: BoxDecoration(
                          color: AppColors.cardSurface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: scheme.outlineVariant),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.brandDeep.withValues(
                                alpha: 0.06,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!_editing) ...[
                              Text('Hızlı kayıt', style: text.titleLarge),
                              const SizedBox(height: AppSpacing.xs),
                              Text(
                                'Sadece adınız ve telefon numaranız yeterli. Şifre yok.',
                                style: text.bodyMedium?.copyWith(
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
                              validator: (v) =>
                                  (v == null || v.trim().length < 2)
                                  ? 'Adınızı yazın.'
                                  : null,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextFormField(
                              controller: _phone,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.done,
                              autofillHints: const [
                                AutofillHints.telephoneNumber,
                              ],
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9+ ]'),
                                ),
                                TrPhoneInputFormatter(),
                              ],
                              style: text.titleMedium?.copyWith(
                                letterSpacing: 1,
                              ),
                              decoration: _decoration(
                                context,
                                label: 'Cep telefonunuz',
                                hint: '0532 123 45 67',
                                icon: Icons.phone_rounded,
                              ),
                              validator: (v) => TrPhone.validate(v ?? ''),
                              onFieldSubmitted: (_) => _submit(),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.infoBg.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.shield_outlined,
                                    size: 20,
                                    color: AppColors.info,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      'Numaranız deprem gibi acil durumlarda size ulaşmak ve bildirimlerinizi takip etmek için kullanılır.',
                                      style: text.bodySmall?.copyWith(
                                        color: const Color(0xFF1B3A54),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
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
                              label: Text(
                                _editing ? 'Kaydet' : 'Kayıt ol ve devam et',
                              ),
                            ),
                            if (!_editing) ...[
                              const SizedBox(height: AppSpacing.sm),
                              TextButton(
                                onPressed: () =>
                                    AppScope.read(context).skipRegister(),
                                child: const Text(
                                  'Şimdilik kayıt olmadan devam et',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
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
      prefixIcon: Icon(icon, color: scheme.primary),
      filled: true,
      fillColor: scheme.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: 18,
      ),
      border: border(scheme.outlineVariant),
      enabledBorder: border(scheme.outlineVariant),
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
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: value
                ? scheme.primary.withValues(alpha: 0.06)
                : scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: error
                  ? scheme.error
                  : (value ? scheme.primary : scheme.outlineVariant),
              width: error || value ? 1.8 : 1,
            ),
          ),
          child: Material(
            color: Colors.transparent,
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
                        style: text.bodySmall,
                      ),
                    ),
                  ],
                ),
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
              style: text.bodySmall?.copyWith(
                color: scheme.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}
