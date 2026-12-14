import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../utils/launch.dart';
import '../../utils/phone.dart';
import '../../widgets/motion.dart';
import '../../widgets/ui.dart';
import '../auth/register_page.dart';
import 'accessibility_mode_card.dart';
import 'server_settings_card.dart';

/// Yumuşak geçişle tam ekran Ayarlar & Profil sayfasını açar.
Future<void> openSettingsPage(BuildContext context) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, _, _) => const SettingsPage(),
      transitionsBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(begin: const Offset(0.06, 0), end: Offset.zero).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

/// Erzincan CanMobil — Ayarlar, Kullanıcı Profili ve Acil Durum Bilgileri.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final isCrisis = state.isCrisis;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayarlar ve Profil'),
        flexibleSpace: AnimatedContainer(
          duration: const Duration(milliseconds: 350),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isCrisis
                  ? const [AppColors.crisisDeep, AppColors.crisis]
                  : const [AppColors.brandDeep, AppColors.brand],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          _ProfileHero(state: state),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(
                  title: 'Acil Durum ve Şehir Profilim',
                  subtitle: 'Afet anında ve mahalle bazlı bildirimlerde kullanılır',
                  icon: Icons.badge_outlined,
                  accent: AppColors.brand,
                ),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 40),
                  child: _EmergencyProfileCard(state: state),
                ),
                const SizedBox(height: AppSpacing.lg),

                const SectionHeader(
                  title: 'Görünüm ve Erişilebilirlik',
                  subtitle: 'Okuma konforunuza göre yazı boyutunu ayarlayın',
                  icon: Icons.text_fields_rounded,
                  accent: AppColors.alpineTeal,
                ),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 90),
                  child: _TextSizeCard(state: state),
                ),
                const SizedBox(height: AppSpacing.lg),

                const SectionHeader(
                  title: 'Engelli Modu',
                  subtitle: 'Uygulama ve yardım çağrın durumuna göre uyarlanır',
                  icon: Icons.accessible_forward_rounded,
                  accent: AppColors.brand,
                ),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 110),
                  child: AccessibilityModeCard(state: state),
                ),
                const SizedBox(height: AppSpacing.lg),

                const SectionHeader(
                  title: 'Uyarı ve Bildirim Tercihleri',
                  subtitle: 'Hangi şehir uyarılarını almak istediğinizi seçin',
                  icon: Icons.notifications_active_outlined,
                  accent: AppColors.copper,
                ),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 130),
                  child: _NotificationsCard(state: state),
                ),
                const SizedBox(height: AppSpacing.lg),

                const SectionHeader(
                  title: 'Kriz Modu ve Demo',
                  subtitle: 'Belediye / AFAD kriz görünümünü test edin',
                  icon: Icons.sos_rounded,
                  accent: AppColors.crisis,
                ),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 170),
                  child: _CrisisPreviewCard(state: state),
                ),
                const SizedBox(height: AppSpacing.lg),

                const SectionHeader(
                  title: 'Sunucu Bağlantısı',
                  subtitle: 'Belediye paneli, duyurular ve asistan bu sunucudan gelir',
                  icon: Icons.dns_rounded,
                  accent: AppColors.alpineTeal,
                ),
                const ServerSettingsCard(),
                const SizedBox(height: AppSpacing.lg),

                const SectionHeader(
                  title: 'Acil Hatlar ve Uygulama',
                  subtitle: 'Tek dokunuşla arama ve sürüm bilgileri',
                  icon: Icons.info_outline_rounded,
                  accent: AppColors.brand,
                ),
                _AboutAndHotlinesCard(state: state),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHero extends StatelessWidget {
  const _ProfileHero({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final user = state.user;
    final isCrisis = state.isCrisis;
    final readiness = (state.profileCompleteness * 100).round();
    final initial = (user != null && user.firstName.characters.isNotEmpty)
        ? user.firstName.characters.first.toUpperCase()
        : null;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isCrisis
              ? const [AppColors.crisisDeep, AppColors.crisis, Color(0xFFD84315)]
              : const [AppColors.brandDeep, AppColors.brand, AppColors.alpineTeal],
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: [
          BoxShadow(
            color: (isCrisis ? AppColors.crisis : AppColors.brandDeep).withValues(alpha: 0.22),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        child: Stack(
          children: [
            Positioned.fill(child: MunzurMountainBackdrop(isCrisis: isCrisis)),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: initial != null ? AppColors.copper : Colors.white.withValues(alpha: 0.16),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.65), width: 2.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: initial != null
                            ? Center(
                                child: Text(
                                  initial,
                                  style: text.headlineMedium?.copyWith(color: Colors.white),
                                ),
                              )
                            : ClipOval(
                                child: Image.asset(
                                  AppColors.erzincanArtwork,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(Icons.person_rounded, color: Colors.white, size: 34),
                                ),
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'Misafir Kullanıcı',
                              style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user != null
                                  ? TrPhone.format(user.phone)
                                  : 'Acil durumlarda ulaşılabilmesi için kayıt olun',
                              style: text.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.86)),
                            ),
                            if (state.neighborhood != null) ...[
                              const SizedBox(height: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.location_on_rounded, size: 14, color: Color(0xFFFFD599)),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: Text(
                                        state.neighborhood!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.bodySmall?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Acil durum profil hazırlık çubuğu
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Acil Durum Profil Hazırlığı',
                                style: text.labelMedium?.copyWith(color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              readiness == 100 ? '%100 Hazır' : '%$readiness',
                              style: text.labelLarge?.copyWith(
                                color: readiness == 100 ? const Color(0xFF69F0AE) : const Color(0xFFFFD599),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: state.profileCompleteness),
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeOutCubic,
                            builder: (context, value, _) => LinearProgressIndicator(
                              value: value,
                              minHeight: 8,
                              backgroundColor: Colors.white.withValues(alpha: 0.2),
                              valueColor: AlwaysStoppedAnimation<Color>(
                                readiness == 100 ? const Color(0xFF69F0AE) : const Color(0xFFFFD599),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                readiness == 100
                                    ? 'Tüm acil iletişim bilgileriniz eksiksiz.'
                                    : 'Mahalle, kan grubu ve acil yakın ekleyerek hazırlığınızı tamamlayın.',
                                style: text.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.88)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            PressableScale(
                              onTap: () {
                                if (user != null) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute<void>(builder: (_) => RegisterPage(initial: user)),
                                  );
                                } else {
                                  Navigator.of(context).pop();
                                  AppScope.read(context).signOut();
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      user != null ? Icons.edit_rounded : Icons.person_add_rounded,
                                      size: 18,
                                      color: isCrisis ? AppColors.crisis : AppColors.brandDeep,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      user != null ? 'Düzenle' : 'Kayıt ol',
                                      style: text.labelMedium?.copyWith(
                                        color: isCrisis ? AppColors.crisis : AppColors.brandDeep,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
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

class _EmergencyProfileCard extends StatelessWidget {
  const _EmergencyProfileCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final ice = state.emergencyContact;
    return _SettingsGroupCard(
      children: [
        _SettingsRow(
          icon: Icons.location_city_rounded,
          iconColor: AppColors.brand,
          title: 'Mahallem',
          subtitle: state.neighborhood ?? 'Erzincan mahallenizi seçin',
          highlightedValue: state.neighborhood != null,
          onTap: () => _pickNeighborhood(context, state.neighborhood),
        ),
        _SettingsRow(
          icon: Icons.bloodtype_rounded,
          iconColor: AppColors.crisis,
          title: 'Kan grubum',
          subtitle: state.bloodType ?? 'Belirtilmedi (acil durum için önerilir)',
          highlightedValue: state.bloodType != null,
          onTap: () => _pickBloodType(context, state.bloodType),
        ),
        _SettingsRow(
          icon: Icons.contact_phone_rounded,
          iconColor: AppColors.success,
          title: 'Acil durum yakınım',
          subtitle: ice == null ? 'Yakın adı ve telefon numarası ekleyin' : '${ice.name} · ${TrPhone.format(ice.phone)}',
          highlightedValue: ice != null,
          isLast: true,
          trailing: ice == null
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Acil yakını ara',
                      onPressed: () => callNumber(context, '0${ice.phone}'),
                      icon: const Icon(Icons.call_rounded, color: AppColors.success),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: Color(0xFF718499)),
                  ],
                ),
          onTap: () => _editEmergencyContact(context, ice),
        ),
      ],
    );
  }

  Future<void> _pickNeighborhood(BuildContext context, String? current) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final text = Theme.of(ctx).textTheme;
        final scheme = Theme.of(ctx).colorScheme;
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          maxChildSize: 0.88,
          minChildSize: 0.4,
          builder: (_, controller) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
                child: Row(
                  children: [
                    Expanded(child: Text('Erzincan Mahalleniz', style: text.titleLarge)),
                    if (current != null)
                      TextButton(
                        onPressed: () {
                          AppScope.read(context).setNeighborhood(null);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Temizle'),
                      ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  itemCount: erzincanNeighborhoods.length,
                  separatorBuilder: (_, _) => Divider(indent: 16, endIndent: 16, color: scheme.outlineVariant),
                  itemBuilder: (_, i) {
                    final m = erzincanNeighborhoods[i];
                    final selected = m == current;
                    return ListTile(
                      leading: Icon(
                        selected ? Icons.check_circle_rounded : Icons.location_on_outlined,
                        color: selected ? scheme.primary : scheme.onSurfaceVariant,
                      ),
                      title: Text(
                        m,
                        style: text.titleSmall?.copyWith(
                          color: selected ? scheme.primary : null,
                          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        AppScope.read(context).setNeighborhood(m);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickBloodType(BuildContext context, String? current) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final text = Theme.of(ctx).textTheme;
        final scheme = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Kan Grubunuz', style: text.titleLarge)),
                    if (current != null)
                      TextButton(
                        onPressed: () {
                          AppScope.read(context).setBloodType(null);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Temizle'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text('Acil müdahale durumlarında hızlı bilgi sağlar.', style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final b in bloodTypes)
                      ChoiceChip(
                        label: Text(b),
                        selected: b == current,
                        selectedColor: AppColors.dangerBg,
                        checkmarkColor: AppColors.crisis,
                        labelStyle: text.titleSmall?.copyWith(
                          color: b == current ? AppColors.crisis : scheme.onSurface,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        onSelected: (_) {
                          HapticFeedback.selectionClick();
                          AppScope.read(context).setBloodType(b);
                          Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _editEmergencyContact(BuildContext context, EmergencyContact? current) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: current?.name ?? '');
    final phoneCtrl = TextEditingController(text: TrPhone.format(current?.phone ?? ''));

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final text = Theme.of(ctx).textTheme;
        final scheme = Theme.of(ctx).colorScheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            MediaQuery.of(ctx).viewInsets.bottom + AppSpacing.lg,
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Acil Durum Yakını', style: text.titleLarge),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Deprem veya acil durumda hızlıca aramak istediğiniz bir yakınınızı kaydedin.',
                    style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Yakınınızın adı (ör. Ahmet · Abim)',
                      prefixIcon: const Icon(Icons.person_rounded),
                      filled: true,
                      fillColor: scheme.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    validator: (v) => (v == null || v.trim().length < 2) ? 'Adını yazın.' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                      TrPhoneInputFormatter(),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Cep telefonu',
                      hintText: '0532 123 45 67',
                      prefixIcon: const Icon(Icons.phone_rounded),
                      filled: true,
                      fillColor: scheme.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    validator: (v) => TrPhone.validate(v ?? ''),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  FilledButton.icon(
                    onPressed: () {
                      if (!formKey.currentState!.validate()) return;
                      AppScope.read(context).setEmergencyContact(
                        EmergencyContact(
                          name: nameCtrl.text.trim(),
                          phone: TrPhone.digits(phoneCtrl.text),
                        ),
                      );
                      Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Kaydet'),
                  ),
                  if (current != null) ...[
                    const SizedBox(height: AppSpacing.xs),
                    TextButton.icon(
                      onPressed: () {
                        AppScope.read(context).setEmergencyContact(null);
                        Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.crisis),
                      label: const Text('Kişiyi kaldır', style: TextStyle(color: AppColors.crisis)),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );

    nameCtrl.dispose();
    phoneCtrl.dispose();
  }
}

class _TextSizeCard extends StatelessWidget {
  const _TextSizeCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return _SettingsGroupCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        // Canlı önizleme kutusu
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.visibility_outlined, size: 17, color: scheme.primary),
                  const SizedBox(width: 6),
                  Text('Canlı önizleme', style: text.labelMedium?.copyWith(color: scheme.primary)),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Sakaltutan Geçidi açık, Erzincan merkezde hava açık ve serin.',
                style: text.bodyLarge,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final option in TextSizeOption.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TextSizeOptionTile(
              option: option,
              selected: state.textSize == option,
              onTap: () {
                HapticFeedback.selectionClick();
                AppScope.read(context).setTextSize(option);
              },
            ),
          ),
      ],
    );
  }
}

class _NotificationsCard extends StatelessWidget {
  const _NotificationsCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _SettingsGroupCard(
      children: [
        SwitchListTile(
          secondary: _IconBox(icon: Icons.waves_rounded, color: AppColors.crisis),
          title: const Text('Deprem uyarıları'),
          subtitle: const Text('Erzincan çevresi 4 ve üzeri sarsıntılar'),
          value: state.notifyQuakes,
          onChanged: (v) => AppScope.read(context).setNotifyQuakes(v),
        ),
        Divider(indent: 16, endIndent: 16, color: scheme.outlineVariant),
        SwitchListTile(
          secondary: _IconBox(icon: Icons.ac_unit_rounded, color: AppColors.roadAccent),
          title: const Text('Buzlanma ve geçit yolları'),
          subtitle: const Text('Sakaltutan, Kızıldağ kar ve zincir uyarıları'),
          value: state.notifyWeather,
          onChanged: (v) => AppScope.read(context).setNotifyWeather(v),
        ),
        Divider(indent: 16, endIndent: 16, color: scheme.outlineVariant),
        SwitchListTile(
          secondary: _IconBox(icon: Icons.campaign_rounded, color: AppColors.copper),
          title: const Text('Kesintiler ve duyurular'),
          subtitle: const Text('Elektrik, su, doğalgaz ve belediye duyuruları'),
          value: state.notifyOutages,
          onChanged: (v) => AppScope.read(context).setNotifyOutages(v),
        ),
      ],
    );
  }
}

class _CrisisPreviewCard extends StatelessWidget {
  const _CrisisPreviewCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final on = state.isCrisis;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      decoration: BoxDecoration(
        color: on ? AppColors.dangerBg : AppColors.cardSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(
          color: on ? AppColors.crisis.withValues(alpha: 0.45) : scheme.outlineVariant,
          width: on ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (on ? AppColors.crisis : AppColors.brandDeep).withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppSpacing.radius)),
          secondary: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.dangerBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: on
                ? const Center(child: PulseDot(color: AppColors.crisis, size: 10))
                : const Icon(Icons.sos_rounded, color: AppColors.crisis),
          ),
          title: Text(
            'Kriz modu önizleme',
            style: text.titleSmall?.copyWith(color: on ? AppColors.crisis : null, fontWeight: FontWeight.w800),
          ),
          subtitle: const Text('Demo için. Gerçekte belediye/AFAD panelinden tek tuşla açılır.'),
          value: on,
          activeThumbColor: AppColors.crisis,
          onChanged: (v) {
            HapticFeedback.mediumImpact();
            AppScope.read(context).setCityMode(v ? CityMode.crisis : CityMode.normal);
            if (v) Navigator.of(context).pop();
          },
        ),
      ),
    );
  }
}

class _AboutAndHotlinesCard extends StatelessWidget {
  const _AboutAndHotlinesCard({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return _SettingsGroupCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _HotlineButton(label: '112 Acil', color: AppColors.crisis, onTap: () => callNumber(context, '112')),
            _HotlineButton(label: '122 AFAD', color: AppColors.copper, onTap: () => callNumber(context, '122')),
            _HotlineButton(label: '159 Yol', color: AppColors.brand, onTap: () => callNumber(context, '159')),
          ],
        ),
        const SizedBox(height: 16),
        const Divider(),
        const SizedBox(height: 14),
        Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                AppColors.erzincanArtwork,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(Icons.location_city_rounded, size: 40),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('CanMobil · Erzincan', style: text.titleSmall),
                  Text(
                    'Sürüm 1.0 · Hackathon\'26 (bonanza-soft)',
                    style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (state.user != null) ...[
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.crisis,
                side: BorderSide(color: AppColors.crisis.withValues(alpha: 0.4)),
              ),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Çıkış yapılsın mı?'),
                    content: const Text('Kayıtlı adınız, numaranız ve acil durum profil bilgileriniz bu telefondan silinir.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: AppColors.crisis),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Çıkış yap'),
                      ),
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
          ),
        ],
      ],
    );
  }
}

class _HotlineButton extends StatelessWidget {
  const _HotlineButton({required this.label, required this.color, required this.onTap});

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.call_rounded, size: 18, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color, fontSize: 14.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children, this.padding});

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandDeep.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlightedValue = false,
    this.isLast = false,
    this.trailing,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlightedValue;
  final bool isLast;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 12),
          decoration: isLast ? null : BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
          child: Row(
            children: [
              _IconBox(icon: icon, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: text.bodyMedium?.copyWith(
                        color: highlightedValue ? scheme.primary : scheme.onSurfaceVariant,
                        fontWeight: highlightedValue ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              trailing ?? Icon(Icons.chevron_right_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}

/// Ortak yazı boyutu seçim kutusu (Ayarlar sayfası ve hızlı yazı boyutu alt penceresi için).
class TextSizeOptionTile extends StatelessWidget {
  const TextSizeOptionTile({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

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
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: selected ? scheme.primary.withValues(alpha: 0.11) : scheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 58),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: selected ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        option.label,
                        style: base.copyWith(
                          fontSize: base.fontSize! * option.scale,
                          fontWeight: FontWeight.w700,
                          color: selected ? scheme.primary : scheme.onSurface,
                        ),
                      ),
                    ),
                    if (selected) Icon(Icons.check_circle_rounded, color: scheme.primary),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
