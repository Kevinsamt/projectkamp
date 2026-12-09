import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:archive/archive.dart';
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

/// Membangun ZIP berisi dua item:
/// - `berkas-lamaran.pdf` : gabungan surat lamaran + CV + portofolio + sertifikat.
/// - `data-diri.txt`      : data pendaftaran pelamar.
///
/// Pembuatan PDF dijalankan di luar demi menjaga urutan dokumen tetap rapi.
Future<Uint8List> buildApplicantBundleZip({
  required List<BundleSource> documents,
  required String dataDiriText,
}) async {
  final merged = PdfDocument();
  merged.pageSettings.setMargins(0);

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
        const a4 = Size(595, 842);
        merged.pageSettings.size = a4;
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

  // Pastikan PDF selalu valid walau tak ada berkas.
  if (merged.pages.count == 0) {
    merged.pageSettings.size = const Size(595, 842);
    merged.pages
        .add()
        .graphics
        .drawString(
          'Tidak ada berkas dokumen yang dapat digabung.\n'
          'Lihat data-diri.txt untuk tautan dokumen (bila ada).',
          PdfStandardFont(PdfFontFamily.helvetica, 12),
          bounds: const Rect.fromLTWH(40, 40, 515, 80),
        );
  }

  final pdfBytes = await merged.save();
  merged.dispose();

  final archive = Archive();
  archive.addFile(
    ArchiveFile('berkas-lamaran.pdf', pdfBytes.length, pdfBytes),
  );
  final dd = utf8.encode(dataDiriText);
  archive.addFile(ArchiveFile('data-diri.txt', dd.length, dd));
  return Uint8List.fromList(ZipEncoder().encodeBytes(archive));
}

/// Kotak gambar di tengah halaman dengan rasio aspek terjaga.
Rect _fit(double iw, double ih, double pw, double ph) {
  if (iw <= 0 || ih <= 0) return Rect.fromLTWH(0, 0, pw, ph);
  final scale = (pw / iw) < (ph / ih) ? (pw / iw) : (ph / ih);
  final w = iw * scale;
  final h = ih * scale;
  return Rect.fromLTWH((pw - w) / 2, (ph - h) / 2, w, h);
}
