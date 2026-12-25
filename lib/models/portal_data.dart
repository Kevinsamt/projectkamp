import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

const _monthsId = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Ubah waktu epoch (ms) menjadi label relatif Bahasa Indonesia yang dihitung
/// ulang setiap kali data dibaca — jadi "Baru saja" ikut menua jadi "5 jam
/// lalu", "Kemarin", dst. [raw] dipakai sebagai cadangan bila [ms] kosong
/// (mis. data lama sebelum timestamp disimpan).
String relativeLabelFromMs(int ms, {String raw = ''}) {
  if (ms <= 0) return raw.isEmpty ? 'Baru saja' : raw;
  final then = DateTime.fromMillisecondsSinceEpoch(ms);
  final diff = DateTime.now().difference(then);
  if (diff.isNegative || diff.inSeconds < 60) return 'Baru saja';
  if (diff.inMinutes < 60) return '${diff.inMinutes} menit lalu';
  if (diff.inHours < 24) return '${diff.inHours} jam lalu';
  if (diff.inDays == 1) return 'Kemarin';
  if (diff.inDays < 7) return '${diff.inDays} hari lalu';
  final y = DateTime.now().year == then.year ? '' : ' ${then.year}';
  return '${then.day} ${_monthsId[then.month - 1]}$y';
}

int _msOf(Object? v) => (v is num) ? v.toInt() : 0;

final _idEpochPattern = RegExp(r'^[a-zA-Z]+-(\d{12,14})(?:-|$)');

int _extractMsFromId(String id) {
  final match = _idEpochPattern.firstMatch(id);
  if (match == null) return 0;
  final ms = int.tryParse(match.group(1)!) ?? 0;
  return ms > 1000000000000 ? ms : 0;
}

int _msOfOrId(Object? v, String id) {
  final ms = _msOf(v);
  return ms > 0 ? ms : _extractMsFromId(id);
}

enum JobBadgeType { officialPartner, alumniReferral }

/// PAMAS bersifat publik: semua pengguna adalah anggota, tanpa pembedaan
/// alumni/mahasiswa atau angkatan.
///
/// - [staff]: pantau akun, verifikasi pendaftar, kelola postingan.
/// - [admin]: semua akses staff + unggah lowongan resmi, atur peran,
///   batasi/blokir akun, upload data.
enum UserRole { anggota, staff, admin }

extension UserRoleLabel on UserRole {
  String get label => switch (this) {
    UserRole.anggota => 'Anggota',
    UserRole.staff => 'Staff',
    UserRole.admin => 'Admin',
  };
}

/// Status akun anggota.
enum AccountStatus {
  /// Mendaftar sendiri, menunggu verifikasi staff. Belum bisa membuka
  /// portal; hanya melihat layar status pendaftaran.
  pending,

  /// Pendaftaran ditolak staff karena ada data yang kurang / salah
  /// ([PortalUser.reviewIssues]); pendaftar memperbaiki lalu mengajukan ulang.
  rejected,
  active,

  /// Bisa masuk & melihat, tapi tidak bisa posting/komentar/melamar.
  restricted,

  /// Diblokir: tidak bisa masuk.
  banned,
}

extension AccountStatusLabel on AccountStatus {
  String get label => switch (this) {
    AccountStatus.pending => 'Perlu verifikasi',
    AccountStatus.rejected => 'Ditolak',
    AccountStatus.active => 'Aktif',
    AccountStatus.restricted => 'Dibatasi',
    AccountStatus.banned => 'Diblokir',
  };
}

/// Bagian data pendaftaran yang bisa ditandai staff "kurang / salah" saat
/// menolak pendaftaran (sama dengan `REVIEW_ISSUE_KEYS` di server).
const registrationIssueLabels = {
  'name': 'Nama lengkap',
  'gender': 'Jenis kelamin',
  'birth': 'Tempat & tanggal lahir',
  'nik': 'NIK (KTP)',
  'city': 'Kota domisili',
  'university': 'Kampus',
  'educationLevel': 'Jenjang pendidikan',
  'major': 'Jurusan',
  'graduationYear': 'Tahun lulus',
  'degrees': 'Gelar akademik',
};

enum Gender { lakiLaki, perempuan }

extension GenderLabel on Gender {
  String get label => switch (this) {
    Gender.lakiLaki => 'Laki-laki',
    Gender.perempuan => 'Perempuan',
  };
}

/// Pilihan jenjang pendidikan terakhir.
const educationLevels = ['SMA/SMK', 'D3', 'D4', 'S1', 'S2', 'S3'];

/// Status pendidikan anggota: sedang kuliah atau sudah tamat.
enum StudyStatus {
  sedangKuliah('Sedang kuliah'),
  sudahTamat('Sudah tamat');

  const StudyStatus(this.label);
  final String label;
}

StudyStatus? parseStudyStatus(Object? raw) {
  final text = '$raw'.trim();
  if (text == 'sedangKuliah' || text == 'sedang_kuliah') {
    return StudyStatus.sedangKuliah;
  }
  if (text == 'sudahTamat' || text == 'sudah_tamat') {
    return StudyStatus.sudahTamat;
  }
  return null;
}

/// Pilihan jenis & sistem kerja untuk preferensi anggota (dipilih di profil & tampil di CV ATS).
const workPreferenceOptions = <String>[
  'Full Time',
  'Part Time',
  'Magang / Intern',
  'Kontrak',
  'Freelance',
  'Remote',
  'Hybrid',
  'On-site',
];

/// Kategori pengalaman terstruktur untuk CV ATS anggota.
const experienceCategories = <String>['Kerja', 'Magang', 'Organisasi'];

enum UserDocumentKind { cv, portfolio, certificate }

extension UserDocumentKindLabel on UserDocumentKind {
  String get label => switch (this) {
    UserDocumentKind.cv => 'CV / Resume',
    UserDocumentKind.portfolio => 'Portofolio',
    UserDocumentKind.certificate => 'Sertifikat',
  };
}

/// Dokumen karier anggota: CV, portofolio, atau sertifikat (berkas atau tautan).
class UserDocument {
  const UserDocument({
    required this.id,
    required this.kind,
    required this.title,
    this.fileName = '',
    this.mimeType = '',
    this.sizeBytes = 0,
    this.url = '',
    this.data = '',
    this.uploadedAt = '',
    this.hasData = false,
  });

  final String id;
  final UserDocumentKind kind;
  final String title;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String url;
  final String data;
  final String uploadedAt;
  final bool hasData;

  bool get isLinkOnly => url.isNotEmpty && data.isEmpty && !hasData;
  bool get hasFile => data.isNotEmpty || hasData || fileName.isNotEmpty;
  bool get isImage => mimeType.startsWith('image/');
  bool get isPdf =>
      mimeType == 'application/pdf' || fileName.toLowerCase().endsWith('.pdf');

  UserDocument copyWith({
    UserDocumentKind? kind,
    String? title,
    String? fileName,
    String? mimeType,
    int? sizeBytes,
    String? url,
    String? data,
    String? uploadedAt,
    bool? hasData,
  }) => UserDocument(
    id: id,
    kind: kind ?? this.kind,
    title: title ?? this.title,
    fileName: fileName ?? this.fileName,
    mimeType: mimeType ?? this.mimeType,
    sizeBytes: sizeBytes ?? this.sizeBytes,
    url: url ?? this.url,
    data: data ?? this.data,
    uploadedAt: uploadedAt ?? this.uploadedAt,
    hasData: hasData ?? this.hasData,
  );

  Map<String, dynamic> toJson({bool includeData = true}) => {
    'id': id,
    'kind': kind.name,
    'title': title,
    if (fileName.isNotEmpty) 'fileName': fileName,
    if (mimeType.isNotEmpty) 'mimeType': mimeType,
    if (sizeBytes > 0) 'sizeBytes': sizeBytes,
    if (url.isNotEmpty) 'url': url,
    if (uploadedAt.isNotEmpty) 'uploadedAt': uploadedAt,
    if (includeData && data.isNotEmpty) 'data': data,
    if (hasData || data.isNotEmpty) 'hasData': true,
  };

  factory UserDocument.fromJson(Map<String, dynamic> json) {
    final kindName = '${json['kind'] ?? 'cv'}';
    final rawData = json['data'] is String ? json['data'] as String : '';
    final rawSize = json['sizeBytes'];
    return UserDocument(
      id: '${json['id'] ?? ''}',
      kind: UserDocumentKind.values.firstWhere(
        (k) => k.name == kindName,
        orElse: () => UserDocumentKind.cv,
      ),
      title: '${json['title'] ?? ''}',
      fileName: '${json['fileName'] ?? ''}',
      mimeType: '${json['mimeType'] ?? ''}',
      sizeBytes: rawSize is num ? rawSize.toInt() : 0,
      url: '${json['url'] ?? ''}',
      data: rawData,
      uploadedAt: '${json['uploadedAt'] ?? ''}',
      hasData: json['hasData'] == true || rawData.isNotEmpty,
    );
  }
}

/// Anggota PAMAS (Pasukan Alumni & Mahasiswa Sofyan Tan).
/// Satu item portofolio anggota: judul karya/proyek dan tautannya.
class PortfolioItem {
  const PortfolioItem({required this.title, required this.url});

  final String title;
  final String url;

  Map<String, dynamic> toJson() => {'title': title, 'url': url};

  factory PortfolioItem.fromJson(Map<String, dynamic> json) => PortfolioItem(
    title: '${json['title'] ?? ''}',
    url: '${json['url'] ?? ''}',
  );
}

/// Satu entri pengalaman kerja, magang, atau organisasi untuk CV ATS anggota.
class ExperienceItem {
  const ExperienceItem({
    required this.category,
    required this.role,
    required this.organization,
    this.period = '',
    this.description = '',
  });

  /// 'Kerja' | 'Magang' | 'Organisasi'
  final String category;
  final String role;
  final String organization;
  final String period;
  final String description;

  String get summaryLabel {
    final head = [
      role.trim(),
      organization.trim(),
    ].where((s) => s.isNotEmpty).join(' - ');
    final p = period.trim();
    return p.isEmpty ? head : '$head ($p)';
  }

  Map<String, dynamic> toJson() => {
    'category': category,
    'role': role,
    'organization': organization,
    'period': period,
    'description': description,
  };

  factory ExperienceItem.fromJson(Map<String, dynamic> json) => ExperienceItem(
    category: '${json['category'] ?? 'Kerja'}',
    role: '${json['role'] ?? ''}',
    organization: '${json['organization'] ?? ''}',
    period: '${json['period'] ?? ''}',
    description: '${json['description'] ?? ''}',
  );
}

