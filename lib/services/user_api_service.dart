import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/otp_service.dart';

class PortalSnapshot {
  const PortalSnapshot({
    required this.jobs,
    required this.posts,
    required this.reports,
    required this.notifications,
    required this.savedJobIds,
    required this.applications,
    this.companies = const [],
    this.trainings = const [],
    this.trainingSubmissions = const [],
    this.trainingProgress = const {},
    this.registeredTrainingIds = const {},
    this.chats = const [],
    this.cancellations = const [],
    this.activityLog = const [],
    this.publicJobCount,
    this.publicPostCount,
  });

  final List<JobItem> jobs;
  final List<FeedPost> posts;
  final List<PostReport> reports;
  final List<AppNotification> notifications;
  final Set<String> savedJobIds;
  final List<ApplicationItem> applications;
  final List<CompanyInfo> companies;
  final List<TrainingItem> trainings;
  final List<TrainingSubmission> trainingSubmissions;
  final Map<String, List<String>> trainingProgress;
  final Set<String> registeredTrainingIds;
  final List<ChatThread> chats;
  final List<JobCancellation> cancellations;
  final List<ActivityLogEntry> activityLog;

  /// Hanya untuk pengunjung yang belum login: server mengirim jumlah
  /// lowongan & kabar tanpa isinya (halaman informasi).
  final int? publicJobCount;
  final int? publicPostCount;

  factory PortalSnapshot.fromJson(Map<String, dynamic> json) {
    final stats = json['stats'];
    final rawProgress = json['trainingProgress'];
    final parsedProgress = <String, List<String>>{};
    if (rawProgress is Map<String, dynamic>) {
      for (final entry in rawProgress.entries) {
        final list = entry.value;
        if (list is List) {
          parsedProgress[entry.key] = [for (final m in list) '$m'];
        }
      }
    }
    return PortalSnapshot(
      jobs: [
        for (final j in (json['jobs'] as List<dynamic>?) ?? const [])
          if (j is Map<String, dynamic>) JobItem.fromJson(j),
      ],
      companies: [
        for (final c in (json['companies'] as List<dynamic>?) ?? const [])
          if (c is Map<String, dynamic>) CompanyInfo.fromJson(c),
      ],
      trainings: [
        for (final t in (json['trainings'] as List<dynamic>?) ?? const [])
          if (t is Map<String, dynamic>) TrainingItem.fromJson(t),
      ],
      trainingSubmissions: [
        for (final s
            in (json['trainingSubmissions'] as List<dynamic>?) ?? const [])
          if (s is Map<String, dynamic>) TrainingSubmission.fromJson(s),
      ],
      trainingProgress: parsedProgress,
      registeredTrainingIds: {
        for (final id
            in (json['registeredTrainingIds'] as List<dynamic>?) ?? const [])
          '$id',
      },
      posts: [
        for (final p in (json['posts'] as List<dynamic>?) ?? const [])
          if (p is Map<String, dynamic>) FeedPost.fromJson(p),
      ],
      reports: [
        for (final r in (json['reports'] as List<dynamic>?) ?? const [])
          if (r is Map<String, dynamic>) PostReport.fromJson(r),
      ],
      notifications: [
        for (final n in (json['notifications'] as List<dynamic>?) ?? const [])
          if (n is Map<String, dynamic>) AppNotification.fromJson(n),
      ],
      savedJobIds: {
        for (final id in (json['savedJobIds'] as List<dynamic>?) ?? const [])
          '$id',
      },
      applications: [
        for (final a in (json['applications'] as List<dynamic>?) ?? const [])
          if (a is Map<String, dynamic>) ApplicationItem.fromJson(a),
      ],
      chats: [
        for (final c in (json['chats'] as List<dynamic>?) ?? const [])
          if (c is Map<String, dynamic>) ChatThread.fromJson(c),
      ],
      cancellations: [
        for (final c in (json['cancellations'] as List<dynamic>?) ?? const [])
          if (c is Map<String, dynamic>) JobCancellation.fromJson(c),
      ],
      activityLog: [
        for (final e in (json['activityLog'] as List<dynamic>?) ?? const [])
          if (e is Map<String, dynamic>) ActivityLogEntry.fromJson(e),
      ],
      publicJobCount: stats is Map ? (stats['jobs'] as num?)?.toInt() : null,
      publicPostCount: stats is Map ? (stats['posts'] as num?)?.toInt() : null,
    );
  }
}

