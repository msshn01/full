import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../data/weather.dart';
import '../../utils/tr_format.dart';
import '../../widgets/ui.dart';

StatusLevel _levelOf(WarningLevel l) => switch (l) {
      WarningLevel.danger => StatusLevel.danger,
      WarningLevel.warning => StatusLevel.warning,
      WarningLevel.info => StatusLevel.info,
    };

String _deg(double v) => '${v.round()}°';

/// Ana sayfanın en üstündeki hava uyarıları (buzlanma, kar, soğuk, rüzgâr).
/// Uyarı yoksa hiçbir şey göstermez.
class WeatherWarnings extends StatelessWidget {
  const WeatherWarnings({super.key, required this.future});

  final Future<WeatherData> future;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<WeatherData>(
      future: future,
      builder: (context, snap) {
        final data = snap.data;
        if (data == null) return const SizedBox.shrink();
        final warnings = iceWarnings(data);
        if (warnings.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: Column(
            children: [
              for (final w in warnings)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AlertBox(level: _levelOf(w.level), title: w.title, message: w.message),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Hava durumu kartı: şu an + saatlik + 7 gün.
class WeatherCard extends StatelessWidget {
  const WeatherCard({super.key, required this.future, required this.onRetry});

  final Future<WeatherData> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.wb_sunny_rounded,
      title: 'Hava durumu',
      subtitle: 'Erzincan merkez',
      accent: const Color(0xFFB45309),
      child: FutureBuilder<WeatherData>(
        future: future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingBlock(label: 'Hava durumu alınıyor…');
          }
          final data = snap.data;
          if (snap.hasError || data == null) {
            return ErrorBlock(message: 'Hava durumu şu an alınamadı.', onRetry: onRetry);
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Current(data.current),
              const SizedBox(height: AppSpacing.md),
              _SectionTitle('Saatlik'),
              _Hourly(data.hourly),
              const SizedBox(height: AppSpacing.md),
              _SectionTitle('7 günlük'),
              _Daily(data.daily),
              SourceLine(source: 'Open-Meteo', updatedAt: data.updatedAt, isSample: data.isSample),
            ],
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );
}

class _Current extends StatelessWidget {
  const _Current(this.c);

  final CurrentWeather c;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final label = WeatherCode.label(c.code);

    return Semantics(
      label: 'Şu an ${c.temperature.round()} derece, $label. '
          'Hissedilen ${c.feelsLike.round()} derece. Nem yüzde ${c.humidity}. Rüzgâr ${c.windSpeed.round()} kilometre.',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(WeatherCode.icon(c.code), size: 64, color: scheme.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_deg(c.temperature), style: text.displaySmall?.copyWith(fontWeight: FontWeight.w800)),
                    Text(label, style: text.titleMedium),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _Fact(icon: Icons.thermostat_rounded, text: 'Hissedilen ${_deg(c.feelsLike)}'),
              _Fact(icon: Icons.water_drop_outlined, text: 'Nem %${c.humidity}'),
              _Fact(icon: Icons.air_rounded, text: 'Rüzgâr ${c.windSpeed.round()} km/sa'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: scheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(text, style: Theme.of(context).textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _Hourly extends StatelessWidget {
  const _Hourly(this.hours);

  final List<HourlyWeather> hours;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < hours.length; i++)
            Semantics(
              label: '${i == 0 ? 'Şimdi' : 'Saat ${TrFormat.time(hours[i].time)}'}, '
                  '${hours[i].temperature.round()} derece, ${WeatherCode.label(hours[i].code)}, '
                  'yağış ihtimali yüzde ${hours[i].precipProbability}',
              excludeSemantics: true,
              child: Container(
                // Sabit genişlik yerine en az 76: büyük yazıda kutu da büyür.
                constraints: const BoxConstraints(minWidth: 76),
                margin: const EdgeInsets.only(right: AppSpacing.sm),
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                decoration: BoxDecoration(
                  color: i == 0 ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Text(
                      i == 0 ? 'Şimdi' : '${hours[i].time.hour.toString().padLeft(2, '0')}:00',
                      style: text.labelMedium?.copyWith(color: i == 0 ? scheme.onPrimaryContainer : null),
                    ),
                    const SizedBox(height: 6),
                    Icon(WeatherCode.icon(hours[i].code), size: 28, color: i == 0 ? scheme.onPrimaryContainer : scheme.primary),
                    const SizedBox(height: 6),
                    Text(
                      _deg(hours[i].temperature),
                      style: text.titleMedium?.copyWith(color: i == 0 ? scheme.onPrimaryContainer : null),
                    ),
                    _RainChance(
                      hours[i].precipProbability,
                      color: i == 0 ? scheme.onPrimaryContainer : null,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Yağış ihtimali: damla simgesi + yüzde. %10'un altındaysa boş bırakılır (gürültü olmasın).
class _RainChance extends StatelessWidget {
  const _RainChance(this.percent, {this.color});

  final int percent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? const Color(0xFF1565C0);
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(color: c);
    if (percent < 10) return Text(' ', style: style);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.water_drop_rounded, size: 16, color: c),
        const SizedBox(width: 2),
        Text('%$percent', style: style),
      ],
    );
  }
}

/// 7 günlük tahmin: önce 3 gün, düğmeyle tüm hafta (ana sayfa kısa kalsın).
class _Daily extends StatefulWidget {
  const _Daily(this.days);

  final List<DailyWeather> days;

  @override
  State<_Daily> createState() => _DailyState();
}

class _DailyState extends State<_Daily> {
  static const _collapsedCount = 3;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final days = _expanded ? widget.days : widget.days.take(_collapsedCount).toList();
    final hidden = widget.days.length - _collapsedCount;

    return Column(
      children: [
        for (final d in days)
          Semantics(
            label: '${TrFormat.dayLabel(d.date)}: ${WeatherCode.label(d.code)}, '
                'en düşük ${d.min.round()}, en yüksek ${d.max.round()} derece, '
                'yağış ihtimali yüzde ${d.precipProbability}',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(TrFormat.dayLabel(d.date), style: text.titleSmall),
                        Text(
                          WeatherCode.label(d.code),
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  Icon(WeatherCode.icon(d.code), color: scheme.primary, size: 26),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: 64,
                    child: Align(alignment: Alignment.centerRight, child: _RainChance(d.precipProbability)),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    '${_deg(d.min)} / ${_deg(d.max)}',
                    style: text.titleSmall,
                  ),
                ],
              ),
            ),
          ),
        if (hidden > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: Icon(_expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              label: Text(_expanded ? 'Daha az göster' : 'Tüm haftayı göster ($hidden gün daha)'),
            ),
          ),
      ],
    );
  }
}
