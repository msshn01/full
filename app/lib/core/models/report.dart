/// `reports` tablosunun uygulamadaki karşılığı. İhbar (İzzet), acil durum (Musa) ve panel (Temel) ortak kullanır.
class Report {
  const Report({
    this.id,
    required this.type,
    required this.category,
    this.description,
    this.photoUrl,
    required this.lat,
    required this.lng,
    this.neighborhood,
    this.urgency = 3,
    this.department,
    this.status = 'RECEIVED',
    this.supportCount = 0,
    this.confidence,
    this.classificationSource,
    this.createdAt,
  });

  final int? id;
  final String type;
  final String category;
  final String? description;
  final String? photoUrl;
  final double lat;
  final double lng;
  final String? neighborhood;
  final int urgency;
  final String? department;
  final String status;
  final int supportCount;
  final double? confidence;
  final String? classificationSource;
  final DateTime? createdAt;

  factory Report.fromJson(Map<String, dynamic> j) => Report(
        id: (j['id'] as num?)?.toInt(),
        type: j['type'] as String,
        category: j['category'] as String,
        description: j['description'] as String?,
        photoUrl: j['photoUrl'] as String?,
        lat: (j['lat'] as num).toDouble(),
        lng: (j['lng'] as num).toDouble(),
        neighborhood: j['neighborhood'] as String?,
        urgency: (j['urgency'] as num?)?.toInt() ?? 3,
        department: j['department'] as String?,
        status: j['status'] as String? ?? 'RECEIVED',
        supportCount: (j['supportCount'] as num?)?.toInt() ?? 0,
        confidence: (j['confidence'] as num?)?.toDouble(),
        classificationSource: j['classificationSource'] as String?,
        createdAt: j['createdAt'] != null ? DateTime.tryParse(j['createdAt'] as String) : null,
      );

  /// POST /api/reports `data` alanı için.
  Map<String, dynamic> toCreateJson() => {
        'type': type,
        'category': category,
        if (description != null) 'description': description,
        'lat': lat,
        'lng': lng,
        if (neighborhood != null) 'neighborhood': neighborhood,
        'urgency': urgency,
        if (department != null) 'department': department,
        if (confidence != null) 'confidence': confidence,
        if (classificationSource != null) 'classificationSource': classificationSource,
      };
}
