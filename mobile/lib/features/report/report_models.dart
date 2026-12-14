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
