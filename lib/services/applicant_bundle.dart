import 'dart:typed_data';
import 'dart:ui';

import 'package:syncfusion_flutter_pdf/pdf.dart';

/// Satu sumber dokumen untuk digabung ke PDF akhir.
///
/// `isPdf` true  -> seluruh halaman PDF-nya di-import.
/// `isPdf` false -> diperlakukan sebagai gambar (1 halaman, rasio terjaga).
class BundleSource {
  const BundleSource({required this.bytes, required this.isPdf});

  final Uint8List bytes;
  final bool isPdf;
}

const Size _a4Size = Size(595, 842);

/// Mengubah karakter di luar WinAnsi/ASCII agar `PdfStandardFont` tidak gagal
/// merender emoji atau tanda baca khusus.
String _pdfSafeText(String input) {
  final normalized = input
      .replaceAll('\u2013', '-')
      .replaceAll('\u2014', '-')
      .replaceAll('\u2022', '*')
      .replaceAll('\u2026', '...')
      .replaceAll('\u2018', "'")
      .replaceAll('\u2019', "'")
      .replaceAll('\u201C', '"')
      .replaceAll('\u201D', '"');
  final sb = StringBuffer();
  for (final code in normalized.runes) {
    if (code == 10 || code == 13 || (code >= 32 && code <= 255)) {
      sb.writeCharCode(code);
    }
  }
  return sb.toString();
}

/// Membangun satu file PDF terpadu berisi:
/// 1. Ringkasan data diri & profil pelamar (+ tautan dokumen bila ada).
/// 2. Berkas gabungan urut mulai dari CV, surat lamaran, portofolio, hingga sertifikat.
Future<Uint8List> buildApplicantBundlePdf({
  required List<BundleSource> documents,
  required String dataDiriText,
}) async {
  final merged = PdfDocument();
  merged.pageSettings.setMargins(0);

  final safeSummary = _pdfSafeText(dataDiriText).trim();
  if (safeSummary.isNotEmpty) {
    merged.pageSettings.size = _a4Size;
    final summaryPage = merged.pages.add();
    final font = PdfStandardFont(PdfFontFamily.helvetica, 10.5);
    PdfTextElement(
      text: safeSummary,
      font: font,
      brush: PdfSolidBrush(PdfColor(24, 30, 40)),
    ).draw(
      page: summaryPage,
      bounds: Rect.fromLTWH(
        40,
        40,
        _a4Size.width - 80,
        _a4Size.height - 80,
      ),
      format: PdfLayoutFormat(layoutType: PdfLayoutType.paginate),
    );
  }

  for (final src in documents) {
    if (src.isPdf) {
      PdfDocument? loaded;
      try {
        loaded = PdfDocument(inputBytes: src.bytes);
        for (var i = 0; i < loaded.pages.count; i++) {
          final sp = loaded.pages[i];
          final size = sp.size;
          merged.pageSettings.size = size;
          final np = merged.pages.add();
          np.graphics.drawPdfTemplate(sp.createTemplate(), Offset.zero, size);
        }
      } catch (_) {
        // PDF rusak/terenkripsi -> lewati.
      } finally {
        loaded?.dispose();
      }
    } else {
      try {
        merged.pageSettings.size = _a4Size;
        final np = merged.pages.add();
        final img = PdfBitmap(src.bytes);
        final cs = np.getClientSize();
        np.graphics.drawImage(
          img,
          _fit(img.width.toDouble(), img.height.toDouble(), cs.width, cs.height),
        );
      } catch (_) {}
    }
  }

  // Pastikan PDF selalu valid walau semua berkas kosong/rusak.
  if (merged.pages.count == 0) {
    merged.pageSettings.size = _a4Size;
    merged.pages
        .add()
        .graphics
        .drawString(
          'Tidak ada berkas dokumen pelamar yang tersedia.',
          PdfStandardFont(PdfFontFamily.helvetica, 12),
          bounds: const Rect.fromLTWH(40, 40, 515, 80),
        );
  }

  final pdfBytes = Uint8List.fromList(await merged.save());
  merged.dispose();
  return pdfBytes;
}

/// Kotak gambar di tengah halaman dengan rasio aspek terjaga.
Rect _fit(double iw, double ih, double pw, double ph) {
  if (iw <= 0 || ih <= 0) return Rect.fromLTWH(0, 0, pw, ph);
  final scale = (pw / iw) < (ph / ih) ? (pw / iw) : (ph / ih);
  final w = iw * scale;
  final h = ih * scale;
  return Rect.fromLTWH((pw - w) / 2, (ph - h) / 2, w, h);
}