class PortalUser {
  const PortalUser({
    required this.id,
    required this.name,
    required this.email,
    required this.whatsapp,
    required this.role,
    this.university = '',
    this.status = AccountStatus.active,
    this.gender,
    this.birthPlace = '',
    this.birthDate,
    this.city = '',
    this.nik = '',
    this.avatarData = '',
    this.educationLevel = '',
    this.major = '',
    this.studyStatus,
    this.graduationYear = '',
    this.experience = '',
    this.experiences = const [],
    this.skills = '',
    this.workPreference = '',
    this.summary = '',
    this.portfolio = const [],
    this.notifyLikes = true,
    this.notifyComments = true,
    this.showInSearch = true,
    this.documents = const [],
    this.degrees = const [],
    this.pendingDegrees = const [],
    this.reviewIssues = const [],
    this.reviewNote = '',
  });

  final String id;
  final String name;
  final String email;
  final String whatsapp;
  final UserRole role;

  /// Universitas asal, tampil di bawah nama pada postingan & profil.
  final String university;
  final AccountStatus status;

  // Data diri — tanggal lahir & jenis kelamin hanya terlihat oleh pemilik
  // akun dan staff/admin, tidak di profil publik.
  final Gender? gender;
  final String birthPlace;
  final DateTime? birthDate;

  /// Kota/kabupaten domisili.
  final String city;

  /// NIK (Nomor Induk Kependudukan) 16 digit. Dipakai memverifikasi bahwa
  /// pendaftar benar-benar anggota PAMAS. Hanya terlihat staff/admin.
  final String nik;

  /// Foto profil (base64 gambar terkompres). Kosong = pakai inisial.
  final String avatarData;

  bool get hasAvatar => avatarData.isNotEmpty;

  /// Jenjang terakhir (lihat [educationLevels]) dan jurusan.
  final String educationLevel;
  final String major;

  /// Status kuliah (`Sedang kuliah` / `Sudah tamat`), atau `null` bila belum dipilih.
  final StudyStatus? studyStatus;

  /// Tahun lulus (atau perkiraan tahun lulus), mis. "2024"; kosong bila belum lulus.
  final String graduationYear;

  /// Status kuliah efektif: memakai [studyStatus] bila ada, atau menyimpulkan
  /// `sudahTamat` bila akun lama sudah mencatat tahun lulus.
  StudyStatus? get effectiveStudyStatus =>
      studyStatus ??
      (graduationYear.trim().isNotEmpty ? StudyStatus.sudahTamat : null);

  bool get isSedangKuliah => effectiveStudyStatus == StudyStatus.sedangKuliah;

  String get educationStatusSummary {
    final year = graduationYear.trim();
    return switch (effectiveStudyStatus) {
      StudyStatus.sedangKuliah =>
        year.isNotEmpty ? 'Sedang kuliah (est. $year)' : 'Sedang kuliah',
      StudyStatus.sudahTamat => year.isNotEmpty ? 'Lulus $year' : 'Sudah tamat',
      null => year.isNotEmpty ? 'Lulus $year' : '',
    };
  }

  /// Pengalaman kerja/organisasi singkat.
  final String experience;

  /// Gabungan jenjang & jurusan, mis. "S1 Teknik Informatika".
  String get education =>
      [educationLevel, major].where((s) => s.isNotEmpty).join(' ');

  /// Keahlian & pengalaman, dipisah koma.
  final String skills;

  /// Lokasi & preferensi kerja, mis. "Medan / Remote · Full-time".
  final String workPreference;

  /// Ringkasan kualifikasi singkat.
  final String summary;

  /// Tautan karya/proyek untuk CV & profil (judul + URL).
  final List<PortfolioItem> portfolio;

  /// Daftar pengalaman kerja, magang, atau organisasi terstruktur untuk CV ATS.
  final List<ExperienceItem> experiences;

  // Pengaturan akun (diatur anggota sendiri).
  final bool notifyLikes;
  final bool notifyComments;

  /// Muncul di pencarian anggota. Profil tetap bisa dibuka dari postingan.
  final bool showInSearch;

  /// Dokumen karier: CV, portofolio, dan sertifikat anggota.
  final List<UserDocument> documents;

  /// Gelar akademik yang sudah sah, mis. `['S.Kom.', 'S.E.']`. Gelar awal
  /// diisi saat daftar dan dicek staff bersama verifikasi akun; gelar
  /// tambahan masuk lewat [pendingDegrees] dan disetujui admin/staff.
  final List<String> degrees;

  /// Gelar yang diajukan anggota dan masih menunggu verifikasi admin/staff.
  final List<String> pendingDegrees;

  /// Bagian data yang ditandai staff kurang / salah saat menolak
  /// pendaftaran (kunci dari [registrationIssueLabels]).
  final List<String> reviewIssues;

  /// Catatan staff untuk pendaftar yang ditolak.
  final String reviewNote;

  /// Anggota yang belum di-ACC staff (menunggu / ditolak) belum boleh
  /// membuka aplikasi; hanya layar status pendaftaran.
  bool get isAwaitingVerification =>
      role == UserRole.anggota &&
      (status == AccountStatus.pending || status == AccountStatus.rejected);

  /// Nama beserta gelar, mis. "Andi Saputra, S.Kom., S.E.".
  String get nameWithDegrees =>
      degrees.isEmpty ? name : '$name, ${degrees.join(', ')}';

  bool get isAdmin => role == UserRole.admin;
  bool get isStaff => role == UserRole.staff;

  /// Staff & admin masuk ke panel pengelola, bukan portal anggota.
  bool get canModerate => isAdmin || isStaff;

  /// Bisa masuk aplikasi (semua kecuali yang diblokir).
  bool get isActive => status != AccountStatus.banned;

  /// Boleh posting, komentar, dan melamar.
  bool get canParticipate => status == AccountStatus.active;

  /// Apakah data diri & pendidikan anggota sudah lengkap terisi.
  bool get isProfileComplete {
    final hasIdentity =
        name.trim().isNotEmpty &&
        email.trim().isNotEmpty &&
        gender != null &&
        birthPlace.trim().isNotEmpty &&
        birthDate != null &&
        city.trim().isNotEmpty;
    final hasEducation =
        educationLevel.trim().isNotEmpty &&
        university.trim().isNotEmpty &&
        major.trim().isNotEmpty;
    final hasStudyInfo = switch (effectiveStudyStatus) {
      StudyStatus.sedangKuliah => true,
      StudyStatus.sudahTamat => graduationYear.trim().isNotEmpty,
      null => graduationYear.trim().isNotEmpty,
    };
    return hasIdentity && hasEducation && hasStudyInfo;
  }

  /// Data profil anggota terkunci bila sudah lengkap terisi: nama, data diri,
  /// email, pendidikan, dan gelar hanya bisa diubah staff/admin. Bila profil
  /// belum lengkap, kolom tetap terbuka agar anggota bisa melengkapinya dulu.
  bool get isIdentityLocked => !canModerate && isProfileComplete;

  String get initials => initialsOf(name);

  PortalUser copyWith({
    String? name,
    String? email,
    String? whatsapp,
    UserRole? role,
    String? university,
    AccountStatus? status,
    Gender? gender,
    String? birthPlace,
    DateTime? birthDate,
    String? city,
    String? nik,
    String? avatarData,
    String? educationLevel,
    String? major,
    StudyStatus? studyStatus,
    String? graduationYear,
    String? experience,
    List<ExperienceItem>? experiences,
    String? skills,
    String? workPreference,
    String? summary,
    List<PortfolioItem>? portfolio,
    bool? notifyLikes,
    bool? notifyComments,
    bool? showInSearch,
    List<UserDocument>? documents,
    List<String>? degrees,
    List<String>? pendingDegrees,
    List<String>? reviewIssues,
    String? reviewNote,
  }) {
    return PortalUser(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      whatsapp: whatsapp ?? this.whatsapp,
      role: role ?? this.role,
      university: university ?? this.university,
      status: status ?? this.status,
      gender: gender ?? this.gender,
      birthPlace: birthPlace ?? this.birthPlace,
      birthDate: birthDate ?? this.birthDate,
      city: city ?? this.city,
      nik: nik ?? this.nik,
      avatarData: avatarData ?? this.avatarData,
      educationLevel: educationLevel ?? this.educationLevel,
      major: major ?? this.major,
      studyStatus: studyStatus ?? this.studyStatus,
      graduationYear: graduationYear ?? this.graduationYear,
      experience: experience ?? this.experience,
      experiences: experiences ?? this.experiences,
      skills: skills ?? this.skills,
      workPreference: workPreference ?? this.workPreference,
      summary: summary ?? this.summary,
      portfolio: portfolio ?? this.portfolio,
      notifyLikes: notifyLikes ?? this.notifyLikes,
      notifyComments: notifyComments ?? this.notifyComments,
      showInSearch: showInSearch ?? this.showInSearch,
      documents: documents ?? this.documents,
      degrees: degrees ?? this.degrees,
      pendingDegrees: pendingDegrees ?? this.pendingDegrees,
      reviewIssues: reviewIssues ?? this.reviewIssues,
      reviewNote: reviewNote ?? this.reviewNote,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'whatsapp': whatsapp,
    'role': role.name,
    'status': status.name,
    'university': university,
    if (gender != null) 'gender': gender!.name,
    'birthPlace': birthPlace,
    if (birthDate != null) 'birthDate': birthDate!.toIso8601String(),
    'city': city,
    'nik': nik,
    if (avatarData.isNotEmpty) 'avatarData': avatarData,
    'educationLevel': educationLevel,
    'major': major,
    if (studyStatus != null) 'studyStatus': studyStatus!.name,
    'graduationYear': graduationYear,
    'experience': experience,
    if (experiences.isNotEmpty)
      'experiences': [for (final e in experiences) e.toJson()],
    'skills': skills,
    'workPreference': workPreference,
    'summary': summary,
    'portfolio': [for (final p in portfolio) p.toJson()],
    'notifyLikes': notifyLikes,
    'notifyComments': notifyComments,
    'showInSearch': showInSearch,
    if (documents.isNotEmpty)
      'documents': [for (final d in documents) d.toJson()],
    'degrees': degrees,
    'pendingDegrees': pendingDegrees,
    if (reviewIssues.isNotEmpty) 'reviewIssues': reviewIssues,
    if (reviewNote.isNotEmpty) 'reviewNote': reviewNote,
  };

  factory PortalUser.fromJson(Map<String, dynamic> json) {
    final roleName = '${json['role'] ?? 'anggota'}';
    final statusName = '${json['status'] ?? 'active'}';
    final genderName = json['gender'];
    final birthRaw = json['birthDate'];
    return PortalUser(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      email: '${json['email'] ?? ''}',
      whatsapp: '${json['whatsapp'] ?? ''}',
      role: UserRole.values.firstWhere(
        (r) => r.name == roleName,
        orElse: () => UserRole.anggota,
      ),
      status: AccountStatus.values.firstWhere(
        (s) => s.name == statusName,
        orElse: () => AccountStatus.active,
      ),
      university: '${json['university'] ?? ''}',
      gender: genderName == 'lakiLaki'
          ? Gender.lakiLaki
          : genderName == 'perempuan'
          ? Gender.perempuan
          : null,
      birthPlace: '${json['birthPlace'] ?? ''}',
      birthDate: birthRaw is String && birthRaw.isNotEmpty
          ? DateTime.tryParse(birthRaw)
          : null,
      city: '${json['city'] ?? ''}',
      nik: '${json['nik'] ?? ''}',
      avatarData: '${json['avatarData'] ?? ''}',
      educationLevel: '${json['educationLevel'] ?? ''}',
      major: '${json['major'] ?? ''}',
      studyStatus: parseStudyStatus(json['studyStatus']),
      graduationYear: '${json['graduationYear'] ?? ''}',
      experience: '${json['experience'] ?? ''}',
      experiences: [
        for (final e in (json['experiences'] as List<dynamic>?) ?? const [])
          if (e is Map<String, dynamic>) ExperienceItem.fromJson(e),
      ],
      skills: '${json['skills'] ?? ''}',
      workPreference: '${json['workPreference'] ?? ''}',
      summary: '${json['summary'] ?? ''}',
      portfolio: [
        for (final p in (json['portfolio'] as List<dynamic>?) ?? const [])
          if (p is Map<String, dynamic>) PortfolioItem.fromJson(p),
      ],
      notifyLikes: json['notifyLikes'] != false,
      notifyComments: json['notifyComments'] != false,
      showInSearch: json['showInSearch'] != false,
      documents: [
        for (final d in (json['documents'] as List<dynamic>?) ?? const [])
          if (d is Map<String, dynamic>) UserDocument.fromJson(d),
      ],
      degrees: parseDegrees(json['degrees']),
      pendingDegrees: parseDegrees(json['pendingDegrees']),
      reviewIssues: [
        for (final k in (json['reviewIssues'] as List<dynamic>?) ?? const [])
          if (registrationIssueLabels.containsKey('$k')) '$k',
      ],
      reviewNote: '${json['reviewNote'] ?? ''}',
    );
  }
}

/// Rapikan satu gelar: buang spasi berlebih, mis. " s.kom " → "s.kom".
String normalizeDegree(String raw) =>
    raw.trim().replaceAll(RegExp(r'\s+'), ' ');

/// Pecah teks gelar ("S.Kom., M.M." / "S.Kom; M.M") menjadi daftar unik.
List<String> splitDegrees(String raw) {
  final out = <String>[];
  for (final part in raw.split(RegExp(r'[;\n]|,(?=\s*[A-Za-z])'))) {
    final d = normalizeDegree(part);
    if (d.isEmpty) continue;
    if (out.any((e) => e.toLowerCase() == d.toLowerCase())) continue;
    out.add(d);
  }
  return out;
}

List<String> parseDegrees(Object? raw) => [
  for (final d in (raw is List ? raw : const []))
    if ('$d'.trim().isNotEmpty) normalizeDegree('$d'),
];

/// Format tanggal Indonesia sederhana, mis. "17 Agustus 2001".
String formatDate(DateTime d) {
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// Menyamakan format nomor WhatsApp (08xx / +628xx / 628xx → 628xx).
String normalizePhone(String input) {
  var digits = input.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('0')) digits = '62${digits.substring(1)}';
  return digits;
}

class CompanyInfo {
  const CompanyInfo({
    required this.id,
    required this.name,
    required this.industry,
    required this.location,
    required this.address,
    required this.employeeCount,
    required this.foundedYear,
    required this.website,
    required this.about,
    required this.alumniCount,
    required this.isOfficialPartner,
    required this.badgeLabel,
    required this.logoText,
    required this.logoSubtext,
    required this.logoColor,
    this.mouNumber = '',
    this.logoImage = '',
  });

