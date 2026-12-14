import 'dart:math';

import '../../../core/models/report.dart';
import 'panel_models.dart';

/// Sunucuda ilgili uç henüz yoksa ya da sunucu kapalıysa panelin gösterdiği ÖRNEK veri.
/// Panelde bu durumda "Örnek veri" etiketi görünür. Koordinatlar Erzincan merkez çevresindedir.
class DemoData {
  DemoData._();

  static const center = (39.7500, 39.4920);

  static const neighborhoods = [
    'Fatih',
    'Kızılay',
    'Cumhuriyet',
    'Bahçelievler',
    'Yunus Emre',
    'Atatürk',
    'İnönü',
    'Halitpaşa',
    'Ergenekon',
    'Akşemsettin',
  ];

  static final List<(String type, String category, String text, int urgency, String dept)> _templates = [
    ('ARIZA', 'AYDINLATMA', 'Sokak lambası üç gündür yanmıyor, akşamları cadde çok karanlık.', 2, 'Elektrik İşleri'),
    ('IHBAR', 'ALTYAPI_YOL', 'Ana caddede derin bir çukur oluştu, araçlar zarar görüyor.', 3, 'Fen İşleri'),
    ('IHBAR', 'KAR_BUZLANMA', 'Okul önündeki yokuş buz tuttu, öğrenciler düşüyor.', 4, 'Fen İşleri'),
    ('IHBAR', 'COP_CEVRE', 'Konteynerler iki gündür boşaltılmadı, koku yayılıyor.', 2, 'Temizlik İşleri'),
    ('ARIZA', 'SU_KANALIZASYON', 'Su borusu patlamış, yola su akıyor ve donmaya başladı.', 4, 'Su ve Kanalizasyon'),
    ('YARDIM', 'SOSYAL_YARDIM', 'Yaşlı komşumuz karda markete gidemiyor, yardım lazım.', 3, 'Sosyal Yardım İşleri'),
    ('IHBAR', 'TRAFIK', 'Kavşaktaki trafik ışığı sürekli kırmızı yanıyor.', 3, 'Ulaşım Hizmetleri'),
    ('IHBAR', 'PARK_BAHCE', 'Parktaki salıncak zinciri kopmuş, çocuklar için tehlikeli.', 3, 'Park ve Bahçeler'),
    ('IHBAR', 'GURULTU', 'Gece yarısı inşaat çalışması yapılıyor.', 1, 'Zabıta'),
    ('ARIZA', 'SU_KANALIZASYON', 'Kanalizasyon taştı, bodrum katlara su giriyor.', 5, 'Su ve Kanalizasyon'),
    ('IHBAR', 'GUVENLIK', 'Başıboş köpek sürüsü okul çıkışında çocukları kovalıyor.', 4, 'Veteriner İşleri'),
    ('IHBAR', 'KAR_BUZLANMA', 'Ara sokak hiç kürenmedi, ambulans giremiyor.', 5, 'Fen İşleri'),
    ('ARIZA', 'AYDINLATMA', 'Yaya geçidinin aydınlatması çalışmıyor.', 3, 'Elektrik İşleri'),
    ('IHBAR', 'ALTYAPI_YOL', 'Kaldırım taşları sökülmüş, yaşlılar yürümekte zorlanıyor.', 2, 'Fen İşleri'),
    ('IHBAR', 'COP_CEVRE', 'Dere kenarına moloz dökülmüş.', 2, 'Çevre Koruma'),
    ('YARDIM', 'SOSYAL_YARDIM', 'Engelli vatandaşın kömür ihtiyacı var, evde ısınma yok.', 4, 'Sosyal Yardım İşleri'),
    ('IHBAR', 'DIGER', 'Otobüs durağının camı kırılmış.', 1, 'Ulaşım Hizmetleri'),
    ('IHBAR', 'TRAFIK', 'Okul önüne hız kesici talep ediyoruz, araçlar çok hızlı.', 2, 'Ulaşım Hizmetleri'),
    ('ARIZA', 'SU_KANALIZASYON', 'Mahallede 10 saattir su yok, duyuru da yapılmadı.', 3, 'Su ve Kanalizasyon'),
    ('IHBAR', 'KAR_BUZLANMA', 'Çatıdan sarkan buz sarkıtları yayaların üstüne düşebilir.', 4, 'İtfaiye'),
    ('IHBAR', 'PARK_BAHCE', 'Ağaç dalı elektrik teline yaslanmış, kıvılcım çıkıyor.', 5, 'Elektrik İşleri'),
    ('IHBAR', 'COP_CEVRE', 'Pazar yerinden sonra çöpler toplanmadı.', 1, 'Temizlik İşleri'),
    ('ARIZA', 'ALTYAPI_YOL', 'Rögar kapağı yerinden oynamış, açık duruyor.', 4, 'Fen İşleri'),
    ('IHBAR', 'GURULTU', 'Eğlence mekanından sabaha kadar yüksek ses geliyor.', 2, 'Zabıta'),
  ];

