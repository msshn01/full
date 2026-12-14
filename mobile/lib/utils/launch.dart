import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Telefon uygulamasında numarayı açar (arama kullanıcı onayıyla yapılır).
Future<void> callNumber(BuildContext context, String number) =>
    _open(context, Uri(scheme: 'tel', path: number.replaceAll(' ', '')), 'Arama açılamadı.');

/// Web sayfasını tarayıcıda açar.
Future<void> openWeb(BuildContext context, String url) =>
    _open(context, Uri.parse(url), 'Sayfa açılamadı.');

/// Konumu harita uygulamasında açar.
Future<void> openMap(BuildContext context, double lat, double lng, String label) => _open(
      context,
      Uri.parse('geo:$lat,$lng?q=$lat,$lng(${Uri.encodeComponent(label)})'),
      'Harita açılamadı.',
      fallback: Uri.parse('https://www.openstreetmap.org/?mlat=$lat&mlon=$lng#map=17/$lat/$lng'),
    );

Future<void> _open(BuildContext context, Uri uri, String error, {Uri? fallback}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    var ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && fallback != null) ok = await launchUrl(fallback, mode: LaunchMode.externalApplication);
    if (!ok) messenger?.showSnackBar(SnackBar(content: Text(error)));
  } catch (_) {
    messenger?.showSnackBar(SnackBar(content: Text(error)));
  }
}
