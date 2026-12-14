enum CityMode {
  normal,
  crisis;

  static CityMode fromApi(String? value) => value == 'CRISIS' ? CityMode.crisis : CityMode.normal;

  String get api => this == CityMode.crisis ? 'CRISIS' : 'NORMAL';
}

/// GET /api/city-mode cevabı.
class CityState {
  const CityState({required this.mode, this.message, this.updatedAt});

  final CityMode mode;
  final String? message;
  final DateTime? updatedAt;

  bool get isCrisis => mode == CityMode.crisis;

  factory CityState.fromJson(Map<String, dynamic> json) => CityState(
        mode: CityMode.fromApi(json['mode'] as String?),
        message: json['message'] as String?,
        updatedAt: json['updatedAt'] != null ? DateTime.tryParse(json['updatedAt'] as String) : null,
      );

  static const initial = CityState(mode: CityMode.normal);
}
