import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:sambung_app/services/doc_picker.dart';
import 'package:sambung_app/services/photo_compress_web.dart';

@JS('document.createElement')
external JSObject _createElement(String tag);

@JS('document.body')
external _JsElement? get _body;

@JS('Blob')
extension type _JsBlob._(JSObject _) implements JSObject {
  external factory _JsBlob(JSArray<JSAny> parts, _JsBlobOptions options);
}

@JS()
@anonymous
extension type _JsBlobOptions._(JSObject _) implements JSObject {
  external factory _JsBlobOptions({String type});
}

@JS('URL.createObjectURL')
external String _createObjectUrl(JSObject blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('FileReader')
extension type _JsFileReader._(JSObject _) implements JSObject {
  external factory _JsFileReader();
  external void readAsArrayBuffer(JSObject blob);
  external JSAny? get result;
  external set onload(JSFunction? fn);
  external set onerror(JSFunction? fn);
}

extension type _JsElement._(JSObject _) implements JSObject {
  external void append(JSObject node);
  external void remove();
  external void click();
}

extension type _JsInput._(JSObject _) implements _JsElement {
  external set type(String value);
  external set accept(String value);
  external _JsFileList? get files;
  external set onchange(JSFunction? fn);
  external set oncancel(JSFunction? fn);
}

extension type _JsFileList._(JSObject _) implements JSObject {
  external int get length;
  external _JsFile? item(int index);
}

extension type _JsFile._(JSObject _) implements JSObject {
  external String get name;
  external String get type;
  external int get size;
}

extension type _JsAnchor._(JSObject _) implements _JsElement {
  external set href(String value);
  external set download(String value);
  external set target(String value);
  external set rel(String value);
}

String _inferMime(String name, String rawType) {
  if (rawType.isNotEmpty) return rawType;
  final lower = name.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.doc')) return 'application/msword';
  if (lower.endsWith('.docx')) {
    return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
  }
  return 'application/octet-stream';
}

Future<Uint8List> _readFileBytes(_JsFile file) {
  final completer = Completer<Uint8List>();
  final reader = _JsFileReader();
  reader.onload = ((JSAny? _) {
    final buf = reader.result;
    if (buf != null && buf.isA<JSArrayBuffer>()) {
      completer.complete((buf as JSArrayBuffer).toDart.asUint8List());
    } else if (!completer.isCompleted) {
      completer.completeError(const FormatException('Gagal membaca berkas.'));
    }
  }).toJS;
  reader.onerror = ((JSAny? _) {
    if (!completer.isCompleted) {
      completer.completeError(const FormatException('Gagal membaca berkas.'));
    }
  }).toJS;
  reader.readAsArrayBuffer(file);
  return completer.future;
}

/// Pilih PDF, gambar, atau Word langsung lewat `<input type="file">` browser.
/// Berkas gambar otomatis dikompres agar hemat memori.
Future<PickedDocumentFile?> pickDocumentFile() async {
  final input = _JsInput._(_createElement('input'))
    ..type = 'file'
    ..accept = '.pdf,.png,.jpg,.jpeg,.webp,.doc,.docx,application/pdf,image/*';
  _body?.append(input);

  final completer = Completer<_JsFile?>();
  input.onchange = ((JSAny? _) {
    final list = input.files;
    final picked = (list != null && list.length > 0) ? list.item(0) : null;
    if (!completer.isCompleted) completer.complete(picked);
  }).toJS;
  input.oncancel = ((JSAny? _) {
    if (!completer.isCompleted) completer.complete(null);
  }).toJS;
  input.click();

  final file = await completer.future.whenComplete(() => input.remove());
  if (file == null) return null;

  var bytes = await _readFileBytes(file);
  final name = file.name.isEmpty ? 'dokumen' : file.name;
  var mime = _inferMime(name, file.type);
  int? originalBytes;

  if (mime.startsWith('image/')) {
    final compressed = await compressPhoto(bytes, maxDimension: 1280, quality: 78);
    if (compressed.length < bytes.length) {
      originalBytes = bytes.length;
      bytes = compressed;
      mime = 'image/jpeg';
    }
  }

  if (bytes.length > maxDocumentFileBytes) {
    throw const FormatException(
      'Ukuran berkas terlalu besar (maksimal 1,5 MB).',
    );
  }
  return PickedDocumentFile(
    name: name,
    mimeType: mime,
    bytes: bytes,
    originalBytes: originalBytes,
  );
}

Future<bool> openDocumentBytes({
  required Uint8List bytes,
  required String fileName,
  required String mimeType,
}) async {
  final safeMime = mimeType.isEmpty ? 'application/octet-stream' : mimeType;
  final blob = _JsBlob([bytes.toJS].toJS, _JsBlobOptions(type: safeMime));
  final url = _createObjectUrl(blob);
  final anchor = _JsAnchor._(_createElement('a'))
    ..href = url
    ..rel = 'noopener';
  if (safeMime == 'application/pdf') {
    anchor.target = '_blank';
  } else {
    anchor.download = fileName.isEmpty ? 'dokumen' : fileName;
  }
  _body?.append(anchor);
  anchor.click();
  anchor.remove();
  Future<void>.delayed(
    const Duration(seconds: 10),
    () => _revokeObjectUrl(url),
  );
  return true;
}
