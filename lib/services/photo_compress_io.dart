import 'dart:typed_data';

/// Di Android/iOS/desktop, `image_picker` sudah meresize & mengompres JPEG
/// secara native lewat parameter `maxWidth`/`maxHeight`/`imageQuality`.
Future<Uint8List> compressPhoto(
  Uint8List bytes, {
  required int maxDimension,
  required int quality,
}) async => bytes;
