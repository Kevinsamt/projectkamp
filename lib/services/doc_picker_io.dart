import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:sambung_app/services/doc_picker.dart';

/// Di Android/iOS/desktop tanpa package file-picker tambahan, berkas foto/scan
/// dipilih dari galeri dan otomatis diperkecil; dokumen PDF bisa ditautkan
/// lewat URL (mis. Google Drive) atau diunggah lewat versi Web.
Future<PickedDocumentFile?> pickDocumentFile() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1280,
    maxHeight: 1280,
    imageQuality: 78,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  if (bytes.length > maxDocumentFileBytes) {
    throw const FormatException('Ukuran berkas maksimal 1,5 MB.');
  }
  final name = file.name.isEmpty ? 'dokumen.jpg' : file.name;
  final lower = name.toLowerCase();
  final mime = lower.endsWith('.png') ? 'image/png' : 'image/jpeg';
  return PickedDocumentFile(name: name, mimeType: mime, bytes: bytes);
}

Future<bool> openDocumentBytes({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async => false;
