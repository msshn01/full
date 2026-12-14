/// Türkçe tarih/saat yardımcıları (intl paketi olmadan).
class TrFormat {
  TrFormat._();

  static const months = [
    'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
    'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
  ];
  static const weekdays = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
  static const weekdaysShort = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  /// "14 Aralık Pazartesi"
  static String longDate(DateTime d) => '${d.day} ${months[d.month - 1]} ${weekdays[d.weekday - 1]}';

  /// "14 Ara"
  static String shortDate(DateTime d) => '${d.day} ${months[d.month - 1].substring(0, 3)}';

  /// "09:05"
  static String time(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

  /// Bugün/Yarın ya da tam gün adı (kısaltma yok: yaşlı kullanıcılar için daha net).
  static String dayLabel(DateTime d, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = day.difference(today).inDays;
    if (diff == 0) return 'Bugün';
    if (diff == 1) return 'Yarın';
    return weekdays[d.weekday - 1];
  }

  /// "5 dk önce", "2 sa önce", "3 gün önce"
  static String ago(DateTime d, {DateTime? now}) {
    final diff = (now ?? DateTime.now()).difference(d);
    if (diff.inMinutes < 1) return 'az önce';
    if (diff.inMinutes < 60) return '${diff.inMinutes} dk önce';
    if (diff.inHours < 24) return '${diff.inHours} sa önce';
    return '${diff.inDays} gün önce';
  }

  static String greeting(DateTime d) {
    final h = d.hour;
    if (h >= 5 && h < 11) return 'Günaydın';
    if (h >= 11 && h < 17) return 'İyi günler';
    if (h >= 17 && h < 22) return 'İyi akşamlar';
    return 'İyi geceler';
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}
