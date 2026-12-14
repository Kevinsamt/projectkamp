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

/// Data profil pelamar terstruktur untuk dirender sebagai CV format ATS.
class ApplicantAtsProfile {
  const ApplicantAtsProfile({
    required this.name,
    this.email = '',
    this.whatsapp = '',
    this.city = '',
    this.education = '',
    this.university = '',
    this.graduationYear = '',
    this.skills = '',
    this.experience = '',
    this.summary = '',
    this.workPreference = '',
    this.portfolioLinks = const [],
    this.documentLinks = const [],
    this.jobTitle = '',
    this.company = '',
    this.status = '',
    this.appliedAt = '',
    this.coverLetterName = '',
  });

  final String name;
  final String email;
  final String whatsapp;
  final String city;
  final String education;
  final String university;
  final String graduationYear;
  final String skills;
  final String experience;
  final String summary;
  final String workPreference;
  final List<({String title, String url})> portfolioLinks;
  final List<({String kind, String title, String url})> documentLinks;
  final String jobTitle;
  final String company;
  final String status;
  final String appliedAt;
  final String coverLetterName;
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

void _appendSources(PdfDocument merged, List<BundleSource> sources) {
  for (final src in sources) {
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
}

void _drawAtsProfilePage(PdfDocument merged, ApplicantAtsProfile p) {
  const margin = 44.0;
  final contentW = _a4Size.width - margin * 2;
  final maxBottom = _a4Size.height - margin;

  merged.pageSettings.size = _a4Size;
  var page = merged.pages.add();
  var y = margin;

  final nameFont = PdfStandardFont(
    PdfFontFamily.helvetica,
    18,
    style: PdfFontStyle.bold,
  );
  final headlineFont = PdfStandardFont(PdfFontFamily.helvetica, 10.5);
  final contactFont = PdfStandardFont(PdfFontFamily.helvetica, 9.5);
  final sectionFont = PdfStandardFont(
    PdfFontFamily.helvetica,
    10.5,
    style: PdfFontStyle.bold,
  );
  final subBoldFont = PdfStandardFont(
    PdfFontFamily.helvetica,
    10,
    style: PdfFontStyle.bold,
  );
  final bodyFont = PdfStandardFont(PdfFontFamily.helvetica, 10);

  final inkBrush = PdfSolidBrush(PdfColor(17, 24, 39));
  final slateBrush = PdfSolidBrush(PdfColor(55, 65, 81));
  final mutedBrush = PdfSolidBrush(PdfColor(90, 100, 114));
  final accentBrush = PdfSolidBrush(PdfColor(153, 27, 27));
  final headerPen = PdfPen(PdfColor(17, 24, 39), width: 1.1);
  final rulePen = PdfPen(PdfColor(203, 213, 225), width: 0.7);

  void ensureSpace(double minNeeded) {
    if (y > maxBottom - minNeeded) {
      page = merged.pages.add();
      y = margin;
    }
  }

  void drawText(
    String raw,
    PdfFont font,
    PdfBrush brush, {
    double indent = 0,
    double spaceAfter = 5,
  }) {
    final safe = _pdfSafeText(raw).trim();
    if (safe.isEmpty) return;
    ensureSpace(22);
    final res = PdfTextElement(text: safe, font: font, brush: brush).draw(
      page: page,
      bounds: Rect.fromLTWH(
        margin + indent,
        y,
        contentW - indent,
        maxBottom - y,
      ),
      format: PdfLayoutFormat(layoutType: PdfLayoutType.paginate),
    );
    if (res != null) {
      page = res.page;
      y = res.bounds.bottom + spaceAfter;
    }
  }

  void drawSectionHeader(String title) {
    ensureSpace(54);
    y += 4;
    final res = PdfTextElement(
      text: _pdfSafeText(title.toUpperCase()),
      font: sectionFont,
      brush: accentBrush,
    ).draw(page: page, bounds: Rect.fromLTWH(margin, y, contentW, 20));
    y = (res?.bounds.bottom ?? (y + 13)) + 3;
    page.graphics.drawLine(rulePen, Offset(margin, y), Offset(margin + contentW, y));
    y += 7;
  }

  // Kepala ATS: Nama lengkap, pendidikan/posisi, kontak satu baris.
  drawText(
    p.name.trim().isEmpty ? 'PELAMAR PAMAS' : p.name.trim().toUpperCase(),
    nameFont,
    inkBrush,
    spaceAfter: 3,
  );
  final headline = [
    p.education.trim(),
    p.university.trim(),
  ].where((s) => s.isNotEmpty).join(' - ');
  if (headline.isNotEmpty) {
    drawText(headline, headlineFont, slateBrush, spaceAfter: 3);
  }
  final contact = [
    if (p.email.trim().isNotEmpty) p.email.trim(),
    if (p.whatsapp.trim().isNotEmpty)
      p.whatsapp.trim().startsWith('+')
          ? p.whatsapp.trim()
          : '+${p.whatsapp.trim()}',
    if (p.city.trim().isNotEmpty) p.city.trim(),
  ].join('  |  ');
  if (contact.isNotEmpty) {
    drawText(contact, contactFont, mutedBrush, spaceAfter: 8);
  } else {
    y += 4;
  }
  page.graphics.drawLine(
    headerPen,
    Offset(margin, y),
    Offset(margin + contentW, y),
  );
  y += 10;

  if (p.summary.trim().isNotEmpty) {
    drawSectionHeader('Ringkasan Profil');
    drawText(p.summary, bodyFont, inkBrush, spaceAfter: 8);
  }

  if (p.skills.trim().isNotEmpty) {
    drawSectionHeader('Keahlian');
    drawText(p.skills, bodyFont, inkBrush, spaceAfter: 8);
  }

  if (p.experience.trim().isNotEmpty) {
    drawSectionHeader('Pengalaman');
    drawText(p.experience, bodyFont, inkBrush, spaceAfter: 8);
  }

  final hasEdu = p.university.trim().isNotEmpty ||
      p.education.trim().isNotEmpty ||
      p.graduationYear.trim().isNotEmpty ||
      p.workPreference.trim().isNotEmpty;
  if (hasEdu) {
    drawSectionHeader('Pendidikan & Preferensi');
    if (p.university.trim().isNotEmpty) {
      drawText(p.university, subBoldFont, inkBrush, spaceAfter: 2);
    }
    final deg = [
      p.education.trim(),
      if (p.graduationYear.trim().isNotEmpty) 'Lulus ${p.graduationYear.trim()}',
    ].where((s) => s.isNotEmpty).join(' | ');
    if (deg.isNotEmpty) {
      drawText(deg, bodyFont, slateBrush, spaceAfter: 3);
    }
    if (p.workPreference.trim().isNotEmpty) {
      drawText(
        'Preferensi Kerja: ${p.workPreference.trim()}',
        bodyFont,
        slateBrush,
        spaceAfter: 6,
      );
    } else {
      y += 4;
    }
  }

  if (p.portfolioLinks.isNotEmpty || p.documentLinks.isNotEmpty) {
    drawSectionHeader('Portofolio & Tautan Dokumen');
    for (final item in p.portfolioLinks) {
      final label = item.title.trim().isNotEmpty ? item.title.trim() : 'Karya';
      final url = item.url.trim();
      drawText(
        url.isNotEmpty ? '* $label: $url' : '* $label',
        bodyFont,
        inkBrush,
        spaceAfter: 3,
      );
    }
    for (final d in p.documentLinks) {
      final label = d.title.trim().isNotEmpty ? d.title.trim() : d.kind;
      drawText(
        '* [${d.kind}] $label: ${d.url.trim()}',
        bodyFont,
        inkBrush,
        spaceAfter: 3,
      );
    }
    y += 4;
  }

  if (p.jobTitle.trim().isNotEmpty || p.company.trim().isNotEmpty) {
    drawSectionHeader('Informasi Lamaran');
    drawText(
      'Posisi: ${p.jobTitle.trim()} - ${p.company.trim()}',
      subBoldFont,
      inkBrush,
      spaceAfter: 2,
    );
    final meta = [
      if (p.status.trim().isNotEmpty) 'Status: ${p.status.trim()}',
      if (p.appliedAt.trim().isNotEmpty) p.appliedAt.trim(),
    ].join('  |  ');
    if (meta.isNotEmpty) {
      drawText(meta, contactFont, mutedBrush, spaceAfter: 2);
    }
    if (p.coverLetterName.trim().isNotEmpty) {
      drawText(
        'Surat Lamaran: ${p.coverLetterName.trim()}',
        contactFont,
        mutedBrush,
        spaceAfter: 4,
      );
    }
  }
}

/// Membangun satu file PDF terpadu dengan format ramah ATS:
/// 1. Berkas **CV** yang diunggah ditaruh paling depan (`cvDocuments`) bila ada.
/// 2. Halaman **Profil & Ringkasan ATS** pelamar (otomatis jadi halaman 1 bila
///    pelamar belum mengunggah file CV terpisah).
/// 3. Lampiran **surat lamaran**, **portofolio**, hingga **sertifikat** (`documents`).
Future<Uint8List> buildApplicantBundlePdf({
  List<BundleSource> cvDocuments = const [],
  List<BundleSource> documents = const [],
  ApplicantAtsProfile? profile,
  String dataDiriText = '',
}) async {
  final merged = PdfDocument();
  merged.pageSettings.setMargins(0);

  // 1. CV diunggah selalu paling depan (duluan).
  _appendSources(merged, cvDocuments);

  // 2. Profil ATS (atau teks cadangan bila dipanggil tanpa model profil).
  if (profile != null) {
    _drawAtsProfilePage(merged, profile);
  } else {
    final safeSummary = _pdfSafeText(dataDiriText).trim();
    if (safeSummary.isNotEmpty) {
      merged.pageSettings.size = _a4Size;
      final summaryPage = merged.pages.add();
      PdfTextElement(
        text: safeSummary,
        font: PdfStandardFont(PdfFontFamily.helvetica, 10.5),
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
  }

  // 3. Surat lamaran, portofolio, & sertifikat.
  _appendSources(merged, documents);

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