/// Klien HTTP untuk sinkronisasi akun, sesi, role, dan data portal ke server PAMAS.
class UserApiService {
  UserApiService({required String baseUrl, http.Client? client})
    : _baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
      _client = client ?? http.Client();

  final String _baseUrl;
  final http.Client _client;
  String get baseUrl => _baseUrl;
  http.Client get client => _client;
  static const _timeout = Duration(seconds: 12);

  /// Jenis klien untuk server: sesi web berlaku 24 jam, sesi aplikasi HP
  /// berlaku sampai Keluar.
  static String get clientKind => kIsWeb ? 'web' : 'app';

  static DateTime? _expiresAt(Object? raw) =>
      raw is num ? DateTime.fromMillisecondsSinceEpoch(raw.toInt()) : null;

  Map<String, String> _headers([String? token]) => {
    'content-type': 'application/json',
    if (token != null && token.isNotEmpty) 'authorization': 'Bearer $token',
  };

  Future<List<PortalUser>> fetchUsers({String? token}) async {
    final res = await _client
        .get(Uri.parse('$_baseUrl/users'), headers: _headers(token))
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception('fetchUsers HTTP ${res.statusCode}');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final rawList = (data['users'] as List<dynamic>?) ?? const [];
    return [
      for (final item in rawList)
        if (item is Map<String, dynamic>) PortalUser.fromJson(item),
    ];
  }