  final String id;
  final String name;
  final String industry;
  final String location;
  final String address;
  final String employeeCount;
  final String foundedYear;
  final String website;
  final String about;
  final int alumniCount;
  final bool isOfficialPartner;
  final String badgeLabel;
  final String logoText;
  final String logoSubtext;
  final Color logoColor;
  final String mouNumber;
  final String logoImage;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'industry': industry,
    'location': location,
    'address': address,
    'employeeCount': employeeCount,
    'foundedYear': foundedYear,
    'website': website,
    'about': about,
    'alumniCount': alumniCount,
    'isOfficialPartner': isOfficialPartner,
    'badgeLabel': badgeLabel,
    'mouNumber': mouNumber,
    'logoText': logoText,
    'logoSubtext': logoSubtext,
    'logoColor': logoColor.toARGB32(),
    'logoImage': logoImage,
  };

  factory CompanyInfo.fromJson(Map<String, dynamic> json) {
    final colorRaw = json['logoColor'];
    final colorVal = colorRaw is num ? colorRaw.toInt() : 0xFFC62828;
    final alumniRaw = json['alumniCount'];
    return CompanyInfo(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      industry: (json['industry'] as String?) ?? 'Umum',
      location: (json['location'] as String?) ?? '',
      address: (json['address'] as String?) ?? '',
      employeeCount: (json['employeeCount'] as String?) ?? '-',
      foundedYear: (json['foundedYear'] as String?) ?? '-',
      website: (json['website'] as String?) ?? '-',
      about: (json['about'] as String?) ?? '',
      alumniCount: alumniRaw is num ? alumniRaw.toInt() : 0,
      isOfficialPartner: (json['isOfficialPartner'] as bool?) ?? true,
      badgeLabel: (json['badgeLabel'] as String?) ?? 'Mitra Resmi MoU',
      mouNumber: (json['mouNumber'] as String?) ?? '',
      logoText: (json['logoText'] as String?) ?? 'PT',
      logoSubtext: (json['logoSubtext'] as String?) ?? '',
      logoColor: Color(colorVal),
      logoImage: (json['logoImage'] as String?) ?? '',
    );
  }
}

class JobItem {
  const JobItem({
    required this.id,
    required this.companyId,
    required this.title,
    required this.company,
    required this.location,
    required this.workType,
    required this.workMode,
    required String postedAgo,
    this.postedAtMs = 0,
    required this.badgeType,
    required this.badgeLabel,
    required this.logoText,
    required this.logoSubtext,
    required this.logoColor,
    required this.description,
    required this.requirements,
    required this.benefits,
    this.verified = true,
    this.logoImage = '',
    this.flyerData = '',
    this.deadlineMs = 0,
    this.minEducation = '',
    this.majors = const [],
  }) : _postedAgo = postedAgo;

  final String id;
  final String companyId;
  final String title;
  final String company;
  final String location;
  final String workType;
  final String workMode;
  final String _postedAgo;
  final int postedAtMs;

  String get postedAgo => postedAtMs > 0
      ? relativeLabelFromMs(postedAtMs, raw: _postedAgo)
      : _postedAgo;

  final JobBadgeType badgeType;
  final String badgeLabel;
  final String logoText;
  final String logoSubtext;
  final Color logoColor;
  final String description;
  final List<String> requirements;
  final List<String> benefits;
  final bool verified;
  final String logoImage;

  /// Flyer/desain lowongan (base64 gambar terkompres), opsional. Diunggah staff.
  final String flyerData;

  /// Batas tutup pendaftaran (epoch ms). 0 = tanpa batas / selalu buka.
  final int deadlineMs;

  /// Syarat utama: jenjang pendidikan minimal ('' = semua jenjang).
  final String minEducation;

  /// Syarat utama: jurusan yang dicari (kosong = semua jurusan).
  final List<String> majors;

  /// Lowongan punya syarat utama yang bisa dicocokkan dengan profil.
  bool get hasCriteria => minEducation.isNotEmpty || majors.isNotEmpty;

  /// Cocokkan syarat utama dengan profil [user] (jenjang & jurusan).
  JobMatch matchFor(PortalUser? user) {
    if (!hasCriteria) return const JobMatch.none();
    final missing = <JobMatchGap>[];
    if (minEducation.isNotEmpty) {
      final mine = educationRank(user?.educationLevel ?? '');
      if (mine < 0 || mine < educationRank(minEducation)) {
        missing.add(JobMatchGap.education);
      }
    }
    if (majors.isNotEmpty) {
      final mine = _normMajor(user?.major ?? '');
      final ok =
          mine.isNotEmpty &&
          majors.any((m) {
            final want = _normMajor(m);
            return want.isNotEmpty &&
                (mine.contains(want) || want.contains(mine));
          });
      if (!ok) missing.add(JobMatchGap.major);
    }
    return JobMatch(hasCriteria: true, missing: missing);
  }

  /// true bila ada batas waktu dan sudah terlewati (pendaftaran ditutup).
  bool get isClosed =>
      deadlineMs > 0 && DateTime.now().millisecondsSinceEpoch > deadlineMs;

  /// Sisa waktu pendaftaran bila ada deadline; null bila tanpa batas.
  DateTime? get deadlineDate =>
      deadlineMs > 0 ? DateTime.fromMillisecondsSinceEpoch(deadlineMs) : null;

