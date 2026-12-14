import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'mesh/mesh_controller.dart';
import 'mesh/mesh_models.dart';
import 'mesh/mesh_protocol.dart';

/// Acil ekranlarının ortak parçaları.

/// Sonuç metnini SnackBar'da gösterir (null = başarı, [ok] metni gösterilir).
void showMeshResult(BuildContext context, String? error, {String? ok}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  if (error == null && ok == null) return;
  m.showSnackBar(
    SnackBar(
      content: Text(error ?? ok!),
      backgroundColor: error == null ? AppColors.success : AppColors.danger,
    ),
  );
}

/// Durum etiketi: renk + metin (§8).
class MeshStatusPill extends StatelessWidget {
  const MeshStatusPill(this.status, {super.key});
  final MeshStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: status.color.withValues(alpha: 0.35)),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: status.color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

/// Mesaj tik işaretleri (§6.3).
class MsgTicks extends StatelessWidget {
  const MsgTicks(this.state, {super.key, this.color});
  final MsgState state;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final base = color ?? Colors.white70;
    return switch (state) {
      MsgState.pending => Icon(Icons.schedule_rounded, size: 15, color: base),
      MsgState.sent => Icon(Icons.done_rounded, size: 16, color: base),
      MsgState.stored => Icon(Icons.done_all_rounded, size: 16, color: base),
      MsgState.delivered => const Icon(
        Icons.done_all_rounded,
        size: 16,
        color: Color(0xFF7FD3FF),
      ),
      MsgState.timeout || MsgState.failed => const Icon(
        Icons.error_rounded,
        size: 16,
        color: Color(0xFFFFC4C4),
      ),
    };
  }
}

String msgStateLabel(ChatMessage m) => switch (m.state) {
  MsgState.pending => 'Gönderiliyor',
  MsgState.sent => 'Ağa çıktı',
  MsgState.stored => 'Alıcının kartında, bağlanınca iletilecek',
  MsgState.delivered =>
    m.hops != null && m.hops! > 0
        ? '${m.hops} kart üzerinden ulaştı'
        : 'Ulaştı',
  MsgState.timeout => 'Ulaşılamadı',
  MsgState.failed => 'Gönderilemedi',
};

/// Bağlantı özeti: "Bağlı: TOPLANMA-B (toplanma alanı) · ACİL MOD · 2 kayıt".
String connectionSummary(MeshController m) {
  switch (m.state) {
    case MeshConnState.preparing:
      return 'Bluetooth hazırlanıyor…';
    case MeshConnState.scanning:
      return 'Yakındaki kartlar aranıyor…';
    case MeshConnState.connecting:
      return 'Karta bağlanılıyor…';
    case MeshConnState.reconnecting:
      return 'Bağlantı koptu, yeniden bağlanılıyor…';
    case MeshConnState.failed:
      return m.error ?? 'Bağlanılamadı';
    case MeshConnState.idle:
      return 'Karta bağlı değil';
    case MeshConnState.connected:
      final info = m.info;
      final name = info?.name ?? m.card?.name ?? 'Kart';
      final role = info?.role?.label ?? m.card?.role?.label;
      final parts = <String>[
        'Bağlı: $name${role == null ? '' : ' (${role.toLowerCase()})'}',
        m.networkAcil ? 'ACİL MOD' : 'Normal mod',
        if (info != null) '${info.records} kayıt',
      ];
      return parts.join(' · ');
  }
}

/// İki nokta arası mesafe (metre) ve yön (derece, kuzey = 0).
({double meters, double bearing}) distanceAndBearing(
  double lat1,
  double lng1,
  double lat2,
  double lng2,
) {
  const r = 6371000.0;
  final p1 = lat1 * math.pi / 180, p2 = lat2 * math.pi / 180;
  final dp = (lat2 - lat1) * math.pi / 180, dl = (lng2 - lng1) * math.pi / 180;
  final a =
      math.sin(dp / 2) * math.sin(dp / 2) +
      math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
  final d = 2 * r * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  final y = math.sin(dl) * math.cos(p2);
  final x =
      math.cos(p1) * math.sin(p2) - math.sin(p1) * math.cos(p2) * math.cos(dl);
  final b = (math.atan2(y, x) * 180 / math.pi + 360) % 360;
  return (meters: d, bearing: b);
}

String formatDistance(double m) => m < 1000
    ? '${m.round()} m'
    : '${(m / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';

String bearingLabel(double b) {
  const names = ['K', 'KD', 'D', 'GD', 'G', 'GB', 'B', 'KB'];
  return names[((b + 22.5) % 360 ~/ 45)];
}

String minutesAgoLabel(int m) => m <= 0
    ? 'az önce'
    : m < 60
    ? '$m dk önce'
    : '${m ~/ 60} sa önce';