  static List<Report> reports({DateTime? now}) {
    final rnd = Random(26);
    final t = now ?? DateTime.now();
    final out = <Report>[];
    for (var i = 0; i < _templates.length; i++) {
      final (type, category, text, urgency, dept) = _templates[i];
      final minutesAgo = (i * i * 7 + rnd.nextInt(40)) % 4300 + 3;
      final status = switch (i % 7) {
        0 || 3 => 'IN_PROGRESS',
        5 => 'RESOLVED',
        _ => 'RECEIVED',
      };
      final source = switch (i % 5) { 0 || 1 || 2 => 'MODEL', 3 => 'LLM', _ => 'RULES' };
      out.add(Report(
        id: 1040 - i,
        type: type,
        category: category,
        description: text,
        lat: center.$1 + (rnd.nextDouble() - 0.5) * 0.028,
        lng: center.$2 + (rnd.nextDouble() - 0.5) * 0.042,
        neighborhood: neighborhoods[(i * 3 + 1) % neighborhoods.length],
        urgency: urgency,
        department: dept,
        status: status,
        supportCount: rnd.nextInt(urgency * 4 + 1),
        confidence: source == 'MODEL' ? 0.62 + rnd.nextDouble() * 0.35 : (source == 'LLM' ? 0.8 : null),
        classificationSource: source,
        createdAt: t.subtract(Duration(minutes: minutesAgo)),
      ));
    }
    return out;
  }

  static List<AssemblyPoint> assemblyPoints() => const [
        AssemblyPoint(
            name: 'ÖRNEK Toplanma Alanı 1', neighborhood: 'Merkez', lat: 39.7500, lng: 39.4900, capacity: 2000),
        AssemblyPoint(
            name: 'ÖRNEK Toplanma Alanı 2', neighborhood: 'Merkez', lat: 39.7465, lng: 39.5010, capacity: 1500),
        AssemblyPoint(
            name: 'ÖRNEK Toplanma Alanı 3', neighborhood: 'Merkez', lat: 39.7550, lng: 39.4800, capacity: 1000),
        AssemblyPoint(
            name: 'ÖRNEK Toplanma Alanı 4', neighborhood: 'Merkez', lat: 39.7420, lng: 39.4850, capacity: 1200),
        AssemblyPoint(
            name: 'ÖRNEK Toplanma Alanı 5', neighborhood: 'Merkez', lat: 39.7580, lng: 39.5050, capacity: 800),
      ];

  static SafetySummary safety({DateTime? now}) {
    final rnd = Random(39);
    final t = now ?? DateTime.now();
    const needKeys = ['ENKAZ', 'YARALI', 'SU_GIDA', 'BARINMA', 'ILAC_SAGLIK'];
    final points = <HelpPoint>[];
    for (var i = 0; i < 38; i++) {
      final needs = <String>{needKeys[rnd.nextInt(needKeys.length)]};
      if (rnd.nextBool()) needs.add(needKeys[rnd.nextInt(needKeys.length)]);
      points.add(HelpPoint(
        lat: center.$1 + (rnd.nextDouble() - 0.5) * 0.03,
        lng: center.$2 + (rnd.nextDouble() - 0.5) * 0.045,
        needs: needs.toList(),
        createdAt: t.subtract(Duration(minutes: rnd.nextInt(90))),
        neighborhood: neighborhoods[rnd.nextInt(neighborhoods.length)],
      ));
    }
    final needs = <String, int>{};
    for (final p in points) {
      for (final n in p.needs) {
        needs[n] = (needs[n] ?? 0) + 1;
      }
    }
    final regions = [
      for (final n in neighborhoods)
        RegionSafety(
          name: n,
          safe: 120 + rnd.nextInt(380),
          needHelp: points.where((p) => p.neighborhood == n).length,
        ),
    ]..sort((a, b) => b.needHelp.compareTo(a.needHelp));
    return SafetySummary(
      safe: regions.fold(0, (s, r) => s + r.safe),
      needHelp: points.length,
      needs: needs,
      regions: regions,
      helpPoints: points,
    );
  }
}
