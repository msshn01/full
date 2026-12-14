import 'package:flutter/material.dart';

import '../../../core/api_client.dart';

/// Duyuru önemi. Uyarı ve acil duyurular tüm cihazlara bildirim olarak da gider.
enum AnnouncementLevel {
  info('INFO', 'Bilgi', Icons.info_outline, Colors.blue),
  warning('WARNING', 'Uyarı', Icons.warning_amber, Colors.orange),
  emergency('EMERGENCY', 'Acil', Icons.crisis_alert, Colors.red);

  const AnnouncementLevel(this.value, this.label, this.icon, this.color);

  final String value;
  final String label;
  final IconData icon;
  final Color color;

  static AnnouncementLevel parse(String? value) =>
      values.firstWhere((l) => l.value == value, orElse: () => AnnouncementLevel.info);
}

/// `GET /api/announcements` öğesi.
class Announcement {
  const Announcement({
    required this.id,
    required this.title,
    required this.body,
    required this.level,
    this.createdAt,
  });

  final int id;
  final String title;
  final String body;
  final AnnouncementLevel level;
  final DateTime? createdAt;

  factory Announcement.fromJson(Map<String, dynamic> json) => Announcement(
        id: (json['id'] as num?)?.toInt() ?? 0,
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        level: AnnouncementLevel.parse(json['level'] as String?),
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal(),
      );
}

/// Duyuru uçları. Listeleme herkese açık; yayınlama panel anahtarı (`X-Admin-Key`) ister.
class AnnouncementApi {
  AnnouncementApi({ApiClient? client}) : _client = client ?? ApiClient.admin;

  final ApiClient _client;

  Future<List<Announcement>> latest({int limit = 20}) async {
    final list = await _client.get('/api/announcements', query: {'limit': limit}) as List<dynamic>;
    return list.map((e) => Announcement.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Announcement> publish(String title, String body, AnnouncementLevel level) async {
    final json = await _client.post('/api/announcements', {
      'title': title,
      'body': body,
      'level': level.value,
    });
    return Announcement.fromJson(json as Map<String, dynamic>);
  }
}
