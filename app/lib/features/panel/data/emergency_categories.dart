/// Acil durum akışına özel sınıflar. Günlük ihbar kategorilerinden bağımsızdır.
class EmergencyCategories {
  EmergencyCategories._();

  static const labels = {
    'RESCUE': 'Kurtarma',
    'HEALTH': 'Sağlık',
    'HAZARD': 'Yangın / Gaz / Çökme tehlikesi',
    'FOOD_WATER': 'Su / Gıda',
    'SHELTER': 'Barınma',
    'OTHER_HELP': 'Diğer yardım',
  };

  static const needLabels = {
    'ENKAZ': 'Enkaz', 'MAHSUR': 'Mahsur', 'YARALI': 'Yaralı',
    'YANIMDA_YARALI': 'Yanımda yaralı var', 'ILAC': 'İlaç', 'ILAC_SAGLIK': 'İlaç / Sağlık',
    'YANGIN': 'Yangın', 'GAZ': 'Gaz tehlikesi', 'GAZ_KACAGI': 'Gaz kaçağı', 'COKME': 'Çökme tehlikesi',
    'SU': 'Su', 'GIDA': 'Gıda', 'SU_GIDA': 'Su / Gıda', 'BARINMA': 'Barınma',
    'BEBEK': 'Bebek için yardım', 'ENGELLI': 'Engelli için yardım',
    'COCUK': 'Çocuk için yardım', 'YASLI': 'Yaşlı için yardım',
  };

  static String label(String code) => labels[code] ?? code;
  static String needLabel(String code) => needLabels[code] ?? code;
}
