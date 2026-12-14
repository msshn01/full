/// Sabit kategori listesi. Flutter, Spring ve Python AYNI değerleri kullanır (bkz. CLAUDE.md).
/// Değiştirmeden önce ekibe haber ver.
class ReportCategories {
  ReportCategories._();

  /// Normal mod: değer → ekranda görünen ad
  static const Map<String, String> normal = {
    'ALTYAPI_YOL': 'Yol / Altyapı',
    'AYDINLATMA': 'Aydınlatma',
    'SU_KANALIZASYON': 'Su / Kanalizasyon',
    'COP_CEVRE': 'Çöp / Çevre',
    'TRAFIK': 'Trafik',
    'PARK_BAHCE': 'Park / Bahçe',
    'GURULTU': 'Gürültü',
    'GUVENLIK': 'Güvenlik',
    'CEVRE_DUZENI': 'Çevre Düzeni / Kaldırım İşgali',
    'KAR_BUZLANMA': 'Kar / Buzlanma',
    'SOSYAL_YARDIM': 'Sosyal Yardım',
    'DIGER': 'Diğer',
  };

  /// Kriz modu
  static const Map<String, String> crisis = {
    'ENKAZ': 'Enkaz',
    'YARALI': 'Yaralı',
    'SU_GIDA': 'Su / Gıda',
    'BARINMA': 'Barınma',
    'ILAC_SAGLIK': 'İlaç / Sağlık',
    'YANGIN': 'Yangın',
    'GAZ_KACAGI': 'Gaz Kaçağı',
  };

  static String label(String value) => normal[value] ?? crisis[value] ?? value;
}

/// reports.type
class ReportTypes {
  ReportTypes._();

  static const ihbar = 'IHBAR';
  static const ariza = 'ARIZA';
  static const yardim = 'YARDIM';
  static const acil = 'ACIL';
}

/// reports.status
class ReportStatuses {
  ReportStatuses._();

  static const received = 'RECEIVED';
  static const inProgress = 'IN_PROGRESS';
  static const resolved = 'RESOLVED';

  static const labels = {received: 'Alındı', inProgress: 'İşlemde', resolved: 'Çözüldü'};
}
