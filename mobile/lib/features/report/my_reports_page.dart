import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../core/server/api_client.dart';
import 'report_models.dart';
import 'report_repository.dart';
import 'report_visuals.dart';

/// "Bildirimlerim": bu telefondan gönderilen ihbarlar ve belediyedeki durumları.
class MyReportsPage extends StatefulWidget {
  const MyReportsPage({super.key, required this.repository});

  final ReportRepository repository;

  @override
  State<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<MyReportsPage> {
  List<MyReport>? _reports;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.repository.mine();
      if (!mounted) return;
      setState(() {
        _reports = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.statusCode != null
            ? 'Sunucu listeyi şu an veremiyor.'
            : 'Sunucuya ulaşılamadı. Bağlantını kontrol et.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Liste alınamadı.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bildirimlerim')),
      body: RefreshIndicator(onRefresh: _load, child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final reports = _reports;
    if (_loading && reports == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && reports == null) {
      return _Message(
        icon: Icons.cloud_off_rounded,
        title: 'Bildirimlerin yüklenemedi',
        message: _error!,
        action: FilledButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Tekrar dene'),
        ),
      );
    }
    if (reports == null || reports.isEmpty) {
      return const _Message(
        icon: Icons.inbox_rounded,
        title: 'Henüz bir ihbarın yok',
        message: 'Gönderdiğin ihbarlar burada durumlarıyla birlikte görünür.',
      );
    }
    final open = reports.where((r) => r.status != ReportStatus.resolved).length;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        Text(
          '${reports.length} ihbar · $open tanesi devam ediyor',
          style: text.titleMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final r in reports) ...[
          _ReportCard(report: r),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const SizedBox(height: 80),
        Icon(icon, size: 64, color: AppColors.brand.withValues(alpha: 0.5)),
        const SizedBox(height: AppSpacing.md),
        Text(title, style: text.titleLarge, textAlign: TextAlign.center),
        const SizedBox(height: AppSpacing.xs),
        Text(message, style: text.bodyMedium, textAlign: TextAlign.center),
        if (action != null) ...[
          const SizedBox(height: AppSpacing.md),
          Center(child: action),
        ],
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report});

  final MyReport report;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final r = report;
    final meta = [
      if (r.createdAt != null) _date(r.createdAt!),
      if (r.neighborhood != null && r.neighborhood!.isNotEmpty) r.neighborhood!,
      '#${r.id}',
    ].join(' · ');
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.cardSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryIcon(r.category),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.category?.label ?? 'İhbar', style: text.titleMedium),
                    Text(meta, style: text.bodySmall),
                  ],
                ),
              ),
              _StatusBadge(status: r.status),
            ],
          ),
          if (r.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              r.description,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: text.bodyMedium,
            ),
          ],
          if (r.photoUrl != null) ...[
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(
                r.photoUrl!,
                height: 140,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          _Progress(status: r.status),
          if (r.department != null || r.urgency != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              [
                if (r.department != null) r.department!,
                if (r.urgency != null) 'Aciliyet ${r.urgency}/5',
                if (r.supportCount > 0) '${r.supportCount} kişi destekledi',
              ].join(' · '),
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  static String _date(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 16, color: status.color),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: status.color),
          ),
        ],
      ),
    );
  }
}

/// Alındı → İnceleniyor → Çözüldü çizgisi.
class _Progress extends StatelessWidget {
  const _Progress({required this.status});

  final ReportStatus status;

  @override
  Widget build(BuildContext context) {
    final reached = ReportStatus.values.indexOf(status);
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        for (final (i, s) in ReportStatus.values.indexed) ...[
          if (i > 0)
            Expanded(
              child: Container(
                height: 3,
                color: i <= reached ? status.color : AppColors.cardBorder,
              ),
            ),
          Column(
            children: [
              Icon(
                i <= reached
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 18,
                color: i <= reached ? status.color : AppColors.cardBorder,
              ),
              Text(s.label, style: text.labelSmall),
            ],
          ),
        ],
      ],
    );
  }
}