  JobItem copyWith({
    String? title,
    String? company,
    String? location,
    String? workType,
    String? workMode,
    String? postedAgo,
    int? postedAtMs,
    String? badgeLabel,
    String? logoText,
    String? logoSubtext,
    Color? logoColor,
    String? logoImage,
    String? description,
    List<String>? requirements,
    List<String>? benefits,
    String? flyerData,
    int? deadlineMs,
    String? minEducation,
    List<String>? majors,
  }) {
    return JobItem(
      id: id,
      companyId: companyId,
      title: title ?? this.title,
      company: company ?? this.company,
      location: location ?? this.location,
      workType: workType ?? this.workType,
      workMode: workMode ?? this.workMode,
      postedAgo: postedAgo ?? _postedAgo,
      postedAtMs: postedAtMs ?? this.postedAtMs,
      badgeType: badgeType,
      badgeLabel: badgeLabel ?? this.badgeLabel,
      logoText: logoText ?? this.logoText,
      logoSubtext: logoSubtext ?? this.logoSubtext,
      logoColor: logoColor ?? this.logoColor,
      logoImage: logoImage ?? this.logoImage,
      description: description ?? this.description,
      requirements: requirements ?? this.requirements,
      benefits: benefits ?? this.benefits,
      verified: verified,
      flyerData: flyerData ?? this.flyerData,
      deadlineMs: deadlineMs ?? this.deadlineMs,
      minEducation: minEducation ?? this.minEducation,
      majors: majors ?? this.majors,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'companyId': companyId,
    'title': title,
    'company': company,
    'location': location,
    'workType': workType,
    'workMode': workMode,
    'postedAgo': postedAgo,
    'postedAtMs': postedAtMs,
    'badgeType': badgeType.name,
    'badgeLabel': badgeLabel,
    'logoText': logoText,
    'logoSubtext': logoSubtext,
    'logoColor': logoColor.toARGB32(),
    'logoImage': logoImage,
    'description': description,
    'requirements': requirements,
    'benefits': benefits,
    'verified': verified,
    'flyerData': flyerData,
    'deadlineMs': deadlineMs,
    'minEducation': minEducation,
    'majors': majors,
  };

  factory JobItem.fromJson(Map<String, dynamic> json) {
    final badgeName = '${json['badgeType'] ?? 'officialPartner'}';
    final colorRaw = json['logoColor'];
    final id = '${json['id'] ?? ''}';
    final postedAtMs = _msOfOrId(json['postedAtMs'], id);
    final rawPostedAgo = '${json['postedAgo'] ?? 'Baru saja'}';
    return JobItem(
      id: id,
      companyId: '${json['companyId'] ?? ''}',
      title: '${json['title'] ?? ''}',
      company: '${json['company'] ?? ''}',
      location: '${json['location'] ?? ''}',
      workType: '${json['workType'] ?? 'Full-time'}',
      workMode: '${json['workMode'] ?? 'On-site'}',
      postedAgo: relativeLabelFromMs(postedAtMs, raw: rawPostedAgo),
      postedAtMs: postedAtMs,
      badgeType: JobBadgeType.values.firstWhere(
        (b) => b.name == badgeName,
        orElse: () => JobBadgeType.officialPartner,
      ),
      badgeLabel: '${json['badgeLabel'] ?? 'Mitra Resmi Aspirasi'}',
      logoText: '${json['logoText'] ?? ''}',
      logoSubtext: '${json['logoSubtext'] ?? ''}',
      logoColor: Color(colorRaw is int ? colorRaw : 0xFF0D253F),
      logoImage: '${json['logoImage'] ?? ''}',
      description: '${json['description'] ?? ''}',
      requirements: [
        for (final r in (json['requirements'] as List<dynamic>?) ?? const [])
          '$r',
      ],
      benefits: [
        for (final b in (json['benefits'] as List<dynamic>?) ?? const []) '$b',
      ],
      verified: json['verified'] != false,
      flyerData: '${json['flyerData'] ?? ''}',
      deadlineMs: (json['deadlineMs'] as num?)?.toInt() ?? 0,
      minEducation: educationLevels.contains(json['minEducation'])
          ? '${json['minEducation']}'
          : '',
      majors: [
        for (final m in (json['majors'] as List<dynamic>?) ?? const [])
          if ('$m'.trim().isNotEmpty) '$m'.trim(),
      ],
    );
  }
}

/// Peringkat jenjang pendidikan untuk syarat minimal; D4 setara S1.
/// -1 bila kosong/tidak dikenal.
int educationRank(String level) => switch (level.trim()) {
  'SMA/SMK' => 0,
  'D3' => 1,
  'D4' || 'S1' => 2,
  'S2' => 3,
  'S3' => 4,
  _ => -1,
};

String _normMajor(String raw) =>
    raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();

/// Bagian syarat utama yang belum dipenuhi profil anggota.
enum JobMatchGap {
  education('jenjang'),
  major('jurusan');

  const JobMatchGap(this.label);
  final String label;
}

/// Hasil pencocokan syarat utama lowongan dengan profil anggota.
class JobMatch {
  const JobMatch({required this.hasCriteria, this.missing = const []});
  const JobMatch.none() : hasCriteria = false, missing = const [];

  final bool hasCriteria;
  final List<JobMatchGap> missing;

  bool get isMatch => hasCriteria && missing.isEmpty;

  /// Contoh: "Belum sesuai: jenjang & jurusan".
  String get gapLabel =>
      'Belum sesuai: ${missing.map((g) => g.label).join(' & ')}';
}

/// Statistik satu lowongan untuk panel staff/admin.
class JobStat {
  const JobStat({
    required this.jobId,
    required this.title,
    required this.company,
    this.postedAtMs = 0,
    this.deadlineMs = 0,
    this.views = 0,
    this.saves = 0,
    this.applicants = 0,
    this.cancellations = 0,
    this.eligible,
    this.stages = const {},
  });

  final String jobId;
  final String title;
  final String company;
  final int postedAtMs;
  final int deadlineMs;
  final int views;
  final int saves;
  final int applicants;
  final int cancellations;

  /// Jumlah anggota aktif yang cocok dengan syarat utama; null bila tak ada data.
  final int? eligible;

  /// Jumlah pelamar per status (Terkirim, Review HR, ..., Diterima, Ditolak).
  final Map<String, int> stages;

  /// Persentase pelamar dari yang melihat; null bila belum ada yang melihat.
  double? get applyRate => views > 0 ? applicants / views : null;

