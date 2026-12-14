import 'package:flutter/services.dart';

/// Türkiye cep telefonu numarası yardımcıları.
/// Saklanan biçim: yalnızca 10 rakam, başında 0 olmadan (ör. 5321234567).
class TrPhone {
  /// Girilen metinden 10 haneli numarayı çıkarır. Başta +90, 90 ya da 0 olabilir.
  static String digits(String input) {
    var d = input.replaceAll(RegExp(r'\D'), '');
    if (d.startsWith('90') && d.length > 10) d = d.substring(2);
    if (d.startsWith('0')) d = d.substring(1);
    return d;
  }

  /// Geçerliyse null, değilse kullanıcıya gösterilecek Türkçe hata.
  static String? validate(String input) {
    final d = digits(input);
    if (d.isEmpty) return 'Telefon numaranızı yazın.';
    if (!d.startsWith('5')) return 'Cep telefonu numarası 05 ile başlamalı.';
    if (d.length != 10) return 'Numara 11 haneli olmalı (ör. 0532 123 45 67).';
    return null;
  }

  /// 5321234567 → "0532 123 45 67". Eksik numarayı da yazıldığı kadar biçimlendirir.
  static String format(String input) {
    final d = digits(input);
    if (d.isEmpty) return '';
    final b = StringBuffer('0');
    for (var i = 0; i < d.length && i < 10; i++) {
      if (i == 3 || i == 6 || i == 8) b.write(' ');
      b.write(d[i]);
    }
    return b.toString();
  }
}

/// Yazarken numarayı "0532 123 45 67" biçimine sokar.
class TrPhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final formatted = TrPhone.format(newValue.text);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
