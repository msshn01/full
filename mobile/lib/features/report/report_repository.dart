import '../../core/location/location_service.dart';
import '../../core/server/api_client.dart';
import 'report_models.dart';

/// İhbarın nereye gönderildiğini soyutlar. Form yalnızca bu arayüzü bilir;
/// testlerde sahte bir uygulaması verilir.
abstract interface class ReportRepository {
  /// İhbarı gönderir. Sunucuya ulaşılamazsa [ApiException] fırlatır
  /// (form, kullanıcının yazdıklarını silmeden hata gösterir).
  Future<ReportReceipt> submit(ReportDraft draft, {GeoPoint? at});
}

/// Spring sunucusu: `POST /api/reports` (multipart: `data` JSON + isteğe bağlı `photo`).
/// Cihaz kimliği `X-Device-Id` başlığıyla gider ("Bildirimlerim" listesi bununla bulunur).
class ServerReportRepository implements ReportRepository {
  const ServerReportRepository(this.api);

  final ApiClient api;

  @override
  Future<ReportReceipt> submit(ReportDraft draft, {GeoPoint? at}) async {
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
      timeout: const Duration(seconds: 15),
    );
    return ReportReceipt.fromJson(json);
  }
}