  factory JobStat.fromJson(Map<String, dynamic> json) {
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    final rawStages = json['stages'];
    return JobStat(
      jobId: '${json['jobId'] ?? ''}',
      title: '${json['title'] ?? ''}',
      company: '${json['company'] ?? ''}',
      postedAtMs: n(json['postedAtMs']),
      deadlineMs: n(json['deadlineMs']),
      views: n(json['views']),
      saves: n(json['saves']),
      applicants: n(json['applicants']),
      cancellations: n(json['cancellations']),
      eligible: json['eligible'] == null ? null : n(json['eligible']),
      stages: {
        if (rawStages is Map)
          for (final e in rawStages.entries) '${e.key}': n(e.value),
      },
    );
  }
}

const _namaBulanId = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Format tanggal singkat Indonesia, mis. "9 Des 2026". Kosong bila ms <= 0.
String formatTanggalId(int ms) {
  if (ms <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(ms);
  return '${d.day} ${_namaBulanId[d.month - 1]} ${d.year}';
}

/// Decode gambar base64 (flyer dsb.) jadi bytes; null bila kosong/tak valid.
Uint8List? decodeBase64Image(String data) {
  if (data.isEmpty) return null;
  try {
    return base64Decode(data);
  } on FormatException {
    return null;
  }
}

/// Kategori postingan di feed Beranda.
enum PostCategory { berbagi, pencapaian, infoKarier, pengumuman }

extension PostCategoryLabel on PostCategory {
  String get label => switch (this) {
    PostCategory.berbagi => 'Berbagi',
    PostCategory.pencapaian => 'Pencapaian',
    PostCategory.infoKarier => 'Info Karier',
    PostCategory.pengumuman => 'Pengumuman',
  };
}

class FeedComment {
  const FeedComment({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.text,
    required String createdAgo,
    this.createdAtMs = 0,
  }) : _createdAgo = createdAgo;

  final String id;
  final String authorId;
  final String authorName;
  final String text;
  final String _createdAgo;
  final int createdAtMs;

  String get createdAgo => createdAtMs > 0
      ? relativeLabelFromMs(createdAtMs, raw: _createdAgo)
      : _createdAgo;

  Map<String, dynamic> toJson() => {
    'id': id,
    'authorId': authorId,
    'authorName': authorName,
    'text': text,
    'createdAgo': createdAgo,
    'createdAtMs': createdAtMs,
  };

  factory FeedComment.fromJson(Map<String, dynamic> json) {
    final id = '${json['id'] ?? ''}';
    final createdAtMs = _msOfOrId(json['createdAtMs'], id);
    final rawCreatedAgo = '${json['createdAgo'] ?? ''}';
    return FeedComment(
      id: id,
      authorId: '${json['authorId'] ?? ''}',
      authorName: '${json['authorName'] ?? ''}',
      text: '${json['text'] ?? ''}',
      createdAgo: relativeLabelFromMs(createdAtMs, raw: rawCreatedAgo),
      createdAtMs: createdAtMs,
    );
  }
}

enum PostMediaType { image, video }

/// Lampiran foto/video pada postingan.
///
/// Prototipe menyimpan media di memori. Saat backend siap, ganti dengan URL
/// hasil upload ke storage (mis. S3/Cloud Storage) dan simpan hanya URL-nya.
class PostMedia {
  const PostMedia({
    required this.type,
    this.bytes,
    this.path,
    this.assetPath,
    this.thumbnail,
    this.sizeBytes = 0,
    this.originalSizeBytes,
  });

  final PostMediaType type;

  /// Foto (sudah diproses, tetap HD).
  final Uint8List? bytes;

  /// Video: path file (Android/iOS/desktop) atau blob URL (web).
  final String? path;

  /// Media contoh bawaan aplikasi.
  final String? assetPath;

  /// Thumbnail video (bila platform mendukung).
  final Uint8List? thumbnail;

  final int sizeBytes;

  /// Diisi bila file dikompres: ukuran sebelum kompresi.
  final int? originalSizeBytes;

  bool get isVideo => type == PostMediaType.video;
  bool get wasCompressed =>
      originalSizeBytes != null && originalSizeBytes! > sizeBytes;

  Map<String, dynamic> toJson() {
    final canSendInline =
        !isVideo &&
        bytes != null &&
        bytes!.isNotEmpty &&
        bytes!.length <= 700 * 1024;
    return {
      'type': type.name,
      'assetPath': ?assetPath,
      if (canSendInline) 'data': base64Encode(bytes!),
    };
  }

  factory PostMedia.fromJson(Map<String, dynamic> json) {
    Uint8List? decoded;
    final rawData = json['data'];
    if (rawData is String && rawData.isNotEmpty) {
      try {
        decoded = base64Decode(rawData);
      } on FormatException {
        decoded = null;
      }
    }
    return PostMedia(
      type: json['type'] == 'video' ? PostMediaType.video : PostMediaType.image,
      assetPath: json['assetPath'] as String?,
      bytes: decoded,
      sizeBytes: decoded?.length ?? 0,
    );
  }
}

String formatBytes(int bytes) {
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  if (bytes >= 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '$bytes B';
}

/// Postingan anggota di Beranda (gaya LinkedIn).
class FeedPost {
  const FeedPost({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.content,
    required String createdAgo,
    this.createdAtMs = 0,
    required this.category,
    this.likedBy = const {},
    this.comments = const [],
    this.media = const [],
  }) : _createdAgo = createdAgo;

  final String id;
  final String authorId;
  final String authorName;
  final String content;
  final String _createdAgo;
  final int createdAtMs;
  final PostCategory category;
  final Set<String> likedBy;
  final List<FeedComment> comments;
  final List<PostMedia> media;

  String get createdAgo => createdAtMs > 0
      ? relativeLabelFromMs(createdAtMs, raw: _createdAgo)
      : _createdAgo;

  FeedPost copyWith({
    Set<String>? likedBy,
    List<FeedComment>? comments,
    String? createdAgo,
    int? createdAtMs,
  }) {
    return FeedPost(
      id: id,
      authorId: authorId,
      authorName: authorName,
      content: content,
      createdAgo: createdAgo ?? _createdAgo,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      category: category,
      likedBy: likedBy ?? this.likedBy,
      comments: comments ?? this.comments,
      media: media,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'authorId': authorId,
    'authorName': authorName,
    'content': content,
    'createdAgo': createdAgo,
    'createdAtMs': createdAtMs,
    'category': category.name,
    'likedBy': likedBy.toList(),
    'comments': [for (final c in comments) c.toJson()],
    'media': [
      for (final m in media)
        if (m.assetPath != null ||
            (!m.isVideo && m.bytes != null && m.bytes!.length <= 700 * 1024))
          m.toJson(),
    ],
  };

  factory FeedPost.fromJson(Map<String, dynamic> json) {
    final catName = '${json['category'] ?? 'berbagi'}';
    final id = '${json['id'] ?? ''}';
    final parsedComments = <FeedComment>[
      for (final c in (json['comments'] as List<dynamic>?) ?? const [])
        if (c is Map<String, dynamic>) FeedComment.fromJson(c),
    ];
    final rawCreatedAgo = '${json['createdAgo'] ?? ''}';
    var createdAtMs = _msOfOrId(json['createdAtMs'], id);
    // Cadangan untuk postingan lama tanpa timestamp jika komentarnya punya timestamp.
    if (createdAtMs <= 0 &&
        (rawCreatedAgo.isEmpty || rawCreatedAgo == 'Baru saja') &&
        parsedComments.isNotEmpty) {
      var earliest = 0;
      for (final c in parsedComments) {
        if (c.createdAtMs > 0 && (earliest == 0 || c.createdAtMs < earliest)) {
          earliest = c.createdAtMs;
        }
      }
      createdAtMs = earliest;
    }
    return FeedPost(
      id: id,
      authorId: '${json['authorId'] ?? ''}',
      authorName: '${json['authorName'] ?? ''}',
      content: '${json['content'] ?? ''}',
      createdAgo: relativeLabelFromMs(createdAtMs, raw: rawCreatedAgo),
      createdAtMs: createdAtMs,
      category: PostCategory.values.firstWhere(
        (c) => c.name == catName,
        orElse: () => PostCategory.berbagi,
      ),
      likedBy: {
        for (final id in (json['likedBy'] as List<dynamic>?) ?? const []) '$id',
      },
      comments: parsedComments,
      media: [
        for (final m in (json['media'] as List<dynamic>?) ?? const [])
          if (m is Map<String, dynamic> &&
              (m['assetPath'] != null ||
                  (m['data'] is String && (m['data'] as String).isNotEmpty)))
            PostMedia.fromJson(m),
      ],
    );
  }
}

String initialsOf(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final letters = parts.take(2).map((p) => p[0].toUpperCase()).join();
  return letters.isEmpty ? '?' : letters;
}

enum NotificationType {
  like,
  comment,

  /// Akun diverifikasi / dibatasi, atau postingan dihapus admin.
  moderation,

  /// Pengumuman prioritas: lowongan atau pelatihan baru dari admin/staff.
  announcement,

  /// Pesan baru di Customer Service, atau permintaan chat dari staff.
  chat,
}

/// Alasan yang bisa dipilih saat melaporkan postingan.
const reportReasons = [
  'Tidak relevan dengan PAMAS',
  'Spam atau promosi',
  'Informasi palsu / mencurigakan',
  'Konten tidak pantas',
  'Lainnya',
];

enum ReportStatus { pending, dismissed, actioned }

/// Laporan anggota atas sebuah postingan. Hanya admin yang melihat &
/// menindaklanjuti.
class PostReport {
  const PostReport({
    required this.id,
    required this.postId,
    required this.reporterId,
    required this.reporterName,
    required this.reason,
    required String createdAgo,
    this.createdAtMs = 0,
    this.note = '',
    this.status = ReportStatus.pending,
  }) : _createdAgo = createdAgo;

  final String id;
  final String postId;
  final String reporterId;
  final String reporterName;
  final String reason;
  final String note;
  final String _createdAgo;
  final int createdAtMs;
  final ReportStatus status;

  String get createdAgo => createdAtMs > 0
      ? relativeLabelFromMs(createdAtMs, raw: _createdAgo)
      : _createdAgo;

  PostReport withStatus(ReportStatus status) => PostReport(
    id: id,
    postId: postId,
    reporterId: reporterId,
    reporterName: reporterName,
    reason: reason,
    createdAgo: _createdAgo,
    createdAtMs: createdAtMs,
    note: note,
    status: status,
  );

  factory PostReport.fromJson(Map<String, dynamic> json) {
    final statusName = '${json['status'] ?? 'pending'}';
    final id = '${json['id'] ?? ''}';
    final createdAtMs = _msOfOrId(json['createdAtMs'], id);
    final rawCreatedAgo = '${json['createdAgo'] ?? ''}';
    return PostReport(
      id: id,
      postId: '${json['postId'] ?? ''}',
      reporterId: '${json['reporterId'] ?? ''}',
      reporterName: '${json['reporterName'] ?? ''}',
      reason: '${json['reason'] ?? ''}',
      note: '${json['note'] ?? ''}',
      createdAgo: relativeLabelFromMs(createdAtMs, raw: rawCreatedAgo),
      createdAtMs: createdAtMs,
      status: ReportStatus.values.firstWhere(
        (s) => s.name == statusName,
        orElse: () => ReportStatus.pending,
      ),
    );
  }
}

/// Contoh laporan yang menunggu ditinjau admin.
const sampleReports = <PostReport>[
  PostReport(
    id: 'r-1',
    postId: 'post-3',
    reporterId: 'u-andi',
    reporterName: 'Andi Pratama',
    reason: 'Tidak relevan dengan PAMAS',
    createdAgo: '30 menit lalu',
  ),
];

/// Notifikasi untuk satu anggota (ikon lonceng di bar atas).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.message,
    required String createdAgo,
    this.createdAtMs = 0,
    this.postId,
    this.jobId,
    this.chatUserId,
    this.isRead = false,
  }) : _createdAgo = createdAgo;

  final String id;

  /// Penerima notifikasi.
  final String userId;
  final NotificationType type;
  final String message;
  final String _createdAgo;
  final int createdAtMs;
  final String? postId;
  final String? jobId;

  /// Untuk notifikasi chat CS: id anggota pemilik thread yang dituju
  /// (dipakai staff/admin untuk membuka percakapan anggota tsb).
  final String? chatUserId;
  final bool isRead;

  String get createdAgo => createdAtMs > 0
      ? relativeLabelFromMs(createdAtMs, raw: _createdAgo)
      : _createdAgo;

  AppNotification markRead() => AppNotification(
    id: id,
    userId: userId,
    type: type,
    message: message,
    createdAgo: _createdAgo,
    createdAtMs: createdAtMs,
    postId: postId,
    jobId: jobId,
    chatUserId: chatUserId,
    isRead: true,
  );

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    final typeName = '${json['type'] ?? 'like'}';
    final id = '${json['id'] ?? ''}';
    final createdAtMs = _msOfOrId(json['createdAtMs'], id);
    final rawCreatedAgo = '${json['createdAgo'] ?? ''}';
    return AppNotification(
      id: id,
      userId: '${json['userId'] ?? ''}',
      type: NotificationType.values.firstWhere(
        (t) => t.name == typeName,
        orElse: () => NotificationType.like,
      ),
      message: '${json['message'] ?? ''}',
      createdAgo: relativeLabelFromMs(createdAtMs, raw: rawCreatedAgo),
      createdAtMs: createdAtMs,
      postId: json['postId'] as String?,
      jobId: json['jobId'] as String?,
      chatUserId: json['chatUserId'] as String?,
      isRead: json['isRead'] == true,
    );
  }
}

/// Satu baris log aktivitas sistem (untuk panel admin #7.2).
class ActivityLogEntry {
  const ActivityLogEntry({
    required this.id,
    required this.type,
    required this.actorName,
    required this.actorRole,
    required this.detail,
    required String createdAgo,
    this.atMs = 0,
  }) : _createdAgo = createdAgo;

  final String id;

  /// login | password | whatsapp | email | post | lain.
  final String type;
  final String actorName;
  final String actorRole;
  final String detail;
  final String _createdAgo;
  final int atMs;

  String get createdAgo =>
      atMs > 0 ? relativeLabelFromMs(atMs, raw: _createdAgo) : _createdAgo;

  factory ActivityLogEntry.fromJson(Map<String, dynamic> json) =>
      ActivityLogEntry(
        id: '${json['id'] ?? ''}',
        type: '${json['type'] ?? 'lain'}',
        actorName: '${json['actorName'] ?? ''}',
        actorRole: '${json['actorRole'] ?? ''}',
        detail: '${json['detail'] ?? ''}',
        atMs: _msOf(json['atMs']),
        createdAgo: relativeLabelFromMs(_msOf(json['atMs'])),
      );
}

/// Catatan pembatalan lamaran oleh anggota (untuk panel admin).
class JobCancellation {
  const JobCancellation({
    required this.id,
    required this.userName,
    required this.jobTitle,
    required this.company,
    required this.reason,
    required String createdAgo,
    this.type = 'lamaran',
    this.createdAtMs = 0,
  }) : _createdAgo = createdAgo;

  final String id;

  /// Jenis pembatalan: 'lamaran' atau 'pelatihan'.
  final String type;
  final String userName;
  final String jobTitle;
  final String company;
  final String reason;
  final String _createdAgo;
  final int createdAtMs;

  String get createdAgo => createdAtMs > 0
      ? relativeLabelFromMs(createdAtMs, raw: _createdAgo)
      : _createdAgo;

  /// true bila pembatalan pendaftaran pelatihan (bukan lamaran kerja).
  bool get isTraining => type == 'pelatihan';

  factory JobCancellation.fromJson(Map<String, dynamic> json) =>
      JobCancellation(
        id: '${json['id'] ?? ''}',
        type: '${json['type'] ?? 'lamaran'}',
        userName: '${json['userName'] ?? ''}',
        jobTitle: '${json['jobTitle'] ?? ''}',
        company: '${json['company'] ?? ''}',
        reason: '${json['reason'] ?? ''}',
        createdAtMs: _msOf(json['createdAtMs']),
        createdAgo: relativeLabelFromMs(
          _msOf(json['createdAtMs']),
          raw: '${json['createdAgo'] ?? ''}',
        ),
      );
}

/// Status percakapan Customer Service antara anggota dan staff.
enum ChatThreadStatus {
  /// Percakapan aktif: kedua pihak boleh berkirim pesan.
  open,

  /// Anggota sudah mengirim; menunggu CS menerima (ACC) sebelum dibalas.
  pending,

  /// CS menolak percakapan. Anggota bisa mengirim lagi untuk mengajukan ulang.
  rejected;

  static ChatThreadStatus fromApi(String? raw) => switch (raw) {
    'pending' => ChatThreadStatus.pending,
    'rejected' => ChatThreadStatus.rejected,
    _ => ChatThreadStatus.open,
  };

