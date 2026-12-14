import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

import 'cache.dart';
import 'http_json.dart';

/// Erzincan haberleri.
/// 1. kaynak: Haberler.com Erzincan RSS (fotoğraflı, anahtarsız).
/// 2. kaynak: Google Haberler RSS (fotoğrafsız). İkisi de olmazsa örnek veri.
/// Başlık, kısa özet, fotoğraf ve link gösterilir; haberin kendisi tarayıcıda açılır.
class NewsItem {
  NewsItem({
    required this.title,
    required this.source,
    required this.link,
    required this.published,
    this.imageUrl,
    this.summary,
  });

  final String title;
  final String source;
  final String link;
  final DateTime published;
  final String? imageUrl;
  final String? summary;

  Map<String, dynamic> toJson() => {
        'baslik': title,
        'kaynak': source,
        if (summary != null) 'ozet': summary,
        'link': link,
        'zaman': published.toIso8601String(),
      };
}

class NewsData {
  NewsData({required this.items, required this.updatedAt, this.isSample = false});

  final List<NewsItem> items;
  final DateTime updatedAt;
  final bool isSample;

  /// Fotoğrafı olan haberler (kayan haber şeridi için).
  List<NewsItem> get withImages => items.where((n) => n.imageUrl != null).toList();

  Map<String, dynamic> toJson() => {
        'ornekVeri': isSample,
        'haberler': items.map((n) => n.toJson()).toList(),
      };
}

final _cache = TimedCache<NewsData>(const Duration(minutes: 20));

/// Asistan aracı: `getNews`. Önbellekli (20 dk).
Future<NewsData> getNews({bool forceRefresh = false, int limit = 10}) {
  return _cache.get(() => _fetch(limit), forceRefresh: forceRefresh);
}

Future<NewsData> _fetch(int limit) async {
  final sources = <(Uri, String?)>[
    (Uri.https('rss.haberler.com', '/rss.asp', {'kategori': 'erzincan'}), 'Haberler.com'),
    (
      Uri.https('news.google.com', '/rss/search', {'q': 'Erzincan', 'hl': 'tr', 'gl': 'TR', 'ceid': 'TR:tr'}),
      null, // Google kaynağı başlığın sonunda verir
    ),
  ];
  for (final (uri, source) in sources) {
    try {
      final body = await getText(uri);
      final items = parseRss(body, source: source)..sort((a, b) => b.published.compareTo(a.published));
      if (items.isEmpty) throw Exception('boş RSS');
      return NewsData(items: items.take(limit).toList(), updatedAt: DateTime.now());
    } catch (e) {
      debugPrint('getNews: ${uri.host} alınamadı ($e)');
    }
  }
  debugPrint('getNews: örnek veri kullanılıyor');
  return sampleNews();
}

/// RSS 2.0 → haber listesi.
/// [source] verilmezse (Google) başlığın sonundaki " - Kaynak" ayrılır.
/// Fotoğraf: `enclosure` (resim türü) ya da `media:thumbnail` / resim `media:content`.
@visibleForTesting
List<NewsItem> parseRss(String xml, {String? source}) {
  final doc = XmlDocument.parse(xml);
  final out = <NewsItem>[];
  for (final item in doc.findAllElements('item')) {
    final rawTitle = item.getElement('title')?.innerText.trim() ?? '';
    final link = item.getElement('link')?.innerText.trim() ?? '';
    final date = _parseRfc822(item.getElement('pubDate')?.innerText.trim() ?? '');
    var itemSource = source ?? item.getElement('source')?.innerText.trim() ?? '';
    var title = rawTitle;
    final dash = rawTitle.lastIndexOf(' - ');
    if (source == null && dash > 0) {
      if (itemSource.isEmpty) itemSource = rawTitle.substring(dash + 3);
      title = rawTitle.substring(0, dash);
    }
    if (title.isEmpty || link.isEmpty || date == null) continue;
    out.add(NewsItem(
      title: title,
      source: itemSource,
      link: link,
      published: date,
      imageUrl: _imageOf(item),
      summary: source == null ? null : _plain(item.getElement('description')?.innerText),
    ));
  }
  return out;
}

String? _imageOf(XmlElement item) {
  bool isImage(String url, String? type) =>
      url.startsWith('https://') &&
      ((type?.startsWith('image') ?? false) || RegExp(r'\.(jpe?g|png|webp)(\?|$)', caseSensitive: false).hasMatch(url));
  for (final e in item.childElements) {
    final name = e.name.qualified;
    final url = e.getAttribute('url') ?? '';
    if (name == 'enclosure' && isImage(url, e.getAttribute('type'))) return url;
    if (name == 'media:thumbnail' && url.startsWith('https://')) return url;
    if (name == 'media:content' && isImage(url, e.getAttribute('medium') == 'image' ? 'image' : e.getAttribute('type'))) {
      return url;
    }
  }
  return null;
}

/// HTML etiketlerini atar, boşlukları sadeleştirir.
String? _plain(String? html) {
  if (html == null) return null;
  final t = html.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.isEmpty ? null : t;
}

const _months = {
  'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
  'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
};

/// "Mon, 14 Dec 2026 04:06:00 GMT" ya da "... 12:46:38 +0300" → yerel saat.
/// (dart:io HttpDate web'de yok ve saat dilimi farkını okumaz.)
DateTime? _parseRfc822(String s) {
  final p = s.split(RegExp(r'\s+'));
  if (p.length < 5) return null;
  final day = int.tryParse(p[1]);
  final month = _months[p[2]];
  final year = int.tryParse(p[3]);
  final hms = p[4].split(':').map(int.tryParse).toList();
  if (day == null || month == null || year == null || hms.length < 2 || hms.contains(null)) return null;
  final utc = DateTime.utc(year, month, day, hms[0]!, hms[1]!, hms.length > 2 ? hms[2]! : 0);
  // "+0300" gibi fark: yazılan saat o bölgenin saatidir, UTC'ye çevirmek için çıkarılır.
  final zone = p.length > 5 ? RegExp(r'^([+-])(\d{2})(\d{2})$').firstMatch(p[5]) : null;
  if (zone == null) return utc.toLocal();
  final offset = Duration(hours: int.parse(zone.group(2)!), minutes: int.parse(zone.group(3)!));
  return (zone.group(1) == '+' ? utc.subtract(offset) : utc.add(offset)).toLocal();
}

NewsData sampleNews() {
  final now = DateTime.now();
  NewsItem n(String t, String s, int minutesAgo) =>
      NewsItem(title: t, source: s, link: '', published: now.subtract(Duration(minutes: minutesAgo)));
  return NewsData(
    isSample: true,
    updatedAt: now,
    items: [
      n('Belediye ekipleri kar mücadelesi için 24 saat sahada', 'Örnek haber', 45),
      n('Şehir merkezinde yol yenileme çalışmaları sürüyor', 'Örnek haber', 180),
      n('Hafta sonu Kemaliye\'de kültür etkinlikleri düzenlenecek', 'Örnek haber', 600),
    ],
  );
}
