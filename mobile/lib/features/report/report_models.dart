import 'dart:typed_data';

// İhbar formunun veri tipleri. Kodlar (IHBAR, ALTYAPI_YOL, ...) CLAUDE.md'deki sabit listedir;
// Flutter, Spring ve Python triyaj servisi aynı değerleri kullanır.

/// İhbarın türü.
enum ReportType {
  ihbar('IHBAR', 'İhbar'),
  ariza('ARIZA', 'Arıza'),
  yardim('YARDIM', 'Yardım'),
  acil('ACIL', 'Acil durum');

  const ReportType(this.code, this.label);

  final String code;
  final String label;

  static ReportType? fromCode(Object? code) {
    final c = '${code ?? ''}'.trim().toUpperCase();
    for (final t in values) {
      if (t.code == c) return t;
    }
    return null;
  }
}

/// İhbar kategorisi. [crisis]: kriz (deprem) anına ait kategori.
class ReportCategory {
  const ReportCategory(this.code, this.label, {this.crisis = false});

  final String code;
  final String label;
  final bool crisis;

  static const normal = <ReportCategory>[
    ReportCategory('ALTYAPI_YOL', 'Yol / altyapı'),
    ReportCategory('AYDINLATMA', 'Aydınlatma'),
    ReportCategory('SU_KANALIZASYON', 'Su / kanalizasyon'),
    ReportCategory('COP_CEVRE', 'Çöp / çevre'),
    ReportCategory('TRAFIK', 'Trafik'),
    ReportCategory('PARK_BAHCE', 'Park / bahçe'),
    ReportCategory('GURULTU', 'Gürültü'),
    ReportCategory('GUVENLIK', 'Güvenlik'),
    ReportCategory('CEVRE_DUZENI', 'Kaldırım işgali'),
    ReportCategory('KAR_BUZLANMA', 'Kar / buzlanma'),
    ReportCategory('SOSYAL_YARDIM', 'Sosyal yardım'),
    ReportCategory('DIGER', 'Diğer'),
  ];

  static const crisisList = <ReportCategory>[
    ReportCategory('ENKAZ', 'Enkaz', crisis: true),
    ReportCategory('YARALI', 'Yaralı', crisis: true),
    ReportCategory('SU_GIDA', 'Su / gıda', crisis: true),
    ReportCategory('BARINMA', 'Barınma', crisis: true),
    ReportCategory('ILAC_SAGLIK', 'İlaç / sağlık', crisis: true),
    ReportCategory('YANGIN', 'Yangın', crisis: true),
    ReportCategory('GAZ_KACAGI', 'Gaz kaçağı', crisis: true),
  ];

  static const all = <ReportCategory>[...normal, ...crisisList];

  /// Kategoriden ihbar türü: kullanıcıya ayrıca "tür" sorulmaz.
  ReportType get type => switch (code) {
    _ when crisis => ReportType.acil,
    'SOSYAL_YARDIM' => ReportType.yardim,
    'AYDINLATMA' || 'SU_KANALIZASYON' || 'TRAFIK' => ReportType.ariza,
    _ => ReportType.ihbar,
  };

  @override
  bool operator ==(Object other) =>
      other is ReportCategory && other.code == code;

  @override
  int get hashCode => code.hashCode;

  static ReportCategory? fromCode(Object? code) {
    final c = '${code ?? ''}'.trim().toUpperCase();
    for (final cat in all) {
      if (cat.code == c) return cat;
    }
    return null;
  }

  /// Formda gösterilecek kategoriler: kriz modunda ya da ACİL türde kriz listesi,
  /// diğer durumlarda normal liste. Seçili kategori listede yoksa başa eklenir
  /// (asistanın doldurduğu kategori her zaman görünsün diye).
  static List<ReportCategory> visible({
    required bool crisisMode,
    required ReportType type,
    ReportCategory? selected,
  }) {
    final base = (crisisMode || type == ReportType.acil) ? crisisList : normal;
    if (selected == null || base.contains(selected)) return base;
    return [selected, ...base];
  }
}

/// Kullanıcının doldurduğu (ya da asistanın önceden doldurduğu) ihbar.
class ReportDraft {
  const ReportDraft({
    this.type = ReportType.ihbar,
    this.category,
    this.description = '',
    this.photo,
  });