  Future<PortalSnapshot> fetchPortal({String? token}) async {
    final res = await _client
        .get(Uri.parse('$_baseUrl/portal'), headers: _headers(token))
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw Exception('fetchPortal HTTP ${res.statusCode}');
    }
    return PortalSnapshot.fromJson(
      jsonDecode(res.body) as Map<String, dynamic>,
    );
  }

  Future<({int portalVersion, int usersVersion})?> fetchVersion() async {
    final res = await _client
        .get(Uri.parse('$_baseUrl/version'), headers: _headers())
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) return null;
    final p = decoded['portalVersion'];
    final u = decoded['usersVersion'];
    if (p is! num || u is! num) return null;
    return (portalVersion: p.toInt(), usersVersion: u.toInt());
  }

  /// Satu pintu masuk: kata sandi dulu, lalu bukti OTP WhatsApp.
  /// Tanpa [otpProof] server membalas `otp_required` beserta [otpPhone],
  /// nomor WhatsApp akun yang harus diverifikasi.
  Future<
    ({
      String? token,
      PortalUser? user,
      String? error,
      String? otpPhone,
      DateTime? expiresAt,
    })
  >
  loginWithPassword({
    required String contact,
    required String password,
    String? otpProof,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/auth/login'),
          headers: _headers(),
          body: jsonEncode({
            'contact': contact,
            'password': password,
            'otpProof': ?otpProof,
            'client': clientKind,
          }),
        )
        .timeout(_timeout);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) {
      final phone = data['otpPhone'];
      return (
        token: null,
        user: null,
        error: '${data['error'] ?? 'failed'}',
        otpPhone: phone is String && phone.isNotEmpty ? phone : null,
        expiresAt: null,
      );
    }
    final token = '${data['token'] ?? ''}';
    final rawUser = data['user'];
    if (token.isEmpty || rawUser is! Map<String, dynamic>) {
      return (
        token: null,
        user: null,
        error: 'invalid_response',
        otpPhone: null,
        expiresAt: null,
      );
    }
    return (
      token: token,
      user: PortalUser.fromJson(rawUser),
      error: null,
      otpPhone: null,
      expiresAt: _expiresAt(data['expiresAt']),
    );
  }

  Future<({String token, PortalUser user, DateTime? expiresAt})?> register({
    required PortalUser draft,
    required OtpChannel channel,
    String? otpProof,
    String? password,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/auth/register'),
          headers: _headers(),
          body: jsonEncode({
            'channel': channel.name,
            'otpProof': ?otpProof,
            'password': ?password,
            'user': draft.toJson(),
            'client': clientKind,
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 201) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final token = '${data['token'] ?? ''}';
    final rawUser = data['user'];
    if (token.isEmpty || rawUser is! Map<String, dynamic>) return null;
    return (
      token: token,
      user: PortalUser.fromJson(rawUser),
      expiresAt: _expiresAt(data['expiresAt']),
    );
  }

  /// Cek sesi tersimpan. [unauthorized] = sesi sudah tidak berlaku (habis,
  /// keluar, atau akun diblokir); error jaringan dilempar sebagai exception.
  Future<({PortalUser? user, bool unauthorized})> fetchMe(String token) async {
    final res = await _client
        .get(Uri.parse('$_baseUrl/auth/me'), headers: _headers(token))
        .timeout(_timeout);
    if (res.statusCode == 401) return (user: null, unauthorized: true);
    if (res.statusCode != 200) {
      throw Exception('auth/me HTTP ${res.statusCode}');
    }
    final rawUser = (jsonDecode(res.body) as Map<String, dynamic>)['user'];
    return (
      user: rawUser is Map<String, dynamic>
          ? PortalUser.fromJson(rawUser)
          : null,
      unauthorized: rawUser is! Map<String, dynamic>,
    );
  }

  /// Keluar: hapus sesi di server.
  Future<void> logout(String token) => _client
      .post(Uri.parse('$_baseUrl/auth/logout'), headers: _headers(token))
      .timeout(_timeout);

  Future<({bool ok, String? error})> resetPassword({
    required String phone,
    required String newPassword,
    String? otpProof,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/auth/reset-password'),
          headers: _headers(),
          body: jsonEncode({
            'phone': phone,
            'password': newPassword,
            'otpProof': ?otpProof,
          }),
        )
        .timeout(_timeout);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 200) return (ok: true, error: null);
    return (ok: false, error: '${data['error'] ?? 'failed'}');
  }

  /// Simpan profil sendiri. Ganti nomor WA / email wajib menyertakan
  /// [otpProof] (bukti OTP WhatsApp); server menolak tanpa bukti itu.
  Future<PortalUser?> updateSelf(
    String token,
    PortalUser user, {
    String? otpProof,
  }) async {
    final res = await _client
        .patch(
          Uri.parse('$_baseUrl/me'),
          headers: _headers(token),
          body: jsonEncode({...user.toJson(), 'otpProof': ?otpProof}),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final rawUser = data['user'];
    return rawUser is Map<String, dynamic>
        ? PortalUser.fromJson(rawUser)
        : null;
  }

  /// Pendaftar yang ditolak mengirim perbaikan data & mengajukan ulang.
  Future<PortalUser?> resubmitRegistration(
    String token,
    PortalUser user,
  ) async {
    final res = await _client
        .patch(
          Uri.parse('$_baseUrl/me'),
          headers: _headers(token),
          body: jsonEncode({...user.toJson(), 'resubmit': true}),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final rawUser = (jsonDecode(res.body) as Map<String, dynamic>)['user'];
    return rawUser is Map<String, dynamic>
        ? PortalUser.fromJson(rawUser)
        : null;
  }

  /// Ganti kata sandi akun sendiri (wajib kata sandi lama). Mengembalikan
  /// pesan error, atau `null` bila berhasil. Sesi lain ikut ditutup server.
  Future<String?> changePassword(
    String token, {
    required String currentPassword,
    required String newPassword,
  }) async {
    final res = await _client
        .patch(
          Uri.parse('$_baseUrl/me'),
          headers: _headers(token),
          body: jsonEncode({
            'password': newPassword,
            'currentPassword': currentPassword,
          }),
        )
        .timeout(_timeout);
    return switch (res.statusCode) {
      200 => null,
      403 => 'Kata sandi lama salah.',
      429 => 'Terlalu banyak percobaan. Coba lagi beberapa menit lagi.',
      400 => 'Kata sandi baru minimal 8 karakter.',
      _ => 'Gagal mengganti kata sandi (HTTP ${res.statusCode}).',
    };
  }

  Future<({PortalUser? user, String? error})> saveMyDocuments(
    String token,
    List<UserDocument> docs,
  ) async {
    final res = await _client
        .patch(
          Uri.parse('$_baseUrl/me'),
          headers: _headers(token),
          body: jsonEncode({
            'documents': [for (final d in docs) d.toJson()],
          }),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) {
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final rawUser = data['user'];
      return (
        user: rawUser is Map<String, dynamic>
            ? PortalUser.fromJson(rawUser)
            : null,
        error: null,
      );
    }
    if (res.statusCode == 413) {
      return (user: null, error: 'Ukuran dokumen terlalu besar untuk dikirim.');
    }
    return (
      user: null,
      error: 'Gagal menyimpan dokumen (HTTP ${res.statusCode}).',
    );
  }

  Future<UserDocument?> fetchUserDocument(
    String token,
    String userId,
    String docId,
  ) async {
    final res = await _client
        .get(
          Uri.parse(
            '$_baseUrl/users/${Uri.encodeComponent(userId)}/documents/${Uri.encodeComponent(docId)}',
          ),
          headers: _headers(token),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body);
    if (data is! Map<String, dynamic>) return null;
    final raw = data['document'];
    return raw is Map<String, dynamic> ? UserDocument.fromJson(raw) : null;
  }

  Future<({bool ok, String? error, String? otpPhone})> deleteSelf(
    String token, {
    String? otpProof,
  }) async {
    final res = await _client
        .delete(
          Uri.parse('$_baseUrl/me'),
          headers: _headers(token),
          body: jsonEncode({'otpProof': ?otpProof}),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) {
      return (ok: true, error: null, otpPhone: null);
    }
    return _parseDeleteError(res);
  }

  Future<({bool ok, String? error, String? otpPhone})> deleteUserByAdmin(
    String token,
    String userId, {
    String? otpProof,
  }) async {
    final res = await _client
        .delete(
          Uri.parse('$_baseUrl/users/${Uri.encodeComponent(userId)}'),
          headers: _headers(token),
          body: jsonEncode({'otpProof': ?otpProof}),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) {
      return (ok: true, error: null, otpPhone: null);
    }
    return _parseDeleteError(res);
  }

  ({bool ok, String? error, String? otpPhone}) _parseDeleteError(
    http.Response res,
  ) {
    try {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      return (
        ok: false,
        error: body['error'] as String?,
        otpPhone: body['otpPhone'] as String?,
      );
    } on Object {
      return (ok: false, error: 'http_${res.statusCode}', otpPhone: null);
    }
  }

  Future<PortalUser?> updateUserByAdmin(
    String token,
    PortalUser updated,
  ) async {
    final res = await _client
        .patch(
          Uri.parse('$_baseUrl/users/${Uri.encodeComponent(updated.id)}'),
          headers: _headers(token),
          body: jsonEncode(updated.toJson()),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final rawUser = data['user'];
    return rawUser is Map<String, dynamic>
        ? PortalUser.fromJson(rawUser)
        : null;
  }

  Future<({PortalUser? user, String? error})> createUserByAdmin(
    String token,
    PortalUser user, {
    required String password,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/users'),
          headers: _headers(token),
          body: jsonEncode({...user.toJson(), 'password': password}),
        )
        .timeout(_timeout);
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 201) {
      return (user: null, error: '${data['error'] ?? 'failed'}');
    }
    final rawUser = data['user'];
    return (
      user: rawUser is Map<String, dynamic>
          ? PortalUser.fromJson(rawUser)
          : null,
      error: null,
    );
  }

  Future<List<PortalUser>> importMembers(
    String token,
    List<PortalUser> items,
  ) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/users/import'),
          headers: _headers(token),
          body: jsonEncode({
            'users': [for (final u in items) u.toJson()],
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return const [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final rawList = (data['added'] as List<dynamic>?) ?? const [];
    return [
      for (final item in rawList)
        if (item is Map<String, dynamic>) PortalUser.fromJson(item),
    ];
  }

  Future<void> createJob(String token, JobItem job) => _client
      .post(
        Uri.parse('$_baseUrl/jobs'),
        headers: _headers(token),
        body: jsonEncode(job.toJson()),
      )
      .timeout(_timeout);

  Future<void> updateJob(String token, JobItem job) => _client
      .patch(
        Uri.parse('$_baseUrl/jobs/${Uri.encodeComponent(job.id)}'),
        headers: _headers(token),
        body: jsonEncode(job.toJson()),
      )
      .timeout(_timeout);

  Future<void> deleteJob(String token, String jobId) => _client
      .delete(
        Uri.parse('$_baseUrl/jobs/${Uri.encodeComponent(jobId)}'),
        headers: _headers(token),
      )
      .timeout(_timeout);

  Future<CompanyInfo?> createCompany(String token, CompanyInfo item) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/companies'),
          headers: _headers(token),
          body: jsonEncode(item.toJson()),
        )
        .timeout(_timeout);
    if (res.statusCode != 201) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = data['company'];
    return raw is Map<String, dynamic> ? CompanyInfo.fromJson(raw) : null;
  }

  Future<CompanyInfo?> updateCompany(String token, CompanyInfo item) async {
    final res = await _client
        .patch(
          Uri.parse('$_baseUrl/companies/${Uri.encodeComponent(item.id)}'),
          headers: _headers(token),
          body: jsonEncode(item.toJson()),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = data['company'];
    return raw is Map<String, dynamic> ? CompanyInfo.fromJson(raw) : null;
  }

  Future<bool> deleteCompany(String token, String companyId) async {
    final res = await _client
        .delete(
          Uri.parse('$_baseUrl/companies/${Uri.encodeComponent(companyId)}'),
          headers: _headers(token),
        )
        .timeout(_timeout);
    return res.statusCode == 200;
  }

  Future<TrainingItem?> createTraining(String token, TrainingItem item) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/trainings'),
          headers: _headers(token),
          body: jsonEncode(item.toJson()),
        )
        .timeout(_timeout);
    if (res.statusCode != 201) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = data['training'];
    return raw is Map<String, dynamic> ? TrainingItem.fromJson(raw) : null;
  }

  Future<TrainingItem?> updateTraining(String token, TrainingItem item) async {
    final res = await _client
        .patch(
          Uri.parse('$_baseUrl/trainings/${Uri.encodeComponent(item.id)}'),
          headers: _headers(token),
          body: jsonEncode(item.toJson()),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = data['training'];
    return raw is Map<String, dynamic> ? TrainingItem.fromJson(raw) : null;
  }

  Future<bool> deleteTraining(String token, String trainingId) async {
    final res = await _client
        .delete(
          Uri.parse('$_baseUrl/trainings/${Uri.encodeComponent(trainingId)}'),
          headers: _headers(token),
        )
        .timeout(_timeout);
    return res.statusCode == 200;
  }

  Future<Set<String>?> setTrainingModuleCompleted(
    String token,
    String trainingId,
    String moduleId, {
    required bool completed,
  }) async {
    final res = await _client
        .post(
          Uri.parse(
            '$_baseUrl/trainings/${Uri.encodeComponent(trainingId)}'
            '/modules/${Uri.encodeComponent(moduleId)}/complete',
          ),
          headers: _headers(token),
          body: jsonEncode({'completed': completed}),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (data['completedModuleIds'] as List<dynamic>?) ?? const [];
    return {for (final id in list) '$id'};
  }

  /// Anggota mendaftar pelatihan. `register`=false membatalkan pendaftaran.
  Future<({bool ok, String? error})> registerTraining(
    String token,
    String trainingId, {
    bool register = true,
    String reason = '',
  }) async {
    final enc = Uri.encodeComponent(trainingId);
    final http.Response res;
    if (register) {
      res = await _client
          .post(
            Uri.parse('$_baseUrl/trainings/$enc/register'),
            headers: _headers(token),
          )
          .timeout(_timeout);
    } else {
      // Batal daftar wajib menyertakan alasan (#7.3).
      res = await _client
          .post(
            Uri.parse('$_baseUrl/trainings/$enc/withdraw'),
            headers: _headers(token),
            body: jsonEncode({'reason': reason}),
          )
          .timeout(_timeout);
    }
    if (res.statusCode == 200 || res.statusCode == 201) {
      return (ok: true, error: null);
    }
    return (ok: false, error: _errorOf(res));
  }

  Future<({TrainingSubmission? submission, String? error})> submitTrainingTask(
    String token, {
    required String trainingId,
    required String moduleId,
    required String note,
    required String linkUrl,
    String fileName = '',
    String mimeType = '',
    int sizeBytes = 0,
    String fileData = '',
    bool keepExistingFile = false,
  }) async {
    final res = await _client
        .post(
          Uri.parse(
            '$_baseUrl/trainings/${Uri.encodeComponent(trainingId)}'
            '/modules/${Uri.encodeComponent(moduleId)}/submissions',
          ),
          headers: _headers(token),
          body: jsonEncode({
            'note': note,
            'linkUrl': linkUrl,
            'fileName': fileName,
            'mimeType': mimeType,
            'sizeBytes': sizeBytes,
            'fileData': fileData,
            'keepExistingFile': keepExistingFile,
          }),
        )
        .timeout(const Duration(seconds: 30));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 201) {
      return (submission: null, error: '${data['error'] ?? 'failed'}');
    }
    final raw = data['submission'];
    return (
      submission: raw is Map<String, dynamic>
          ? TrainingSubmission.fromJson(raw)
          : null,
      error: null,
    );
  }

  Future<TrainingSubmission?> fetchSubmissionFile(
    String token,
    String trainingId,
    String submissionId,
  ) async {
    final res = await _client
        .get(
          Uri.parse(
            '$_baseUrl/trainings/${Uri.encodeComponent(trainingId)}'
            '/submissions/${Uri.encodeComponent(submissionId)}/file',
          ),
          headers: _headers(token),
        )
        .timeout(const Duration(seconds: 25));
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = data['submission'];
    return raw is Map<String, dynamic>
        ? TrainingSubmission.fromJson(raw)
        : null;
  }

  Future<TrainingSubmission?> gradeTrainingSubmission(
    String token, {
    required String trainingId,
    required String submissionId,
    required TrainingSubmissionStatus status,
    int? score,
    required String feedback,
  }) async {
    final res = await _client
        .patch(
          Uri.parse(
            '$_baseUrl/trainings/${Uri.encodeComponent(trainingId)}'
            '/submissions/${Uri.encodeComponent(submissionId)}/grade',
          ),
          headers: _headers(token),
          body: jsonEncode({
            'status': status.apiName,
            'score': score,
            'feedback': feedback,
          }),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = data['submission'];
    return raw is Map<String, dynamic>
        ? TrainingSubmission.fromJson(raw)
        : null;
  }

  Future<void> toggleSaveJob(String token, String jobId) => _client
      .post(
        Uri.parse('$_baseUrl/jobs/${Uri.encodeComponent(jobId)}/save'),
        headers: _headers(token),
      )
      .timeout(_timeout);

  /// Melamar; `coverLetter` opsional berisi {data(base64), name, mimeType}.
  /// Mengembalikan ok=false dengan error 'closed'/'already_applied' bila gagal.
  Future<({bool ok, String? error})> applyJob(
    String token,
    String jobId, {
    Map<String, dynamic>? coverLetter,
  }) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/jobs/${Uri.encodeComponent(jobId)}/apply'),
          headers: _headers(token),
          body: jsonEncode({'coverLetter': ?coverLetter}),
        )
        .timeout(_timeout);
    if (res.statusCode == 201) return (ok: true, error: null);
    String? err;
    try {
      final d = jsonDecode(res.body);
      if (d is Map && d['error'] is String) err = d['error'] as String;
    } catch (_) {}
    return (ok: false, error: err ?? 'http_${res.statusCode}');
  }

  /// Ambil lampiran surat lamaran seorang pelamar (khusus admin/staff).
  Future<({String data, String name, String mimeType})?>
  fetchApplicantCoverLetter(String token, String userId, String jobId) async {
    final res = await _client
        .get(
          Uri.parse(
            '$_baseUrl/jobs/${Uri.encodeComponent(jobId)}/applicants/cover-letter'
            '?userId=${Uri.encodeComponent(userId)}',
          ),
          headers: _headers(token),
        )
        .timeout(_timeout);
    if (res.statusCode != 200) return null;
    final data = jsonDecode(res.body);
    final cl = data is Map ? data['coverLetter'] : null;
    if (cl is! Map || '${cl['data'] ?? ''}'.isEmpty) return null;
    return (
      data: '${cl['data']}',
      name: '${cl['name'] ?? 'surat-lamaran.pdf'}',
      mimeType: '${cl['mimeType'] ?? 'application/pdf'}',
    );
  }

  Future<bool> withdrawApplication(
    String token,
    String jobId,
    String reason,
  ) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/jobs/${Uri.encodeComponent(jobId)}/withdraw'),
          headers: _headers(token),
          body: jsonEncode({'reason': reason}),
        )
        .timeout(_timeout);
    return res.statusCode == 200;
  }

  Future<bool> updateMyApplicationStatus(
    String token,
    String jobId,
    String status,
  ) async {
    final res = await _client
        .patch(
          Uri.parse(
            '$_baseUrl/jobs/${Uri.encodeComponent(jobId)}/application-status',
          ),
          headers: _headers(token),
          body: jsonEncode({'status': status}),
        )
        .timeout(_timeout);
    return res.statusCode == 200;
  }

  /// Catat anggota membuka detail lowongan (untuk statistik staff).
  Future<void> recordJobView(String token, String jobId) => _client
      .post(
        Uri.parse('$_baseUrl/jobs/${Uri.encodeComponent(jobId)}/view'),
        headers: _headers(token),
      )
      .timeout(_timeout);

  /// Statistik per lowongan (admin/staff).
  Future<List<JobStat>> fetchJobStats(String token) async {
    final res = await _client
        .get(Uri.parse('$_baseUrl/jobs/stats'), headers: _headers(token))
        .timeout(_timeout);
    if (res.statusCode != 200) return const [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = (data['stats'] as List<dynamic>?) ?? const [];
    return [
      for (final s in raw)
        if (s is Map<String, dynamic>) JobStat.fromJson(s),
    ];
  }

  /// Semua pelamar lintas anggota (admin/staff).
  Future<List<JobApplicant>> fetchApplications(String token) async {
    final res = await _client
        .get(Uri.parse('$_baseUrl/applications'), headers: _headers(token))
        .timeout(_timeout);
    if (res.statusCode != 200) return const [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final raw = (data['applications'] as List<dynamic>?) ?? const [];
    return [
      for (final a in raw)
        if (a is Map<String, dynamic>) JobApplicant.fromJson(a),
    ];
  }

  FeedPost? _parsePostResponse(http.Response res, int expectedStatus) {
    if (res.statusCode != expectedStatus) return null;
    final decoded = jsonDecode(res.body);
    if (decoded is! Map<String, dynamic>) return null;
    final rawPost = decoded['post'];
    return rawPost is Map<String, dynamic> ? FeedPost.fromJson(rawPost) : null;
  }

  Future<({FeedPost? post, String? error})> createPostWithResult(
    String token,
    FeedPost post,
  ) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/posts'),
          headers: _headers(token),
          body: jsonEncode(post.toJson()),
        )
        .timeout(_timeout);
    if (res.statusCode == 201) {
      return (post: _parsePostResponse(res, 201), error: null);
    }
    String? code;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic> && decoded['error'] is String) {
        code = decoded['error'] as String;
      }
    } on Object {
      // Abaikan body non-JSON (mis. 413 dari proxy).
    }
    final msg = switch (res.statusCode) {
      413 => 'Ukuran lampiran terlalu besar untuk dikirim.',
      429 => 'Terlalu cepat mengirim postingan. Tunggu sebentar.',
      403 => 'Akun tidak diizinkan membuat postingan.',
      _ => switch (code) {
        'media_too_large' => 'Ukuran foto masih terlalu besar.',
        'too_many_media' => 'Jumlah lampiran melebihi batas.',
        'quota_exceeded' => 'Batas jumlah postingan akun sudah penuh.',
        'too_long' => 'Teks postingan terlalu panjang.',
        'invalid_fields' => 'Isi teks atau foto yang valid sebelum memposting.',
        _ => 'Gagal mempublikasikan postingan (HTTP ${res.statusCode}).',
      },
    };
    return (post: null, error: msg);
  }

  Future<FeedPost?> createPost(String token, FeedPost post) async =>
      (await createPostWithResult(token, post)).post;

  Future<void> deletePost(String token, String postId) => _client
      .delete(
        Uri.parse('$_baseUrl/posts/${Uri.encodeComponent(postId)}'),
        headers: _headers(token),
      )
      .timeout(_timeout);

  Future<void> toggleLikePost(String token, String postId) => _client
      .post(
        Uri.parse('$_baseUrl/posts/${Uri.encodeComponent(postId)}/like'),
        headers: _headers(token),
      )
      .timeout(_timeout);

  Future<FeedPost?> addComment(String token, String postId, String text) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/posts/${Uri.encodeComponent(postId)}/comments'),
          headers: _headers(token),
          body: jsonEncode({'text': text}),
        )
        .timeout(_timeout);
    return _parsePostResponse(res, 201);
  }

  Future<void> deleteComment(
    String token,
    String postId,
    String commentId,
  ) => _client
      .delete(
        Uri.parse(
          '$_baseUrl/posts/${Uri.encodeComponent(postId)}/comments/${Uri.encodeComponent(commentId)}',
        ),
        headers: _headers(token),
      )
      .timeout(_timeout);

  Future<void> reportPost(
    String token,
    String postId,
    String reason,
    String note,
  ) => _client
      .post(
        Uri.parse('$_baseUrl/posts/${Uri.encodeComponent(postId)}/report'),
        headers: _headers(token),
        body: jsonEncode({'reason': reason, 'note': note}),
      )
      .timeout(_timeout);

  Future<void> dismissReports(String token, String postId) => _client
      .post(
        Uri.parse(
          '$_baseUrl/posts/${Uri.encodeComponent(postId)}/dismiss-reports',
        ),
        headers: _headers(token),
      )
      .timeout(_timeout);

  Future<void> markNotificationsRead(String token) => _client
      .post(Uri.parse('$_baseUrl/notifications/read'), headers: _headers(token))
      .timeout(_timeout);

  // --------------------------------------------------- Customer Service chat

  /// Anggota mengirim pesan ke CS (membuka / menyambung thread sendiri).
  Future<({bool ok, String? error})> sendChatMessage(
    String token,
    String text,
  ) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/chats'),
          headers: _headers(token),
          body: jsonEncode({'text': text}),
        )
        .timeout(_timeout);
    if (res.statusCode == 201) return (ok: true, error: null);
    return (ok: false, error: _errorOf(res));
  }

  /// Anggota menyetujui / menolak permintaan chat dari staff.
  /// Staff/CS menerima (accept) atau menolak permintaan chat dari anggota.
  Future<({bool ok, String? error})> respondChatRequest(
    String token,
    String userId,
    bool accept,
  ) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/chats/${Uri.encodeComponent(userId)}/respond'),
          headers: _headers(token),
          body: jsonEncode({'accept': accept}),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) return (ok: true, error: null);
    return (ok: false, error: _errorOf(res));
  }

  /// Staff mengirim pesan ke anggota (butuh thread sudah disetujui/open).
  Future<({bool ok, String? error})> sendStaffChatMessage(
    String token,
    String userId,
    String text,
  ) async {
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/chats/${Uri.encodeComponent(userId)}/send'),
          headers: _headers(token),
          body: jsonEncode({'text': text}),
        )
        .timeout(_timeout);
    if (res.statusCode == 201) return (ok: true, error: null);
    return (ok: false, error: _errorOf(res));
  }

  /// Edit satu pesan chat (pemilik, atau staff/admin). [userId] = pemilik thread.
  Future<({bool ok, String? error})> editChatMessage(
    String token,
    String userId,
    String messageId,
    String text,
  ) async {
    final res = await _client
        .patch(
          Uri.parse(
            '$_baseUrl/chats/${Uri.encodeComponent(userId)}'
            '/messages/${Uri.encodeComponent(messageId)}',
          ),
          headers: _headers(token),
          body: jsonEncode({'text': text}),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) return (ok: true, error: null);
    return (ok: false, error: _errorOf(res));
  }

  /// Hapus satu pesan chat (pemilik, atau staff/admin).
  Future<({bool ok, String? error})> deleteChatMessage(
    String token,
    String userId,
    String messageId,
  ) async {
    final res = await _client
        .delete(
          Uri.parse(
            '$_baseUrl/chats/${Uri.encodeComponent(userId)}'
            '/messages/${Uri.encodeComponent(messageId)}',
          ),
          headers: _headers(token),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) return (ok: true, error: null);
    return (ok: false, error: _errorOf(res));
  }

  /// Tandai thread sudah dibaca. [userId] null = thread milik anggota sendiri;
  /// berisi id = staff menandai thread anggota tsb.
  Future<void> markChatRead(String token, {String? userId}) {
    final url = userId == null
        ? '$_baseUrl/chats/read'
        : '$_baseUrl/chats/${Uri.encodeComponent(userId)}/read';
    return _client
        .post(Uri.parse(url), headers: _headers(token))
        .timeout(_timeout);
  }

  /// Kirim pertanyaan ke asisten AI PAMAS di server (mengembalikan `null`
  /// bila kunci AI server belum dikonfigurasi sehingga UI memakai AI lokal).
  Future<String?> askAiAssistant({
    required String message,
    String? token,
  }) async {
    try {
      final res = await _client
          .post(
            Uri.parse('$_baseUrl/ai/chat'),
            headers: _headers(token),
            body: jsonEncode({'message': message}),
          )
          .timeout(_timeout);
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data is Map && data['reply'] is String) {
        final reply = (data['reply'] as String).trim();
        return reply.isEmpty ? null : reply;
      }
      return null;
    } on Object {
      return null;
    }
  }

  String _errorOf(http.Response res) {
    try {
      final d = jsonDecode(res.body);
      if (d is Map && d['error'] is String) return d['error'] as String;
    } catch (_) {}
    return 'http_${res.statusCode}';
  }
}
