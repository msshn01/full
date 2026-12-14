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

/// Hava durumu kartı: şu an + saatlik + animasyonlu açılır 7 gün.
class WeatherCard extends StatelessWidget {
  const WeatherCard({super.key, required this.future, required this.onRetry});

  final Future<WeatherData> future;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return InfoCard(
      icon: Icons.wb_sunny_rounded,
      title: 'Hava durumu',
      subtitle: 'Erzincan merkez · saatlik ve 7 günlük',
      accent: AppColors.weatherAccent,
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
              const _SectionTitle('Saatlik tahmin'),
              _Hourly(data.hourly),
              const SizedBox(height: AppSpacing.md),
              const _SectionTitle('7 günlük tahmin'),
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
        child: Text(
          text,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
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
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              scheme.primary.withValues(alpha: 0.08),
              AppColors.copper.withValues(alpha: 0.08),
            ],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.brandDeep.withValues(alpha: 0.07),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(WeatherCode.icon(c.code), size: 38, color: AppColors.weatherAccent),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_deg(c.temperature), style: text.displaySmall),
                      Text(label, style: text.titleMedium?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: scheme.primary),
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
                // Sabit genişlik yerine en az 78: büyük yazıda kutu da büyür.
                constraints: const BoxConstraints(minWidth: 78),
                margin: const EdgeInsets.only(right: AppSpacing.sm),
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                decoration: BoxDecoration(
                  gradient: i == 0
                      ? LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [scheme.primary, AppColors.alpineTeal],
                        )
                      : null,
                  color: i == 0 ? null : scheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: i == 0 ? Colors.transparent : scheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    Text(
                      i == 0 ? 'Şimdi' : '${hours[i].time.hour.toString().padLeft(2, '0')}:00',
                      style: text.labelMedium?.copyWith(color: i == 0 ? Colors.white : scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    Icon(
                      WeatherCode.icon(hours[i].code),
                      size: 26,
                      color: i == 0 ? const Color(0xFFFFD599) : scheme.primary,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _deg(hours[i].temperature),
                      style: text.titleMedium?.copyWith(color: i == 0 ? Colors.white : null),
                    ),
                    _RainChance(
                      hours[i].precipProbability,
                      color: i == 0 ? Colors.white.withValues(alpha: 0.9) : null,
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
    final c = color ?? AppColors.info;
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(color: c, fontSize: 12.5);
    if (percent < 10) return Text(' ', style: style);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.water_drop_rounded, size: 15, color: c),
        const SizedBox(width: 2),
        Text('%$percent', style: style),
      ],
    );
  }
}

/// 7 günlük tahmin: önce 3 gün, yumuşak açılma animasyonuyla tüm hafta.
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
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              for (var i = 0; i < days.length; i++)
                Semantics(
                  label: '${TrFormat.dayLabel(days[i].date)}: ${WeatherCode.label(days[i].code)}, '
                      'en düşük ${days[i].min.round()}, en yüksek ${days[i].max.round()} derece, '
                      'yağış ihtimali yüzde ${days[i].precipProbability}',
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: i == days.length - 1
                        ? null
                        : BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(TrFormat.dayLabel(days[i].date), style: text.titleSmall),
                              Text(
                                WeatherCode.label(days[i].code),
                                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        Icon(WeatherCode.icon(days[i].code), color: scheme.primary, size: 25),
                        const SizedBox(width: AppSpacing.sm),
                        SizedBox(
                          width: 60,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: _RainChance(days[i].precipProbability),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: scheme.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: scheme.outlineVariant),
                          ),
                          child: Text(
                            '${_deg(days[i].min)} / ${_deg(days[i].max)}',
                            style: text.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (hidden > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              icon: AnimatedRotation(
                turns: _expanded ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 240),
                child: const Icon(Icons.expand_more_rounded),
              ),
              label: Text(_expanded ? 'Daha az göster' : 'Tüm haftayı göster ($hidden gün daha)'),
            ),
          ),
      ],
    );
  }
}
