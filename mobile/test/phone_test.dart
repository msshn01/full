import 'package:flutter_test/flutter_test.dart';
import 'package:sehir_asistan/app/app_state.dart';
import 'package:sehir_asistan/utils/phone.dart';

void main() {
  test('Telefon: farklı yazımlar aynı 10 haneye iner', () {
    for (final v in ['05321234567', '5321234567', '+90 532 123 45 67', '0532 123 45 67']) {
      expect(TrPhone.digits(v), '5321234567', reason: v);
      expect(TrPhone.validate(v), isNull, reason: v);
    }
  });

  test('Telefon: hatalı numaralar Türkçe hata verir', () {
    expect(TrPhone.validate(''), isNotNull);
    expect(TrPhone.validate('0212 123 45 67'), contains('05'));
    expect(TrPhone.validate('0532 123'), contains('11 haneli'));
  });

  test('Telefon: yazarken biçimlenir', () {
    expect(TrPhone.format('5321234567'), '0532 123 45 67');
    expect(TrPhone.format('0532'), '0532');
    expect(TrPhone.format('053212'), '0532 12');
  });

  test('Profil: ilk ad', () {
    expect(const UserProfile(name: '  Ayşe  Nur Yılmaz', phone: '5321234567').firstName, 'Ayşe');
  });
}
