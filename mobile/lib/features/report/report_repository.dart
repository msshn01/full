import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../../core/location/location_service.dart';
import '../../core/server/api_client.dart';
import 'report_models.dart';

/// İhbarın nereye gönderildiğini soyutlar. Form yalnızca bu arayüzü bilir;
/// testlerde sahte bir uygulaması verilir.
abstract interface class ReportRepository {
  /// İhbarı gönderir. Sunucuya ulaşılamazsa [ApiException] fırlatır
  /// (form, kullanıcının yazdıklarını silmeden hata gösterir).
  Future<ReportReceipt> submit(ReportDraft draft, {GeoPoint? at});

  /// Göndermeden önce triyaj tahmini. Ulaşılamazsa null (form yine çalışır).
  Future<ReportPrediction?> classify(String text, {GeoPoint? at});

  /// Bu cihazın ihbarları, yeniden eskiye. Ulaşılamazsa [ApiException].
  Future<List<MyReport>> mine();

  /// Yakındaki (100 m) aynı kategorideki ihbarlar, en yakın önce.
  /// Hata olursa boş liste: form asla bozulmaz.
  Future<List<MyReport>> nearby(ReportCategory category, GeoPoint at);

  /// "Ben de yaşıyorum" desteği. Güncel ihbarı döner; hata olursa [ApiException].
  Future<MyReport?> support(String id);
}

/// Spring sunucusu: `POST /api/reports` (multipart: `data` JSON + isteğe bağlı `photo`).
/// Cihaz kimliği `X-Device-Id` başlığıyla gider ("Bildirimlerim" listesi bununla bulunur).
class ServerReportRepository implements ReportRepository {
  const ServerReportRepository(this.api);

  final ApiClient api;

  @override
  Future<ReportReceipt> submit(ReportDraft draft, {GeoPoint? at}) async {
    final photo = draft.photo;
    final json = await api.postMultipart(
      '/api/reports',
      jsonParts: {
        'data': {
          'type': draft.type.code,
          if (draft.category != null) 'category': draft.category!.code,
          'description': draft.description.trim(),
          if (at != null) 'lat': at.lat,
          if (at != null) 'lng': at.lng,
        },
      },
      files: [
        if (photo != null)
          http.MultipartFile.fromBytes(
            'photo',
            photo,
            filename: 'ihbar.jpg',
            contentType: MediaType('image', 'jpeg'),
          ),
      ],
      timeout: const Duration(seconds: 25),
    );
    return ReportReceipt.fromJson(json);
  }

  @override
  Future<ReportPrediction?> classify(String text, {GeoPoint? at}) async {
    try {
      final json = await api.post('/api/reports/classify', {
        'text': text.trim(),
        if (at != null) 'lat': at.lat,
        if (at != null) 'lng': at.lng,
      }, timeout: const Duration(seconds: 8));
      return ReportPrediction.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<MyReport>> mine() async {
    final json = await api.get(
      '/api/reports?mine=true&limit=50',
      timeout: const Duration(seconds: 10),
    );
    if (json is! List) return const [];
    return [for (final item in json) ?MyReport.fromJson(item)];
  }

  @override
  Future<List<MyReport>> nearby(ReportCategory category, GeoPoint at) async {
    try {
      final json = await api.get(
        '/api/reports?near=${at.lat},${at.lng}&radius=100'
        '&category=${category.code}',
        timeout: const Duration(seconds: 5),
      );
      if (json is! List) return const [];
      return [for (final item in json) ?MyReport.fromJson(item)];
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<MyReport?> support(String id) async {
    final json = await api.post(
      '/api/reports/${Uri.encodeComponent(id)}/support',
      const <String, Object>{},
      timeout: const Duration(seconds: 10),
    );
    return MyReport.fromJson(json);
  }
}