  /// Asistanın `NAVIGATE REPORT_FORM` butonundaki `prefill = {type, category, description}`.
  /// Bilinmeyen kodlar yok sayılır, form yine açılır.
  factory ReportDraft.fromPrefill(Map<String, dynamic> prefill) => ReportDraft(
    type: ReportType.fromCode(prefill['type']) ?? ReportType.ihbar,
    category: ReportCategory.fromCode(prefill['category']),
    description: '${prefill['description'] ?? ''}'.trim(),
  );

  final ReportType type;
  final ReportCategory? category;
  final String description;

  /// İsteğe bağlı fotoğraf (JPEG, küçültülmüş).
  final Uint8List? photo;

  /// Gönderilebilir mi: kısa da olsa bir açıklama şart.
  bool get isValid => description.trim().length >= 5;
}

/// Sunucunun ihbarı aldığını gösteren cevap. Alanlar sunucu verirse dolar.
class ReportReceipt {
  const ReportReceipt({this.id, this.urgency, this.department});

  factory ReportReceipt.fromJson(Object? json) {
    if (json is! Map) return const ReportReceipt();
    final urgency = json['urgency'];
    return ReportReceipt(
      id: json['id']?.toString(),
      urgency: urgency is num ? urgency.toInt() : null,
      department: json['department']?.toString(),
    );
  }

  final String? id;
  final int? urgency;
  final String? department;
}

/// `POST /api/reports/classify` cevabı: gönderilmeden önce triyaj tahmini.
class ReportPrediction {
  const ReportPrediction({
    required this.category,
    this.urgency,
    this.department,
    this.confidence,
    this.source,
  });

  /// Kategori tanınmıyorsa null döner (ekranda tahmin gösterilmez).
  static ReportPrediction? fromJson(Object? json) {
    if (json is! Map) return null;
    final category = ReportCategory.fromCode(json['category']);
    if (category == null) return null;
    final urgency = json['urgency'];
    final confidence = json['confidence'];
    return ReportPrediction(
      category: category,
      urgency: urgency is num ? urgency.toInt() : null,
      department: json['department']?.toString(),
      confidence: confidence is num ? confidence.toDouble() : null,
      source: json['source']?.toString(),
    );
  }

  final ReportCategory category;
  final int? urgency;
  final String? department;
  final double? confidence;

  /// MODEL | LLM | RULES
  final String? source;

  String get sourceLabel => switch (source) {
    'MODEL' => 'kendi modelimiz',
    'LLM' => 'yapay zekâ yedeği',
    'RULES' => 'anahtar kelime kuralları',
    _ => 'otomatik',
  };
}

/// İhbarın belediyedeki durumu.
enum ReportStatus {
  received('RECEIVED', 'Alındı'),
  inProgress('IN_PROGRESS', 'İnceleniyor'),
  resolved('RESOLVED', 'Çözüldü');

  const ReportStatus(this.code, this.label);
  final String code;
  final String label;

  static ReportStatus fromCode(Object? code) => values.firstWhere(
    (s) => s.code == '${code ?? ''}'.toUpperCase(),
    orElse: () => ReportStatus.received,
  );
}

/// "Bildirimlerim" listesindeki bir ihbar (`GET /api/reports?mine=true`).
class MyReport {
  const MyReport({
    required this.id,
    required this.category,
    required this.description,
    required this.status,
    this.photoUrl,
    this.neighborhood,
    this.urgency,
    this.department,
    this.supportCount = 0,
    this.createdAt,
  });

  static MyReport? fromJson(Object? json) {
    if (json is! Map || json['id'] == null) return null;
    final urgency = json['urgency'];
    final support = json['supportCount'];
    return MyReport(
      id: json['id'].toString(),
      category: ReportCategory.fromCode(json['category']),
      description: '${json['description'] ?? ''}',
      status: ReportStatus.fromCode(json['status']),
      photoUrl: json['photoUrl']?.toString(),
      neighborhood: json['neighborhood']?.toString(),
      urgency: urgency is num ? urgency.toInt() : null,
      department: json['department']?.toString(),
      supportCount: support is num ? support.toInt() : 0,
      createdAt: DateTime.tryParse('${json['createdAt'] ?? ''}')?.toLocal(),
    );
  }

  final String id;
  final ReportCategory? category;
  final String description;
  final ReportStatus status;
  final String? photoUrl;
  final String? neighborhood;
  final int? urgency;
  final String? department;
  final int supportCount;
  final DateTime? createdAt;

  /// Sunucu açıklamayı ve fotoğrafı yalnızca ihbarın sahibine gönderir.
  bool get isMine => description.isNotEmpty || photoUrl != null;

  /// Bildiren + destekleyenler.
  int get peopleCount => supportCount + 1;
}
