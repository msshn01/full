import 'dart:typed_data';

import 'image_picker_stub.dart' if (dart.library.html) 'image_picker_web.dart' as impl;

/// Seçilen fotoğraf.
class PickedImage {
  const PickedImage(this.bytes, this.name);

  final Uint8List bytes;
  final String name;
}

/// Tarayıcının dosya seçme penceresini açar. Panel yalnızca web'de çalışır; diğer platformlarda null döner.
/// Kullanıcı vazgeçerse dönen Future tamamlanmayabilir; bu yüzden seçim sırasında ekranı kilitleme.
Future<PickedImage?> pickImage() => impl.pickImage();