  String get apiName => name;
}

/// Satu pesan dalam percakapan Customer Service.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.senderRole,
    required this.text,
    required String createdAgo,
    this.createdAtMs = 0,
    this.editedAtMs = 0,
    this.deletedAtMs = 0,
  }) : _createdAgo = createdAgo;

  final String id;
  final String senderId;

  /// 'anggota' | 'staff' | 'admin'.
  final String senderRole;
  final String text;
  final String _createdAgo;
  final int createdAtMs;
  final int editedAtMs;
  final int deletedAtMs;

  String get createdAgo => createdAtMs > 0
      ? relativeLabelFromMs(createdAtMs, raw: _createdAgo)
      : _createdAgo;

  bool get fromStaff => senderRole == 'staff' || senderRole == 'admin';

  /// Pesan sudah dihapus (soft-delete) — tampilkan placeholder, bukan isi.
  bool get isDeleted => deletedAtMs > 0;

  /// Pesan pernah diedit (dan belum dihapus).
  bool get isEdited => editedAtMs > 0 && !isDeleted;

  Map<String, dynamic> toJson() => {
    'id': id,
    'senderId': senderId,
    'senderRole': senderRole,
    'text': text,
    'createdAtMs': createdAtMs,
    'editedAtMs': editedAtMs,
    'deletedAtMs': deletedAtMs,
  };

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: '${json['id'] ?? ''}',
    senderId: '${json['senderId'] ?? ''}',
    senderRole: '${json['senderRole'] ?? 'anggota'}',
    text: '${json['text'] ?? ''}',
    createdAtMs: _msOf(json['createdAtMs']),
    editedAtMs: _msOf(json['editedAtMs']),
    deletedAtMs: _msOf(json['deletedAtMs']),
    createdAgo: relativeLabelFromMs(
      _msOf(json['createdAtMs']),
      raw: '${json['createdAgo'] ?? ''}',
    ),
  );
}

/// Percakapan Customer Service milik satu anggota dengan staff PAMAS.
///
/// Aturan persetujuan: anggota yang memulai chat ke CS ([initiatedBy] =
/// 'user'). Thread mulai sebagai [pending] (menunggu CS), dan baru [open]
/// setelah staff/CS menerima ([awaitingStaffConsent]). Staff hanya bisa
/// membalas setelah thread open.
class ChatThread {
  const ChatThread({
    required this.id,
    required this.userId,
    required this.userName,
    required this.initiatedBy,
    required this.status,
    this.requestReason = '',
    this.messages = const [],
    this.lastMessageMs = 0,
    this.unreadForUser = 0,
    this.unreadForStaff = 0,
  });

  final String id;
  final String userId;
  final String userName;

  /// 'user' | 'staff' — siapa yang memulai percakapan.
  final String initiatedBy;
  final ChatThreadStatus status;

  /// Tidak dipakai lagi pada alur baru (anggota yang memulai). Dipertahankan
  /// agar kompatibel dengan data lama.
  final String requestReason;
  final List<ChatMessage> messages;
  final int lastMessageMs;
  final int unreadForUser;
  final int unreadForStaff;

  /// Anggota sudah mengirim pesan dan masih menunggu CS menerima (ACC).
  bool get awaitingStaffConsent => status == ChatThreadStatus.pending;

  ChatMessage? get lastMessage => messages.isEmpty ? null : messages.last;

  factory ChatThread.fromJson(Map<String, dynamic> json) => ChatThread(
    id: '${json['id'] ?? ''}',
    userId: '${json['userId'] ?? ''}',
    userName: '${json['userName'] ?? ''}',
    initiatedBy: '${json['initiatedBy'] ?? 'user'}',
    status: ChatThreadStatus.fromApi('${json['status'] ?? 'open'}'),
    requestReason: '${json['requestReason'] ?? ''}',
    lastMessageMs: _msOf(json['lastMessageMs']),
    unreadForUser: (json['unreadForUser'] as num?)?.toInt() ?? 0,
    unreadForStaff: (json['unreadForStaff'] as num?)?.toInt() ?? 0,
    messages: [
      for (final m in (json['messages'] as List<dynamic>?) ?? const [])
        if (m is Map<String, dynamic>) ChatMessage.fromJson(m),
    ],
  );
}

class TrainingModule {
  const TrainingModule({
    required this.id,
    required this.title,
    this.description = '',
    this.materialUrl = '',
    this.materialContent = '',
    this.hasTask = false,
    this.taskPrompt = '',
  });

  final String id;
  final String title;
  final String description;
  final String materialUrl;
  final String materialContent;
  final bool hasTask;
  final String taskPrompt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'materialUrl': materialUrl,
    'materialContent': materialContent,
    'hasTask': hasTask,
    'taskPrompt': taskPrompt,
  };

  factory TrainingModule.fromJson(Map<String, dynamic> json) => TrainingModule(
    id: (json['id'] as String?) ?? '',
    title: (json['title'] as String?) ?? '',
    description: (json['description'] as String?) ?? '',
    materialUrl: (json['materialUrl'] as String?) ?? '',
    materialContent: (json['materialContent'] as String?) ?? '',
    hasTask: (json['hasTask'] as bool?) ?? false,
    taskPrompt: (json['taskPrompt'] as String?) ?? '',
  );
}

enum TrainingSubmissionStatus {
  submitted,
  revision,
  passed;

  String get label => switch (this) {
    TrainingSubmissionStatus.submitted => 'Menunggu dinilai',
    TrainingSubmissionStatus.revision => 'Perlu revisi',
    TrainingSubmissionStatus.passed => 'Lulus',
  };

  String get apiName => name;

  static TrainingSubmissionStatus fromApi(String? raw) => switch (raw) {
    'revision' => TrainingSubmissionStatus.revision,
    'passed' => TrainingSubmissionStatus.passed,
    _ => TrainingSubmissionStatus.submitted,
  };
}

class TrainingSubmission {
  const TrainingSubmission({
    required this.id,
    required this.trainingId,
    required this.moduleId,
    required this.userId,
    required this.userName,
    this.userEmail = '',
    this.note = '',
    this.linkUrl = '',
    this.fileName = '',
    this.mimeType = '',
    this.sizeBytes = 0,
    this.fileData = '',
    this.hasFile = false,
    this.status = TrainingSubmissionStatus.submitted,
    this.score,
    this.feedback = '',
    this.submittedAt = '',
    this.gradedAt = '',
    this.gradedBy = '',
  });

  final String id;
  final String trainingId;
  final String moduleId;
  final String userId;
  final String userName;
  final String userEmail;
  final String note;
  final String linkUrl;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String fileData;
  final bool hasFile;
  final TrainingSubmissionStatus status;
  final int? score;
  final String feedback;
  final String submittedAt;
  final String gradedAt;
  final String gradedBy;

  bool get hasAttachment => hasFile || fileData.isNotEmpty;

