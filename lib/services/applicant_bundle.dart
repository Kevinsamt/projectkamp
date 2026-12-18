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
    this.experiences = const [],
    this.summary = '',
    this.workPreference = '',
    this.avatarBytes,
    this.portfolioLinks = const [],
    this.documentLinks = const [],
    this.certificateTitles = const [],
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
  final List<({
    String category,
    String role,
    String organization,
    String period,
    String description,
  })> experiences;
  final String summary;
  final String workPreference;
  final Uint8List? avatarBytes;
  final List<({String title, String url})> portfolioLinks;
  final List<({String kind, String title, String url})> documentLinks;
  final List<String> certificateTitles;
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
  const margin = 42.0;
  final contentW = _a4Size.width - margin * 2;
  final maxBottom = _a4Size.height - margin;

  merged.pageSettings.size = _a4Size;
  var page = merged.pages.add();
  var y = margin;

  final nameFont = PdfStandardFont(
    PdfFontFamily.helvetica,
    19,
    style: PdfFontStyle.bold,
  );
  final headlineFont = PdfStandardFont(PdfFontFamily.helvetica, 11);
  final contactFont = PdfStandardFont(PdfFontFamily.helvetica, 9);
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
  final bodyFont = PdfStandardFont(PdfFontFamily.helvetica, 9.8);

  final inkBrush = PdfSolidBrush(PdfColor(17, 24, 39));
  final slateBrush = PdfSolidBrush(PdfColor(55, 65, 81));
  final mutedBrush = PdfSolidBrush(PdfColor(90, 100, 114));
  final rulePen = PdfPen(PdfColor(148, 163, 184), width: 0.7);
  final darkRulePen = PdfPen(PdfColor(31, 41, 55), width: 1.0);
  final rightFormat = PdfStringFormat(alignment: PdfTextAlignment.right);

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
    double widthLimit = -1,
    double spaceAfter = 4,
  }) {
    final safe = _pdfSafeText(raw).trim();
    if (safe.isEmpty) return;
    ensureSpace(20);
    final w = widthLimit > 0 ? widthLimit : (contentW - indent);
    final res = PdfTextElement(text: safe, font: font, brush: brush).draw(
      page: page,
      bounds: Rect.fromLTWH(margin + indent, y, w, maxBottom - y),
      format: PdfLayoutFormat(layoutType: PdfLayoutType.paginate),
    );
    if (res != null) {
      page = res.page;
      y = res.bounds.bottom + spaceAfter;
    }
  }

  void drawTwoColRow(String leftRaw, String rightRaw, {double spaceAfter = 2}) {
    final left = _pdfSafeText(leftRaw).trim();
    final right = _pdfSafeText(rightRaw).trim();
    if (left.isEmpty && right.isEmpty) return;
    ensureSpace(24);
    final rightW = right.isEmpty ? 0.0 : 155.0;
    if (right.isNotEmpty) {
      page.graphics.drawString(
        right,
        subBoldFont,
        brush: inkBrush,
        bounds: Rect.fromLTWH(margin + contentW - rightW, y, rightW, 18),
        format: rightFormat,
      );
    }
    final res = PdfTextElement(
      text: left,
      font: subBoldFont,
      brush: inkBrush,
    ).draw(
      page: page,
      bounds: Rect.fromLTWH(
        margin,
        y,
        contentW - (right.isEmpty ? 0 : rightW + 8),
        maxBottom - y,
      ),
      format: PdfLayoutFormat(layoutType: PdfLayoutType.paginate),
    );
    if (res != null) {
      page = res.page;
      y = res.bounds.bottom + spaceAfter;
    }
  }

  void drawBullets(String rawDescription) {
    final lines = rawDescription
        .split('\n')
        .map((l) => l.trim().replaceFirst(RegExp(r'^[-*•]\s*'), ''))
        .where((l) => l.isNotEmpty);
    for (final line in lines) {
      ensureSpace(18);
      page.graphics.drawString(
        '*',
        subBoldFont,
        brush: inkBrush,
        bounds: Rect.fromLTWH(margin + 6, y, 10, 14),
      );
      drawText(line, bodyFont, slateBrush, indent: 16, spaceAfter: 2.5);
    }
  }

  void drawSectionHeader(String title) {
    ensureSpace(54);
    y += 5;
    final res = PdfTextElement(
      text: _pdfSafeText(title.toUpperCase()),
      font: sectionFont,
      brush: inkBrush,
    ).draw(page: page, bounds: Rect.fromLTWH(margin, y, contentW, 18));
    y = (res?.bounds.bottom ?? (y + 13)) + 2.5;
    page.graphics.drawLine(
      rulePen,
      Offset(margin, y),
      Offset(margin + contentW, y),
    );
    y += 6;
  }

  // Kepala ATS (kiri: nama + pendidikan; kanan: foto bulat bila ada).
  var hasAvatar = false;
  if (p.avatarBytes != null && p.avatarBytes!.isNotEmpty) {
    try {
      const avatarSize = 54.0;
      final avatarX = margin + contentW - avatarSize;
      final avatarY = margin;
      final bmp = PdfBitmap(p.avatarBytes!);
      final state = page.graphics.save();
      final clipPath = PdfPath()
        ..addEllipse(Rect.fromLTWH(avatarX, avatarY, avatarSize, avatarSize));
      page.graphics.setClip(path: clipPath);
      page.graphics.drawImage(
        bmp,
        Rect.fromLTWH(avatarX, avatarY, avatarSize, avatarSize),
      );
      page.graphics.restore(state);
      hasAvatar = true;
    } catch (_) {
      hasAvatar = false;
    }
  }

  final headerTextW = hasAvatar ? contentW - 68 : contentW;
  drawText(
    p.name.trim().isEmpty ? 'PELAMAR PAMAS' : p.name.trim(),
    nameFont,
    inkBrush,
    widthLimit: headerTextW,
    spaceAfter: 2,
  );
  final headline = [
    p.education.trim(),
    p.university.trim(),
  ].where((s) => s.isNotEmpty).join(' - ');
  if (headline.isNotEmpty) {
    drawText(
      headline,
      headlineFont,
      slateBrush,
      widthLimit: headerTextW,
      spaceAfter: 4,
    );
  }
  if (hasAvatar && y < margin + 56) {
    y = margin + 56;
  }

  final contact = [
    if (p.email.trim().isNotEmpty) 'Email: ${p.email.trim()}',
    if (p.whatsapp.trim().isNotEmpty)
      'WA: ${p.whatsapp.trim().startsWith('+') ? p.whatsapp.trim() : '+${p.whatsapp.trim()}'}',
    if (p.city.trim().isNotEmpty) 'Domisili: ${p.city.trim()}',
    if (p.portfolioLinks.isNotEmpty && p.portfolioLinks.first.url.trim().isNotEmpty)
      p.portfolioLinks.first.url.trim(),
  ].join('   |   ');
  if (contact.isNotEmpty) {
    drawText(contact, contactFont, slateBrush, spaceAfter: 6);
  }
  page.graphics.drawLine(
    darkRulePen,
    Offset(margin, y),
    Offset(margin + contentW, y),
  );
  y += 8;

  // PROFIL / RINGKASAN
  if (p.summary.trim().isNotEmpty) {
    drawSectionHeader('Profil');
    drawText(p.summary, bodyFont, slateBrush, spaceAfter: 6);
  }

  // RIWAYAT PENDIDIKAN
  final hasEdu = p.university.trim().isNotEmpty ||
      p.education.trim().isNotEmpty ||
      p.graduationYear.trim().isNotEmpty;
  if (hasEdu) {
    drawSectionHeader('Riwayat Pendidikan');
    drawTwoColRow(
      p.university.trim().isNotEmpty ? p.university : p.education,
      p.graduationYear.trim().isNotEmpty
          ? (RegExp(r'^\d{4}$').hasMatch(p.graduationYear.trim())
                ? 'Lulus ${p.graduationYear.trim()}'
                : p.graduationYear.trim())
          : '',
    );
    if (p.university.trim().isNotEmpty && p.education.trim().isNotEmpty) {
      drawText(p.education, bodyFont, slateBrush, spaceAfter: 5);
    } else {
      y += 3;
    }
  }

  // PENGALAMAN KERJA & MAGANG
  final workExps = [
    for (final e in p.experiences)
      if (e.category.toLowerCase() != 'organisasi') e,
  ];
  if (workExps.isNotEmpty) {
    drawSectionHeader('Pengalaman Kerja & Magang');
    for (final e in workExps) {
      final title = e.role.trim().isNotEmpty
          ? (e.category.toLowerCase() == 'magang' &&
                    !e.role.toLowerCase().contains('magang') &&
                    !e.role.toLowerCase().contains('intern')
                ? '${e.role.trim()} (Magang)'
                : e.role.trim())
          : e.category;
      drawTwoColRow(title, e.period);
      if (e.organization.trim().isNotEmpty) {
        drawText(e.organization, bodyFont, mutedBrush, spaceAfter: 3);
      }
      if (e.description.trim().isNotEmpty) {
        drawBullets(e.description);
      }
      y += 4;
    }
  } else if (p.experience.trim().isNotEmpty && p.experience.trim() != '-') {
    drawSectionHeader('Pengalaman Kerja & Magang');
    drawText(p.experience, bodyFont, slateBrush, spaceAfter: 6);
  }

  // PENGALAMAN ORGANISASI (VOLUNTEER)
  final orgExps = [
    for (final e in p.experiences)
      if (e.category.toLowerCase() == 'organisasi') e,
  ];
  if (orgExps.isNotEmpty) {
    drawSectionHeader('Pengalaman Organisasi');
    for (final e in orgExps) {
      drawTwoColRow(
        e.organization.trim().isNotEmpty ? e.organization : e.role,
        e.period,
      );
      if (e.organization.trim().isNotEmpty && e.role.trim().isNotEmpty) {
        drawText(e.role, bodyFont, mutedBrush, spaceAfter: 3);
      }
      if (e.description.trim().isNotEmpty) {
        drawBullets(e.description);
      }
      y += 4;
    }
  }

  // KEAHLIAN & PREFERENSI KERJA
  if (p.skills.trim().isNotEmpty || p.workPreference.trim().isNotEmpty) {
    drawSectionHeader('Keahlian & Preferensi Kerja');
    if (p.skills.trim().isNotEmpty) {
      drawBullets('Keahlian: ${p.skills.trim()}');
    }
    if (p.workPreference.trim().isNotEmpty) {
      drawBullets('Preferensi Kerja: ${p.workPreference.trim()}');
    }
    y += 3;
  }

  // PORTOFOLIO & TAUTAN
  if (p.portfolioLinks.isNotEmpty || p.documentLinks.isNotEmpty) {
    drawSectionHeader('Portofolio & Tautan');
    for (final item in p.portfolioLinks) {
      final label = item.title.trim().isNotEmpty ? item.title.trim() : 'Karya';
      final url = item.url.trim();
      drawBullets(url.isNotEmpty ? '$label: $url' : label);
    }
    for (final d in p.documentLinks) {
      final label = d.title.trim().isNotEmpty ? d.title.trim() : d.kind;
      drawBullets('[${d.kind}] $label: ${d.url.trim()}');
    }
    y += 3;
  }

  // SERTIFIKASI
  if (p.certificateTitles.isNotEmpty) {
    drawSectionHeader('Sertifikasi');
    for (final cert in p.certificateTitles) {
      if (cert.trim().isNotEmpty) drawBullets(cert.trim());
    }
    y += 3;
  }

  // REFERENSI LAMARAN
  if (p.jobTitle.trim().isNotEmpty || p.company.trim().isNotEmpty) {
    drawSectionHeader('Informasi Lamaran');
    final info = [
      'Melamar: ${p.jobTitle.trim()} - ${p.company.trim()}',
      if (p.status.trim().isNotEmpty) 'Status: ${p.status.trim()}',
      if (p.appliedAt.trim().isNotEmpty) p.appliedAt.trim(),
      if (p.coverLetterName.trim().isNotEmpty)
        'Surat Lamaran: ${p.coverLetterName.trim()}',
    ].join('  |  ');
    drawText(info, contactFont, mutedBrush, spaceAfter: 4);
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
