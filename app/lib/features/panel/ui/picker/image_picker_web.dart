// Panel yalnızca Flutter web'de çalışır; dosya seçimi için tarayıcının kendi penceresi kullanılır (ek paket yok).
// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:async';
import 'dart:html' as html;
import 'dart:typed_data';

import 'image_picker.dart';

Future<PickedImage?> pickImage() {
  final done = Completer<PickedImage?>();
  final input = html.FileUploadInputElement()..accept = 'image/jpeg,image/png,image/webp,image/gif';
  input.onChange.listen((_) {
    final files = input.files;
    if (files == null || files.isEmpty) {
      done.complete(null);
      return;
    }
    final file = files.first;
    final reader = html.FileReader();
    reader.onLoadEnd.listen((_) {
      final result = reader.result;
      if (result is ByteBuffer) {
        done.complete(PickedImage(result.asUint8List(), file.name));
      } else if (result is Uint8List) {
        done.complete(PickedImage(result, file.name));
      } else {
        done.complete(null);
      }
    });
    reader.onError.listen((_) => done.complete(null));
    reader.readAsArrayBuffer(file);
  });
  input.click();
  return done.future;
}
