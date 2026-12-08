import 'dart:typed_data';

import 'package:sambung_app/services/doc_picker_io.dart'
    if (dart.library.js_interop) 'package:sambung_app/services/doc_picker_web.dart'
    as impl;

/// Hasil berkas dokumen yang dipilih dari perangkat.
class PickedDocumentFile {
  const PickedDocumentFile({
    required this.name,
    required this.mimeType,
    required this.bytes,
    this.originalBytes,
  });

  final String name;
  final String mimeType;
  final Uint8List bytes;
  final int? originalBytes;
}

/// Ukuran maksimal berkas unggahan CV / portofolio / sertifikat (1,5 MB).
const int maxDocumentFileBytes = 1536 * 1024;

Future<PickedDocumentFile?> pickDocumentFile() => impl.pickDocumentFile();

Future<bool> openDocumentBytes({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) => impl.openDocumentBytes(
  bytes: bytes,
  fileName: fileName,
  mimeType: mimeType,
);
