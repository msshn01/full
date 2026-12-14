import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

import 'cache.dart';
import 'http_json.dart';

/// Erzincan haberleri. Kaynak: Google Haberler RSS (anahtarsız).
/// Yalnızca başlık, kaynak ve link gösterilir; haberin kendisi tarayıcıda açılır.
class NewsItem {
  NewsItem({required this.title, required this.source, required this.link, required this.published});

  final String title;
  final String source;
  final String link;
  final DateTime published;

  Map<String, dynamic> toJson() => {
        'baslik': title,
        'kaynak': source,
        'link': link,
        'zaman': published.toIso8601String(),
      };
}

class NewsData {
  NewsData({required this.items, required this.updatedAt, this.isSample = false});

  final List<NewsItem> items;
  final DateTime updatedAt;
  final bool isSample;

  Map<String, dynamic> toJson() => {
        'kaynak': 'Google Haberler',
        'ornekVeri': isSample,
        'haberler': items.map((n) => n.toJson()).toList(),
      };
}

final _cache = TimedCache<NewsData>(const Duration(minutes: 20));

/// Asistan aracı: `getNews`. Önbellekli (20 dk).
Future<NewsData> getNews({bool forceRefresh = false, int limit = 6}) {
  return _cache.get(() => _fetch(limit), forceRefresh: forceRefresh);
}

Future<NewsData> _fetch(int limit) async {
  final uri = Uri.https('news.google.com', '/rss/search', {
    'q': 'Erzincan',
    'hl': 'tr',
    'gl': 'TR',
    'ceid': 'TR:tr',
  });
  try {
    final body = await getText(uri);
    final items = parseRss(body)..sort((a, b) => b.published.compareTo(a.published));
    if (items.isEmpty) throw Exception('boş RSS');
    return NewsData(items: items.take(limit).toList(), updatedAt: DateTime.now());
  } catch (e) {
    debugPrint('getNews: ağ hatası, örnek veri kullanılıyor ($e)');
    return sampleNews();
  }
}

/// RSS 2.0 → haber listesi. Google başlığın sonuna " - Kaynak" ekler, onu ayırırız.
@visibleForTesting
List<NewsItem> parseRss(String xml) {
  final doc = XmlDocument.parse(xml);
  final out = <NewsItem>[];
  for (final item in doc.findAllElements('item')) {
    final rawTitle = item.getElement('title')?.innerText.trim() ?? '';
    final link = item.getElement('link')?.innerText.trim() ?? '';
    final date = _parseRfc822(item.getElement('pubDate')?.innerText.trim() ?? '');
    var source = item.getElement('source')?.innerText.trim() ?? '';
    var title = rawTitle;
    final dash = rawTitle.lastIndexOf(' - ');
    if (dash > 0) {
      if (source.isEmpty) source = rawTitle.substring(dash + 3);
      title = rawTitle.substring(0, dash);
    }
    if (title.isEmpty || link.isEmpty || date == null) continue;
    out.add(NewsItem(title: title, source: source, link: link, published: date));
  }
  return out;
}

const _months = {
  'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
  'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
};

/// "Mon, 14 Dec 2026 04:06:00 GMT" → yerel saat. (dart:io HttpDate web'de yok.)
DateTime? _parseRfc822(String s) {
  final p = s.split(RegExp(r'\s+'));
  if (p.length < 5) return null;
  final day = int.tryParse(p[1]);
  final month = _months[p[2]];
  final year = int.tryParse(p[3]);
  final hms = p[4].split(':').map(int.tryParse).toList();
  if (day == null || month == null || year == null || hms.length < 2 || hms.contains(null)) return null;
  return DateTime.utc(year, month, day, hms[0]!, hms[1]!, hms.length > 2 ? hms[2]! : 0).toLocal();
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