  factory TrainingSubmission.fromJson(Map<String, dynamic> json) {
    final scoreRaw = json['score'];
    final sizeRaw = json['sizeBytes'];
    final dataStr = (json['fileData'] as String?) ?? '';
    return TrainingSubmission(
      id: (json['id'] as String?) ?? '',
      trainingId: (json['trainingId'] as String?) ?? '',
      moduleId: (json['moduleId'] as String?) ?? '',
      userId: (json['userId'] as String?) ?? '',
      userName: (json['userName'] as String?) ?? 'Anggota',
      userEmail: (json['userEmail'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      linkUrl: (json['linkUrl'] as String?) ?? '',
      fileName: (json['fileName'] as String?) ?? '',
      mimeType: (json['mimeType'] as String?) ?? '',
      sizeBytes: sizeRaw is num ? sizeRaw.toInt() : 0,
      fileData: dataStr,
      hasFile: (json['hasFile'] as bool?) ?? dataStr.isNotEmpty,
      status: TrainingSubmissionStatus.fromApi(json['status'] as String?),
      score: scoreRaw is num ? scoreRaw.toInt() : null,
      feedback: (json['feedback'] as String?) ?? '',
      submittedAt: (json['submittedAt'] as String?) ?? '',
      gradedAt: (json['gradedAt'] as String?) ?? '',
      gradedBy: (json['gradedBy'] as String?) ?? '',
    );
  }
}

class TrainingItem {
  const TrainingItem({
    required this.id,
    required this.category,
    required this.title,
    required this.bannerHeadline,
    required this.instructor,
    required this.duration,
    required this.badgeLabel,
    required this.darkBanner,
    required this.progress,
    required this.lessonsCount,
    required this.summary,
    required this.syllabus,
    this.modules = const [],
    this.flyerData = '',
  });

  final String id;
  final String category;
  final String title;
  final String bannerHeadline;
  final String instructor;
  final String duration;
  final String badgeLabel;
  final bool darkBanner;
  final double progress;
  final int lessonsCount;
  final String summary;
  final List<String> syllabus;
  final List<TrainingModule> modules;

  /// Flyer/poster pelatihan (base64 gambar terkompres), opsional. Diunggah staff.
  final String flyerData;

  List<TrainingModule> get effectiveModules {
    if (modules.isNotEmpty) return modules;
    return [
      for (var i = 0; i < syllabus.length; i++)
        TrainingModule(id: 'mod-${i + 1}', title: syllabus[i]),
    ];
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'title': title,
    'bannerHeadline': bannerHeadline,
    'instructor': instructor,
    'duration': duration,
    'badgeLabel': badgeLabel,
    'darkBanner': darkBanner,
    'progress': progress,
    'lessonsCount': lessonsCount,
    'summary': summary,
    'syllabus': modules.isNotEmpty
        ? [for (final m in modules) m.title]
        : syllabus,
    'modules': [for (final m in modules) m.toJson()],
    'flyerData': flyerData,
  };

  factory TrainingItem.fromJson(Map<String, dynamic> json) {
    final syllabus = [
      for (final s in (json['syllabus'] as List<dynamic>?) ?? const [])
        if ('$s'.trim().isNotEmpty) '$s',
    ];
    final parsedModules = [
      for (final m in (json['modules'] as List<dynamic>?) ?? const [])
        if (m is Map<String, dynamic>) TrainingModule.fromJson(m),
    ];
    final countRaw = json['lessonsCount'];
    final parsedCount = countRaw is num ? countRaw.toInt() : 0;
    final progressRaw = json['progress'];
    final effectiveCount = parsedModules.isNotEmpty
        ? parsedModules.length
        : (parsedCount > 0 ? parsedCount : syllabus.length);
    return TrainingItem(
      id: (json['id'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'Umum',
      title: (json['title'] as String?) ?? '',
      bannerHeadline: (json['bannerHeadline'] as String?) ?? '',
      instructor: (json['instructor'] as String?) ?? '',
      duration: (json['duration'] as String?) ?? '',
      badgeLabel: (json['badgeLabel'] as String?) ?? 'Gratis',
      darkBanner: (json['darkBanner'] as bool?) ?? true,
      progress: progressRaw is num ? progressRaw.toDouble().clamp(0.0, 1.0) : 0,
      lessonsCount: effectiveCount,
      summary: (json['summary'] as String?) ?? '',
      syllabus: parsedModules.isNotEmpty
          ? [for (final m in parsedModules) m.title]
          : syllabus,
      modules: parsedModules,
      flyerData: '${json['flyerData'] ?? ''}',
    );
  }
}

/// Satu pelamar untuk sebuah lowongan, dilihat admin/staff.
class JobApplicant {
  const JobApplicant({
    required this.userId,
    required this.jobId,
    required this.jobTitle,
    required this.company,
    required this.status,
    required this.appliedAt,
    required this.applicantName,
    required this.applicantUniversity,
    required this.applicantWhatsapp,
    this.stepIndex = 0,
    this.appliedAtMs = 0,
    this.coverLetterName = '',
  });

  final String userId;
  final String jobId;
  final String jobTitle;
  final String company;
  final String status;
  final String appliedAt;
  final String applicantName;
  final String applicantUniversity;
  final String applicantWhatsapp;
  final int stepIndex;

  /// Waktu lamaran dikirim (epoch ms); 0 bila tak diketahui.
  final int appliedAtMs;

  /// Tanggal lengkap lamaran dikirim, mis. "14 Desember 2026 · 16.44".
  String get appliedAtFull {
    if (appliedAtMs <= 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(appliedAtMs).toLocal();
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${formatDate(d)} · $hh.$mm';
  }

  /// Nama berkas surat lamaran yang dikirim pelamar (kosong bila tidak ada).
  final String coverLetterName;

  bool get hasCoverLetter => coverLetterName.isNotEmpty;

  factory JobApplicant.fromJson(Map<String, dynamic> json) => JobApplicant(
    userId: '${json['userId'] ?? ''}',
    jobId: '${json['jobId'] ?? ''}',
    jobTitle: '${json['jobTitle'] ?? ''}',
    company: '${json['company'] ?? ''}',
    status: '${json['status'] ?? 'Terkirim'}',
    appliedAt: relativeLabelFromMs(
      _msOf(json['appliedAtMs']),
      raw: '${json['appliedAt'] ?? ''}',
    ),
    applicantName: '${json['applicantName'] ?? 'Anggota'}',
    applicantUniversity: '${json['applicantUniversity'] ?? ''}',
    applicantWhatsapp: '${json['applicantWhatsapp'] ?? ''}',
    stepIndex: (json['stepIndex'] as num?)?.toInt() ?? 0,
    appliedAtMs: _msOf(json['appliedAtMs']),
    coverLetterName: '${json['coverLetterName'] ?? ''}',
  );
}

/// Tahap lamaran yang dikonfirmasi pelamar sendiri (indeks = `stepIndex`).
/// Setelah staff mengirim berkas ke perusahaan, perusahaan berkomunikasi
/// langsung dengan pelamar; staff/admin tidak lagi mengubah status.
const applicationStages = ['Terkirim', 'Review HR', 'Wawancara', 'Penawaran'];

class ApplicationItem {
  const ApplicationItem({
    required this.job,
    required this.status,
    required this.appliedAt,
    required this.stepIndex,
    this.appliedAtMs = 0,
    this.coverLetterName = '',
  });

  final JobItem job;
  final String status;
  final String appliedAt;
  final int stepIndex;
  final int appliedAtMs;

  /// Nama berkas surat lamaran yang dikirim (kosong bila tidak melampirkan).
  final String coverLetterName;

  bool get hasCoverLetter => coverLetterName.isNotEmpty;

  /// Hasil akhir (diterima / tidak diterima): tahap tidak bisa diubah lagi.
  bool get isFinal => status == 'Diterima' || status == 'Ditolak';

  factory ApplicationItem.fromJson(Map<String, dynamic> json) =>
      ApplicationItem(
        job: JobItem.fromJson(json['job'] as Map<String, dynamic>),
        status: '${json['status'] ?? 'Terkirim'}',
        appliedAt: relativeLabelFromMs(
          _msOf(json['appliedAtMs']),
          raw: '${json['appliedAt'] ?? 'Baru saja'}',
        ),
        stepIndex: (json['stepIndex'] as num?)?.toInt() ?? 0,
        appliedAtMs: (json['appliedAtMs'] as num?)?.toInt() ?? 0,
        coverLetterName: '${json['coverLetterName'] ?? ''}',
      );
}

const sampleCompanies = <CompanyInfo>[
  CompanyInfo(
    id: 'pt-bank-sumut',
    name: 'PT Bank Sumut',
    industry: 'Perbankan & Layanan Keuangan',
    location: 'Medan, Sumatera Utara',
    address: 'Jl. Imam Bonjol No. 18, Medan Kota, Sumatera Utara',
    employeeCount: '-',
    foundedYear: '1961',
    website: 'banksumut.co.id',
    about:
        'PT Bank Pembangunan Daerah Sumatera Utara (Bank Sumut) merupakan bank daerah terkemuka yang mendorong transformasi layanan perbankan digital, pembiayaan UMKM, dan pengembangan talenta muda di Sumatera Utara.',
    alumniCount: 38,
    isOfficialPartner: true,
    badgeLabel: 'Mitra Resmi Aspirasi',
    logoText: '»',
    logoSubtext: 'banksumut',
    logoColor: Color(0xFF1D4ED8),
  ),
  CompanyInfo(
    id: 'pt-musim-mas',
    name: 'PT Musim Mas',
    industry: 'Agribisnis & Manufaktur Terintegrasi',
    location: 'Medan, Sumatera Utara',
    address: 'Jl. KL. Yos Sudarso Km 7.8, Tanjung Mulia, Medan',
    employeeCount: '-',
    foundedYear: '1972',
    website: 'musimmas.com',
    about:
        'PT Musim Mas adalah perusahaan agribisnis terintegrasi dengan jaringan operasional global yang berpusat di Medan, berfokus pada hilirisasi berkelanjutan, logistik, dan efisiensi rantai pasok.',
    alumniCount: 54,
    isOfficialPartner: true,
    badgeLabel: 'Alumni Referral',
    logoText: 'M',
    logoSubtext: 'MUSIM MAS',
    logoColor: Color(0xFF059669),
  ),
  CompanyInfo(
    id: 'ruang-karya-digital',
    name: 'Ruang Karya Digital',
    industry: 'Teknologi & Produk Digital',
    location: 'Jakarta Selatan / Remote',
    address: 'Jl. Kemang Raya No. 42, Jakarta Selatan',
    employeeCount: '-',
    foundedYear: '2019',
    website: 'ruangkarya.id',
    about:
        'Studio dan perusahaan produk digital yang membangun solusi SaaS edukasi dan platform produktivitas bagi perusahaan serta perguruan tinggi di Indonesia.',
    alumniCount: 19,
    isOfficialPartner: false,
    badgeLabel: 'Alumni Referral',
    logoText: 'RK',
    logoSubtext: 'DIGITAL',
    logoColor: Color(0xFF0F766E),
  ),
  CompanyInfo(
    id: 'pt-pelindo',
    name: 'PT Pelindo Multi Terminal',
    industry: 'Logistik & Kepelabuhanan',
    location: 'Medan, Sumatera Utara',
    address: 'Jl. Pelabuhan II No. 1, Belawan, Medan',
    employeeCount: '-',
    foundedYear: '2021',
    website: 'pelindomultiterminal.co.id',
    about:
        'Subholding BUMN kepelabuhanan yang mengelola terminal non-petikemas di seluruh Indonesia dengan fokus digitalisasi operasi pelabuhan dan analisis kinerja rantai logistik.',
    alumniCount: 27,
    isOfficialPartner: true,
    badgeLabel: 'Mitra Resmi Aspirasi',
    logoText: 'P',
    logoSubtext: 'PELINDO',
    logoColor: Color(0xFF0D253F),
  ),
];

CompanyInfo? findCompanyById(String companyId) {
  for (final company in sampleCompanies) {
    if (company.id == companyId) return company;
  }
  return null;
}

const sampleJobs = <JobItem>[
  JobItem(
    id: 'job-1',
    companyId: 'pt-bank-sumut',
    title: 'Digital Marketing Specialist',
    minEducation: 'S1',
    majors: ['Manajemen', 'Ilmu Komunikasi', 'Bisnis Digital'],
    company: 'PT Bank Sumut',
    location: 'Medan, Sumatera Utara',
    workType: 'Full-time',
    workMode: 'On-site',
    postedAgo: '2 jam lalu',
    badgeType: JobBadgeType.officialPartner,
    badgeLabel: 'Mitra Resmi Aspirasi',
    logoText: '»',
    logoSubtext: 'banksumut',
    logoColor: Color(0xFF1D4ED8),
    description:
        'Mengelola kampanye digital, media sosial korporat, serta analisis performa iklan untuk produk layanan perbankan digital di seluruh kanal resmi PT Bank Sumut.',
    requirements: [
      'Minimal S1 Pemasaran, Komunikasi, Bisnis, atau bidang relevan.',
      'Pengalaman 1–2 tahun mengelola Meta Ads, Google Ads, dan konten digital.',
      'Mampu membaca metrik CTR, ROAS, dan menyusun laporan performa mingguan.',
      'Komunikatif dan terbiasa bekerja kolaboratif bersama tim desain dan produk.',
    ],
    benefits: [
      'BPJS Kesehatan & Ketenagakerjaan lengkap',
      'Tunjangan kinerja & bonus tahunan',
      'Program pelatihan sertifikasi perbankan',
    ],
  ),
  JobItem(
    id: 'job-2',
    companyId: 'pt-musim-mas',
    title: 'Staff Administrasi & Operasional',
    company: 'PT Musim Mas',
    location: 'Medan, Sumatera Utara',
    workType: 'Full-time',
    workMode: 'On-site',
    postedAgo: '5 jam lalu',
    badgeType: JobBadgeType.alumniReferral,
    badgeLabel: 'Alumni Referral',
    logoText: 'M',
    logoSubtext: 'MUSIM MAS',
    logoColor: Color(0xFF059669),
    description:
        'Menangani administrasi dokumen operasional, rekapitulasi laporan pengiriman mingguan, verifikasi faktur, serta koordinasi antar divisi logistik dan gudang.',
    requirements: [
      'Lulusan D3/S1 Administrasi Bisnis, Manajemen, atau Akuntansi.',
      'Menguasai Microsoft Excel (VLOOKUP, Pivot Table, pelaporan rutin).',
      'Teliti dalam pengelolaan arsip dokumen fisik maupun digital.',
    ],
    benefits: [
      'Jalur fast-track melalui alumni referral',
      'Makan siang & fasilitas transportasi operasional',
      'Asuransi kesehatan keluarga',
    ],
  ),
  JobItem(
    id: 'job-3',
    companyId: 'ruang-karya-digital',
    title: 'UI/UX Product Designer',
    minEducation: 'D3',
    majors: [
      'Desain Komunikasi Visual',
      'Teknik Informatika',
      'Sistem Informasi',
    ],
    company: 'Ruang Karya Digital',
    location: 'Jakarta Selatan / Remote',
    workType: 'Full-time',
    workMode: 'Hybrid',
    postedAgo: '1 hari lalu',
    badgeType: JobBadgeType.alumniReferral,
    badgeLabel: 'Alumni Referral',
    logoText: 'RK',
    logoSubtext: 'DIGITAL',
    logoColor: Color(0xFF0F766E),
    description:
        'Merancang antarmuka web dan aplikasi mobile bersama tim engineering, memelihara design system di Figma, dan memimpin sesi usability testing bersama pengguna.',
    requirements: [
      'Portofolio desain UI/UX aplikasi mobile atau web.',
      'Mahir menggunakan Figma (Auto Layout, Variants, Design Tokens).',
      'Terbiasa berkolaborasi dengan developer Flutter atau React.',
    ],
    benefits: [
      'Jam kerja fleksibel & opsi kerja remote',
      'Tunjangan perangkat & langganan tool desain',
      'Sesi mentoring mingguan dengan Lead Designer',
    ],
  ),
  JobItem(
    id: 'job-4',
    companyId: 'pt-pelindo',
    title: 'Junior Data Analyst',
    minEducation: 'S1',
    majors: ['Statistika', 'Matematika', 'Teknik Informatika'],
    company: 'PT Pelindo Multi Terminal',
    location: 'Medan, Sumatera Utara',
    workType: 'Full-time',
    workMode: 'On-site',
    postedAgo: '2 hari lalu',
    badgeType: JobBadgeType.officialPartner,
    badgeLabel: 'Mitra Resmi Aspirasi',
    logoText: 'P',
    logoSubtext: 'PELINDO',
    logoColor: Color(0xFF0D253F),
    description:
        'Mengolah data operasional terminal pelabuhan, membangun dashboard KPI harian untuk manajemen, dan menyusun rekomendasi peningkatan efisiensi bongkar muat.',
    requirements: [
      'S1 Statistika, Teknik Informatika, Teknik Industri, atau Matematika.',
      'Menguasai SQL, Excel lanjutan, dan Power BI / Looker Studio.',
      'Memiliki kemampuan problem solving dan presentasi data yang baik.',
    ],
    benefits: [
      'Lingkungan kerja BUMN modern & terstruktur',
      'Kesempatan rotasi dan pengembangan karier nasional',
      'Tunjangan kesehatan & cuti tahunan kompetitif',
    ],
  ),
];

final sampleUsers = <PortalUser>[
  PortalUser(
    id: 'u-admin',
    name: 'Admin PAMAS',
    email: 'admin.pamas@gmail.com',
    whatsapp: '6281200000001',
    role: UserRole.admin,
  ),
  PortalUser(
    id: 'u-staff',
    name: 'Nadia Putri',
    email: 'nadia.staff@gmail.com',
    whatsapp: '6281200000002',
    role: UserRole.staff,
  ),
  PortalUser(
    id: 'u-andi',
    name: 'Andi Pratama',
    email: 'andi@example.com',
    whatsapp: '6281234567890',
    role: UserRole.anggota,
    university: 'Universitas Sumatera Utara',
    gender: Gender.lakiLaki,
    birthPlace: 'Medan',
    birthDate: DateTime(2002, 5, 14),
    city: 'Medan',
    educationLevel: 'S1',
    major: 'Teknik Informatika',
    studyStatus: StudyStatus.sudahTamat,
    graduationYear: '2024',
    skills: 'Flutter, Digital marketing, Meta Ads, analisis data',
    workPreference: 'Medan / Remote · Full-time',
    summary: 'Developer junior yang tertarik pada produk digital.',
  ),
  PortalUser(
    id: 'u-sari',
    name: 'Sari Lubis',
    email: 'sari.lubis@gmail.com',
    whatsapp: '6281298765432',
    role: UserRole.anggota,
    university: 'Universitas Negeri Medan',
    gender: Gender.perempuan,
    city: 'Medan',
    educationLevel: 'S1',
    major: 'Manajemen',
    skills: 'Microsoft Excel, administrasi, arsip digital',
    workPreference: 'Medan · Management Trainee',
  ),
  PortalUser(
    id: 'u-rizky',
    name: 'Rizky Ramadhan',
    email: 'rizky.ramadhan@gmail.com',
    whatsapp: '6281377788899',
    role: UserRole.anggota,
    status: AccountStatus.pending,
    university: 'Universitas HKBP Nommensen',
    gender: Gender.lakiLaki,
    birthPlace: 'Deli Serdang',
    birthDate: DateTime(2003, 8, 20),
    city: 'Deli Serdang',
    educationLevel: 'D3',
    major: 'Akuntansi',
    studyStatus: StudyStatus.sudahTamat,
    graduationYear: '2025',
    skills: 'Pembukuan, Microsoft Excel',
    workPreference: 'Deli Serdang, Sumatera Utara',
    summary: 'Baru lulus, mencari posisi staff keuangan.',
  ),
];

const samplePosts = <FeedPost>[
  FeedPost(
    id: 'post-1',
    authorId: 'u-admin',
    authorName: 'Admin PAMAS',
    category: PostCategory.pengumuman,
    createdAgo: '1 jam lalu',
    content:
        'Halo Pasukan! Semua lowongan di tab Lowongan diunggah langsung oleh '
        'admin PAMAS, jadi dipastikan resmi. Yuk saling berbagi cerita dan '
        'semangat di Beranda.',
    likedBy: {'u-andi', 'u-sari'},
  ),
  FeedPost(
    id: 'post-2',
    authorId: 'u-andi',
    authorName: 'Andi Pratama',
    category: PostCategory.pencapaian,
    createdAgo: '3 jam lalu',
    content:
        'Alhamdulillah, hari ini resmi bergabung sebagai Junior Developer. '
        'Terima kasih untuk abang-kakak alumni yang sudah membantu review CV '
        'dan simulasi wawancara. Semangat untuk teman-teman yang masih '
        'berjuang!',
    likedBy: {'u-sari', 'u-admin'},
    comments: [
      FeedComment(
        id: 'c-1',
        authorId: 'u-sari',
        authorName: 'Sari Lubis',
        text: 'Selamat bang Andi! Ditunggu sharing pengalamannya 🙌',
        createdAgo: '2 jam lalu',
      ),
    ],
  ),
  FeedPost(
    id: 'post-3',
    authorId: 'u-sari',
    authorName: 'Sari Lubis',
    category: PostCategory.infoKarier,
    createdAgo: '1 hari lalu',
    content:
        'Ada yang punya tips persiapan Management Trainee? Saya sedang '
        'menyiapkan diri untuk program MT tahun depan. Boleh share '
        'pengalaman psikotes dan FGD-nya 🙏',
  ),
];

const sampleNotifications = <AppNotification>[
  AppNotification(
    id: 'n-1',
    userId: 'u-andi',
    type: NotificationType.comment,
    message:
        'Sari Lubis mengomentari postinganmu: "Selamat bang Andi! '
        'Ditunggu sharing pengalamannya 🙌"',
    createdAgo: '2 jam lalu',
    postId: 'post-2',
  ),
  AppNotification(
    id: 'n-2',
    userId: 'u-andi',
    type: NotificationType.like,
    message: 'Sari Lubis menyukai postinganmu.',
    createdAgo: '2 jam lalu',
    postId: 'post-2',
  ),
];

const sampleTrainings = <TrainingItem>[
  TrainingItem(
    id: 'tr-1',
    category: 'Pemasaran Digital',
    title: 'Digital Marketing: Dari Dasar hingga Siap Kerja',
    bannerHeadline: 'Think digital.\nGrow your future.',
    instructor: 'Nadia Siregar · Growth Lead',
    duration: '6 Modul · 4j 20m',
    badgeLabel: 'Gratis',
    darkBanner: true,
    progress: 0.45,
    lessonsCount: 6,
    summary:
        'Pelajari fondasi pemasaran digital mulai dari riset audiens, penyusunan funnel, hingga membaca laporan performa kampanye untuk kebutuhan industri.',
    syllabus: [
      '1. Pengenalan Digital Funnel & Customer Journey',
      '2. Copywriting yang Menggerakkan Aksi',
      '3. Struktur Kampanye Meta & Google Ads',
      '4. Membaca Metrik CTR, CPC, dan Konversi',
      '5. Studi Kasus Brand Lokal Sumatera Utara',
      '6. Proyek Akhir & Evaluasi Portofolio',
    ],
  ),
  TrainingItem(
    id: 'tr-2',
    category: 'Produktivitas',
    title: 'Upgrade Skill Excel & Analisis Data Kantor',
    bannerHeadline: 'Upgrade skill\nExcel atau Data.',
    instructor: 'Bagus Pratama · Senior Ops',
    duration: '8 Modul · 5j 10m',
    badgeLabel: 'Gratis',
    darkBanner: false,
    progress: 0.2,
    lessonsCount: 8,
    summary:
        'Kuasai rumus wajib dunia kerja, pembersihan data cepat, Pivot Table dinamis, dan penyajian dashboard laporan siap presentasi.',
    syllabus: [
      '1. Pembersihan Data & Format Tabel Rapi',
      '2. Rumus Logika: IF, IFS, COUNTIFS, SUMIFS',
      '3. XLOOKUP & VLOOKUP untuk Rekonsiliasi Data',
      '4. Pivot Table & Slicer Interaktif',
      '5. Visualisasi Grafik Laporan Eksekutif',
      '6. Simulasi Tes Kerja Staff Admin & Analyst',
    ],
  ),
  TrainingItem(
    id: 'tr-3',
    category: 'Persiapan Karier',
    title: 'Strategi CV ATS & Simulasi Wawancara HRD',
    bannerHeadline: 'Stand out.\nAce interviews.',
    instructor: 'Maya Nasution · HRBP',
    duration: '5 Modul · 2j 45m',
    badgeLabel: 'Bersertifikat',
    darkBanner: true,
    progress: 1.0,
    lessonsCount: 5,
    summary:
        'Susun CV yang lolos screening ATS dan latih jawaban wawancara berbasis metode STAR langsung dari praktisi HRD.',
    syllabus: [
      '1. Cara Kerja Sistem ATS di Perusahaan Besar',
      '2. Menulis Pencapaian dengan Angka & Dampak',
      '3. Teknik Menjawab Pertanyaan HRD dengan STAR',
      '4. Negosiasi Gaji untuk Fresh Graduate',
      '5. Ujian Akhir & Penerbitan Sertifikat',
    ],
  ),
];
