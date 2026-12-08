import 'dart:convert';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

@JS('Blob')
extension type _JsBlob._(JSObject _) implements JSObject {
  external factory _JsBlob(JSArray<JSAny> parts);
}

@JS('URL.createObjectURL')
external String _createObjectUrl(JSObject blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('Image')
extension type _JsImage._(JSObject _) implements JSObject {
  external factory _JsImage();
  external set src(String value);
  external int get naturalWidth;
  external int get naturalHeight;
  external JSPromise<JSAny?> decode();
}

@JS('document.createElement')
external JSObject _createElement(String tag);

extension type _JsCanvas._(JSObject _) implements JSObject {
  external set width(int value);
  external set height(int value);
  external _JsCtx2D? getContext(String type);
  external String toDataURL(String type, num quality);
}

extension type _JsCtx2D._(JSObject _) implements JSObject {
  external void drawImage(_JsImage image, num dx, num dy, num dw, num dh);
}

/// Kompres foto otomatis di browser memakai `<canvas>` agar ukuran memori dan
/// bandwidth jauh lebih kecil dari file kamera/galeri mentah.
Future<Uint8List> compressPhoto(
  Uint8List bytes, {
  required int maxDimension,
  required int quality,
}) async {
  if (bytes.lengthInBytes < 64 * 1024) return bytes;
  final blob = _JsBlob([bytes.toJS].toJS);
  final url = _createObjectUrl(blob);
  try {
    final img = _JsImage()..src = url;
    await img.decode().toDart;
    final srcW = img.naturalWidth;
    final srcH = img.naturalHeight;
    if (srcW <= 0 || srcH <= 0) return bytes;

    final maxEdge = math.max(srcW, srcH);
    final firstDim = math.min(maxDimension, maxEdge);
    final passes = <(int, int)>[
      (firstDim, quality),
      if (firstDim > 960 || quality > 68) (math.min(960, firstDim), 68),
      (math.min(720, firstDim), 58),
    ];

    Uint8List best = bytes;
    for (final (targetDim, q) in passes) {
      final scale = maxEdge > targetDim ? targetDim / maxEdge : 1.0;
      final dstW = math.max(1, (srcW * scale).round());
      final dstH = math.max(1, (srcH * scale).round());

      final canvas = _JsCanvas._(_createElement('canvas'))
        ..width = dstW
        ..height = dstH;
      final ctx = canvas.getContext('2d');
      if (ctx == null) break;
      ctx.drawImage(img, 0, 0, dstW, dstH);

      final dataUrl = canvas.toDataURL('image/jpeg', q / 100.0);
      canvas
        ..width = 0
        ..height = 0;
      final comma = dataUrl.indexOf(',');
      if (comma < 0) continue;
      final out = base64Decode(dataUrl.substring(comma + 1));
      if (out.isNotEmpty && out.length < best.length) {
        best = out;
      }
      if (best.length <= 220 * 1024) break;
    }
    return best;
  } on Object {
    return bytes;
  } finally {
    _revokeObjectUrl(url);
  }
}
