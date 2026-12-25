import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/doc_picker.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/services/realtime_events.dart';
import 'package:sambung_app/services/session_storage.dart';
import 'package:sambung_app/services/user_api_service.dart';
import 'package:sambung_app/services/whatsapp_bot_otp_service.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// State aplikasi (in-memory) untuk prototipe: anggota, lowongan, sesi login.
///
/// Saat backend tersedia, ganti isi method di sini dengan pemanggilan API —
/// widget cukup membaca/menulis lewat [PortalScope].
class PortalStore extends ChangeNotifier {
  PortalStore({
    OtpService? otpService,
    UserApiService? userApi,
    bool? seedDemo,
    SessionStorage? sessionStorage,
    DateTime Function()? clock,
  }) : otpService = otpService ?? _defaultOtpService(),
       userApi = userApi ?? _defaultUserApi(),
       seedDemo = seedDemo ?? (userApi == null && pamasApiBaseUrl.isEmpty),
       _sessionStorage = sessionStorage ?? SessionStorage.platformDefault(),
       _clock = clock ?? DateTime.now {
    if (this.seedDemo) {
      _users.addAll(sampleUsers);
      _jobs.addAll(sampleJobs);
      _companies.addAll(sampleCompanies);
      _trainings.addAll(sampleTrainings);
      for (final u in sampleUsers) {
        _passwords[u.id] = 'pamas123';
      }
      _posts.addAll(samplePosts);
      _reports.addAll(sampleReports);
      _notifications.addAll(sampleNotifications);
    }
    sessionRestored = this.userApi != null
        ? _restoreSession().whenComplete(() {
            if (_disposed) return;
            // Sesi yang berhasil dipulihkan sudah memuat datanya lewat
            // signIn(); tamu cukup mengambil jumlah untuk halaman informasi.
            if (_currentUser == null) {
              unawaited(refreshUsersFromServer());
              unawaited(refreshPortalFromServer());
            }
            _startRealtime();
          })
        : Future<void>.value();
  }

  /// Selesai saat sesi tersimpan di perangkat sudah dicek (dipakai test).
  late final Future<void> sessionRestored;

  /// Server OTP sungguhan bila aplikasi di-build dengan
  /// `--dart-define=PAMAS_API_BASE_URL=...`; selain itu mode demo.
  static OtpService _defaultOtpService() => pamasApiBaseUrl.isEmpty
      ? MockOtpService()
      : WhatsAppBotOtpService(baseUrl: pamasApiBaseUrl);

  static UserApiService? _defaultUserApi() =>
      pamasApiBaseUrl.isEmpty ? null : UserApiService(baseUrl: pamasApiBaseUrl);

  final OtpService otpService;
  final UserApiService? userApi;
  final bool seedDemo;
  final SessionStorage _sessionStorage;
  final DateTime Function() _clock;
  Timer? _sessionTimer;
  RealtimeSubscription? _realtimeSub;
  Timer? _realtimePortalTimer;
  Timer? _realtimeUsersTimer;
  Timer? _versionTimer;
  Timer? _clockTimer;
  int? _lastPortalVersion;
  int? _lastUsersVersion;
  bool _pollingVersion = false;
  bool _refreshingPortal = false;
  bool _pendingPortalRefresh = false;

  /// Selesai saat rangkaian muat-ulang portal (termasuk antreannya) tuntas.
  Completer<void>? _portalIdle;

  /// Benar selama data pertama sesi (isi portal & akun) sedang diunduh
  /// setelah login. Isi portal khusus anggota, jadi sebelum unduhan selesai
  /// daftar masih kosong; UI menampilkan layar memuat, bukan "data hilang".
  bool get isLoadingSessionData => _loadingSessionData;
  bool _loadingSessionData = false;
  bool _refreshingUsers = false;
  bool _disposed = false;

  /// `true` setelah sesi web habis (24 jam) dan pengguna dikeluarkan.
  bool sessionExpired = false;

  final List<PortalUser> _users = [];
  final List<JobItem> _jobs = [];
  final Map<String, String> _passwords = {};
  PortalUser? _currentUser;
  String? _authToken;
  int _idCounter = 0;

  PortalUser? get currentUser => _currentUser;
  String? get authToken => _authToken;
  List<PortalUser> get users => List.unmodifiable(_users);

  /// Semua lowongan (diunggah admin, sudah resmi).
  List<JobItem> get jobs => List.unmodifiable(_jobs);

  String _nextId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

  // ---------------------------------------------------------------- Sesi

  /// Cari anggota terdaftar berdasarkan email atau nomor WhatsApp.
  PortalUser? findUserByContact(OtpChannel channel, String contact) {
    final input = contact.trim().toLowerCase();
    for (final user in _users) {
      final match = switch (channel) {
        OtpChannel.email => user.email.toLowerCase() == input,
        OtpChannel.whatsapp =>
          normalizePhone(user.whatsapp) == normalizePhone(input),
      };
      if (match) return user;
    }
    return null;
  }

  /// Cari anggota dengan input bebas (email jika mengandung '@', atau nomor WA).
  PortalUser? findUserByIdentifier(String identifier) {
    final raw = identifier.trim();
    if (raw.isEmpty) return null;
    if (raw.contains('@')) return findUserByContact(OtpChannel.email, raw);
    return findUserByContact(OtpChannel.whatsapp, raw) ??
        findUserByContact(OtpChannel.email, raw);
  }

  bool get isGuest => _currentUser == null;

  int? _publicJobCount;
  int? _publicPostCount;

  /// Jumlah lowongan/kabar untuk halaman informasi. Pengunjung yang belum
  /// login tidak menerima isi portal dari server, hanya jumlahnya.
  int get publicJobCount => _publicJobCount ?? _jobs.length;
  int get publicPostCount => _publicPostCount ?? _posts.length;

  void signIn(PortalUser user) {
    final wasSignedIn = _currentUser != null;
    _currentUser = user;
    _resetPersonalData(user);
    notifyListeners();
    // Isi portal hanya dikirim server untuk sesi yang login: begitu masuk
    // (login, daftar akun baru, atau sesi tersimpan), muat ulang dengan token
    // supaya Beranda/lowongan tidak tertinggal kosong dari mode tamu.
    if (!wasSignedIn && _authToken != null && userApi != null) {
      unawaited(_loadSessionData());
    }
  }

  Future<void> _loadSessionData() async {
    _loadingSessionData = true;
    notifyListeners();
    try {
      await Future.wait([
        refreshUsersFromServer(),
        refreshPortalFromServer(),
      ]).timeout(const Duration(seconds: 20));
    } on Object {
      // Jaringan lambat/putus: tampilkan portal apa adanya; sinkron realtime
      // akan melengkapi datanya begitu server terjangkau lagi.
    }
    if (_disposed || !_loadingSessionData) return;
    _loadingSessionData = false;
    notifyListeners();
  }

  void signOut() {
    final token = _authToken;
    final api = userApi;
    if (token != null && api != null) {
      unawaited(api.logout(token).catchError((_) {}));
    }
    _endSession();
    _loadingSessionData = false;
    _currentUser = null;
    if (!seedDemo) _users.clear();
    _trainingSubmissions.clear();
    _trainingProgress.clear();
    _registeredTrainingIds.clear();
    _resetPersonalData(null);
    notifyListeners();
  }

  // ------------------------------------------------- Sesi di perangkat

  /// Simpan sesi setelah login/daftar berhasil. Web: keluar otomatis saat
  /// [expiresAt] (24 jam). Aplikasi HP: [expiresAt] kosong, tetap masuk
  /// sampai Keluar.
  void _startSession(String token, PortalUser user, DateTime? expiresAt) {
    _authToken = token;
    sessionExpired = false;
    _scheduleExpiry(expiresAt);
    unawaited(
      _sessionStorage
          .save(StoredSession(token: token, user: user, expiresAt: expiresAt))
          .catchError((_) {}),
    );
  }

  void _endSession() {
    _sessionTimer?.cancel();
    _sessionTimer = null;
    _authToken = null;
    unawaited(_sessionStorage.clear().catchError((_) {}));
  }

  void _scheduleExpiry(DateTime? expiresAt) {
    _sessionTimer?.cancel();
    _sessionTimer = null;
    if (expiresAt == null) return;
    final left = expiresAt.difference(_clock());
    _sessionTimer = Timer(left.isNegative ? Duration.zero : left, () {
      if (_currentUser == null) return;
      sessionExpired = true;
      signOut();
    });
  }

  /// Saat aplikasi dibuka: pakai sesi tersimpan bila masih berlaku.
  Future<void> _restoreSession() async {
    final api = userApi;
    StoredSession? saved;
    try {
      saved = await _sessionStorage.load();
    } on Object {
      return;
    }
    if (api == null || saved == null) return;
    if (saved.isExpired(_clock())) {
      sessionExpired = true;
      await _sessionStorage.clear().catchError((_) {});
      return;
    }

    // Pulihkan sesi lokal seketika agar reload web tidak sempat menampilkan
    // layar tamu/login, lalu validasi token di latar ke /api/auth/me.
    _authToken = saved.token;
    _scheduleExpiry(saved.expiresAt);
    final savedIdx = _users.indexWhere((u) => u.id == saved!.user.id);
    if (savedIdx >= 0) {
      _users[savedIdx] = saved.user;
    } else {
      _users.add(saved.user);
    }
    signIn(saved.user);

    try {
      final me = await api.fetchMe(saved.token);
      if (_disposed) return;
      if (me.unauthorized || me.user == null) {
        if (_authToken == saved.token) {
          signOut();
        }
        return;
      }
      final fresh = me.user!;
      if (_authToken == saved.token) {
        final idx = _users.indexWhere((u) => u.id == fresh.id);
        if (idx >= 0) {
          _users[idx] = fresh;
        } else {
          _users.add(fresh);
        }
        _currentUser = fresh;
        _resetPersonalData(fresh);
        unawaited(
          _sessionStorage
              .save(
                StoredSession(
                  token: saved.token,
                  user: fresh,
                  expiresAt: saved.expiresAt,
                ),
              )
              .catchError((_) {}),
        );
        notifyListeners();
      }
    } on Object {
      // Server tidak terjangkau sementara: pertahankan sesi lokal.
    }
  }

  void _startRealtime() {
    final api = userApi;
    if (_disposed || api == null || _realtimeSub != null) return;
    _realtimeSub = subscribeRealtime(
      baseUrl: api.baseUrl,
      client: api.client,
      onScope: _onRealtimeScope,
    );
    _versionTimer?.cancel();
    _versionTimer = Timer.periodic(
      const Duration(seconds: 4),
      (_) => unawaited(_pollVersion()),
    );
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_disposed) return;
      if (_posts.isNotEmpty ||
          _jobs.isNotEmpty ||
          _notifications.isNotEmpty ||
          _chats.isNotEmpty) {
        notifyListeners();
      }
    });
  }

  Future<void> _pollVersion() async {
    final api = userApi;
    if (_disposed || api == null || _pollingVersion) return;
    _pollingVersion = true;
    try {
      final v = await api.fetchVersion();
      if (_disposed) return;
      if (v == null) {
        // Endpoint tidak tersedia (mis. MockClient di test): hentikan polling.
        _versionTimer?.cancel();
        _versionTimer = null;
        _clockTimer?.cancel();
        _clockTimer = null;
        return;
      }
      if (_lastPortalVersion == null || _lastUsersVersion == null) {
        _lastPortalVersion = v.portalVersion;
        _lastUsersVersion = v.usersVersion;
        return;
      }
      if (v.portalVersion != _lastPortalVersion) {
        _lastPortalVersion = v.portalVersion;
        unawaited(refreshPortalFromServer());
      }
      if (v.usersVersion != _lastUsersVersion) {
        _lastUsersVersion = v.usersVersion;
        unawaited(refreshUsersFromServer());
      }
    } on Object {
      // Abaikan jika server sementara tidak terjangkau.
    } finally {
      _pollingVersion = false;
    }
  }

  void _onRealtimeScope(String scope) {
    if (_disposed) return;
    if (scope == 'portal' || scope == 'all') {
      if (_lastPortalVersion != null) {
        _lastPortalVersion = _lastPortalVersion! + 1;
      }
      _realtimePortalTimer?.cancel();
      _realtimePortalTimer = Timer(
        const Duration(milliseconds: 250),
        () => unawaited(refreshPortalFromServer()),
      );
    }
    if (scope == 'users' || scope == 'all') {
      if (_lastUsersVersion != null) _lastUsersVersion = _lastUsersVersion! + 1;
      _realtimeUsersTimer?.cancel();
      _realtimeUsersTimer = Timer(
        const Duration(milliseconds: 250),
        () => unawaited(refreshUsersFromServer()),
      );
    }
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sessionTimer?.cancel();
    _realtimePortalTimer?.cancel();
    _realtimeUsersTimer?.cancel();
    _versionTimer?.cancel();
    _versionTimer = null;
    _clockTimer?.cancel();
    _clockTimer = null;
    _realtimeSub?.close();
    _realtimeSub = null;
    super.dispose();
  }

  String? _takeOtpProof() {
    final service = otpService;
    return service is WhatsAppBotOtpService ? service.takeOtpProof() : null;
  }

  /// Muat ulang daftar anggota (atau semua akun bila admin/staff) dari server.
  Future<void> refreshUsersFromServer() async {
    final api = userApi;
    final token = _authToken;
    if (_disposed || api == null || token == null || _refreshingUsers) return;
    _refreshingUsers = true;
    final wasAwaiting = _currentUser?.isAwaitingVerification ?? false;
    try {
      if (_currentUser != null) {
        final me = await api.fetchMe(token);
        if (_disposed) return;
        if (me.unauthorized) {
          signOut();
          return;
        }
        if (me.user != null) {
          _currentUser = me.user;
          final meIdx = _users.indexWhere((u) => u.id == me.user!.id);
          if (meIdx >= 0) {
            _users[meIdx] = me.user!;
          } else {
            _users.add(me.user!);
          }
        }
      }
      final remote = await api.fetchUsers(token: token);
      if (_disposed) return;
      if (_currentUser?.canModerate ?? false) {
        _users
          ..clear()
          ..addAll(remote);
      } else if (!seedDemo && _currentUser == null) {
        _users
          ..clear()
          ..addAll(remote);
      } else {
        for (final item in remote) {
          final idx = _users.indexWhere((u) => u.id == item.id);
          if (idx >= 0) {
            final local = _users[idx];
            _users[idx] = item.copyWith(
              email: item.email.isEmpty ? local.email : item.email,
              whatsapp: item.whatsapp.isEmpty ? local.whatsapp : item.whatsapp,
            );
          } else {
            _users.add(item);
          }
        }
      }
      if (_currentUser != null) {
        final refreshedMe = userById(_currentUser!.id);
        if (refreshedMe != null && !_currentUser!.canModerate) {
          _currentUser = refreshedMe.copyWith(
            email: refreshedMe.email.isEmpty
                ? _currentUser!.email
                : refreshedMe.email,
            whatsapp: refreshedMe.whatsapp.isEmpty
                ? _currentUser!.whatsapp
                : refreshedMe.whatsapp,
          );
        }
      }
      notifyListeners();
    } on Object {
      // Abaikan jika server sementara tidak terjangkau.
    } finally {
      _refreshingUsers = false;
    }
    // Baru saja di-ACC staff: isi portal (yang tadinya dikunci) langsung dimuat.
    final me = _currentUser;
    if (wasAwaiting && me != null && !me.isAwaitingVerification && !_disposed) {
      unawaited(_loadSessionData());
    }
  }

  /// Cek ulang status pendaftaran ke server (tombol "Cek status").
  Future<void> checkVerificationStatus() => refreshUsersFromServer();

  /// Staff/admin menolak pendaftaran dan menandai data yang kurang / salah
  /// (kunci [registrationIssueLabels]) beserta catatan. Mengembalikan pesan
  /// galat, atau `null` bila berhasil.
  Future<String?> rejectRegistration(
    String userId, {
    required List<String> issues,
    String note = '',
  }) async {
    final target = userById(userId);
    final me = _currentUser;
    if (target == null || me == null || !me.canModerate) {
      return 'Tidak bisa menolak pendaftaran ini.';
    }
    if (target.role != UserRole.anggota ||
        target.status != AccountStatus.pending) {
      return 'Hanya pendaftar yang menunggu verifikasi yang bisa ditolak.';
    }
    final cleanIssues = [
      for (final k in issues)
        if (registrationIssueLabels.containsKey(k)) k,
    ];
    if (cleanIssues.isEmpty && note.trim().isEmpty) {
      return 'Tandai data yang kurang/salah atau tulis catatan.';
    }
    final updated = target.copyWith(
      status: AccountStatus.rejected,
      reviewIssues: cleanIssues,
      reviewNote: note.trim(),
    );
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      final saved = await api.updateUserByAdmin(token, updated);
      if (saved == null) return 'Gagal menolak pendaftaran. Coba lagi.';
      _replaceUser(saved);
    } else {
      _replaceUser(updated);
    }
    return null;
  }

  /// Pendaftar yang ditolak memperbaiki data pendaftarannya lalu mengajukan
  /// ulang; status kembali menunggu verifikasi staff.
  Future<String?> resubmitRegistration(PortalUser fixed) async {
    final me = _currentUser;
    if (me == null || me.status != AccountStatus.rejected) {
      return 'Pendaftaran ini tidak sedang ditolak.';
    }
    final next = me.copyWith(
      name: fixed.name,
      gender: fixed.gender,
      birthPlace: fixed.birthPlace,
      birthDate: fixed.birthDate,
      city: fixed.city,
      nik: fixed.nik,
      university: fixed.university,
      educationLevel: fixed.educationLevel,
      major: fixed.major,
      graduationYear: fixed.graduationYear,
      degrees: fixed.degrees,
    );
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      final saved = await api.resubmitRegistration(token, next);
      if (saved == null) return 'Gagal mengirim perbaikan. Coba lagi.';
      _replaceUser(saved);
      _currentUser = saved;
    } else {
      final pending = next.copyWith(
        status: AccountStatus.pending,
        reviewIssues: const [],
        reviewNote: '',
      );
      _replaceUser(pending);
      _currentUser = pending;
      for (final mod in _users.where((u) => u.canModerate)) {
        _notify(
          mod.id,
          NotificationType.moderation,
          '${pending.name} memperbaiki data pendaftaran dan mengajukan ulang '
          'verifikasi.',
        );
      }
    }
    notifyListeners();
    return null;
  }

  /// Satu pintu masuk: email atau nomor WhatsApp + kata sandi, lalu
  /// verifikasi OTP ke nomor WhatsApp akun.
  ///
  /// Panggilan pertama ([otpVerified] = false) memeriksa kata sandi. Bila
  /// benar dan akun punya nomor WhatsApp, hasilnya berisi `otpPhone`:
  /// aplikasi meminta kode OTP ke nomor itu, lalu memanggil lagi dengan
  /// [otpVerified] = true (bukti OTP dari server ikut dikirim) untuk masuk.
  Future<({PortalUser? user, String? error, String? otpPhone})>
  signInWithPassword({
    required String identifier,
    required String password,
    bool otpVerified = false,
  }) async {
    const wrong = 'Email / nomor WhatsApp atau kata sandi salah.';
    const banned = 'Akun diblokir. Hubungi admin PAMAS.';
    final contact = identifier.trim();
    final api = userApi;
    if (api != null) {
      try {
        final result = await api.loginWithPassword(
          contact: contact,
          password: password,
          otpProof: otpVerified ? _takeOtpProof() : null,
        );
        if (result.user != null && result.token != null) {
          _startSession(result.token!, result.user!, result.expiresAt);
          final idx = _users.indexWhere((u) => u.id == result.user!.id);
          if (idx >= 0) {
            _users[idx] = result.user!;
          } else {
            _users.add(result.user!);
          }
          signIn(result.user!);
          return (user: result.user, error: null, otpPhone: null);
        }
        if (result.error == 'otp_required' && result.otpPhone != null) {
          return (
            user: null,
            error: otpVerified ? 'Verifikasi OTP gagal. Coba lagi.' : null,
            otpPhone: otpVerified ? null : result.otpPhone,
          );
        }
        return (
          user: null,
          error: switch (result.error) {
            'banned' => banned,
            'rate_limited' => 'Terlalu banyak percobaan. Coba lagi nanti.',
            _ => wrong,
          },
          otpPhone: null,
        );
      } on Object {
        return (
          user: null,
          error: 'Server tidak dapat dihubungi. Coba beberapa saat lagi.',
          otpPhone: null,
        );
      }
    }

    // Mode demo (tanpa server): sandi diperiksa di perangkat.
    final user = findUserByIdentifier(contact);
    final expected = user != null ? (_passwords[user.id] ?? 'pamas123') : null;
    if (user == null || expected != password) {
      return (user: null, error: wrong, otpPhone: null);
    }
    if (!user.isActive) return (user: null, error: banned, otpPhone: null);
    final phone = normalizePhone(user.whatsapp);
    if (!otpVerified && phone.isNotEmpty) {
      return (user: null, error: null, otpPhone: phone);
    }
    signIn(user);
    return (user: user, error: null, otpPhone: null);
  }

  /// Setel ulang kata sandi akun memakai verifikasi OTP WhatsApp ("PAMAS").
  Future<({bool ok, String? error})> resetPasswordWithOtp({
    required String phone,
    required String newPassword,
  }) async {
    if (newPassword.length < 8) {
      return (ok: false, error: 'Kata sandi minimal 8 karakter.');
    }
    final normalized = normalizePhone(phone);
    final api = userApi;
    if (api != null) {
      try {
        final res = await api.resetPassword(
          phone: normalized,
          newPassword: newPassword,
          otpProof: _takeOtpProof(),
        );
        if (res.ok) {
          final existing = findUserByContact(OtpChannel.whatsapp, normalized);
          if (existing != null) _passwords[existing.id] = newPassword;
          return (ok: true, error: null);
        }
        return (
          ok: false,
          error: switch (res.error) {
            'user_not_found' => 'Nomor WhatsApp belum terdaftar.',
            'banned' => 'Akun diblokir. Hubungi admin PAMAS.',
            'otp_required' => 'Verifikasi OTP WhatsApp diperlukan.',
            'rate_limited' => 'Terlalu banyak percobaan. Coba lagi nanti.',
            _ => 'Gagal menyetel ulang kata sandi.',
          },
        );
      } on Object {
        return (
          ok: false,
          error: 'Server tidak dapat dihubungi. Coba beberapa saat lagi.',
        );
      }
    }

    final existing = findUserByContact(OtpChannel.whatsapp, normalized);
    if (existing == null) {
      return (ok: false, error: 'Nomor WhatsApp belum terdaftar.');
    }
    if (!existing.isActive) {
      return (ok: false, error: 'Akun diblokir. Hubungi admin PAMAS.');
    }
    _passwords[existing.id] = newPassword;
    return (ok: true, error: null);
  }

  /// Muat ulang lowongan, postingan, laporan, lamaran, & notifikasi dari server.
  Future<void> refreshPortalFromServer() async {
    final api = userApi;
    if (_disposed || api == null) return;
    if (_refreshingPortal) {
      _pendingPortalRefresh = true;
      return _portalIdle?.future ?? Future<void>.value();
    }
    _refreshingPortal = true;
    _pendingPortalRefresh = false;
    final idle = _portalIdle ??= Completer<void>();
    try {
      final snap = await api.fetchPortal(token: _authToken);
      if (_disposed) return;
      _publicJobCount = snap.publicJobCount;
      _publicPostCount = snap.publicPostCount;
      final localMediaById = {
        for (final p in _posts)
          if (p.media.any((m) => m.bytes != null || m.path != null))
            p.id: p.media,
      };
      _jobs
        ..clear()
        ..addAll(snap.jobs);
      _companies
        ..clear()
        ..addAll(snap.companies);
      _trainings
        ..clear()
        ..addAll(snap.trainings);
      _posts
        ..clear()
        ..addAll(
          snap.posts.map((p) {
            final localMedia = localMediaById[p.id];
            if (p.media.isEmpty && localMedia != null) {
              return FeedPost(
                id: p.id,
                authorId: p.authorId,
                authorName: p.authorName,
                content: p.content,
                createdAgo: p.createdAgo,
                createdAtMs: p.createdAtMs,
                category: p.category,
                likedBy: p.likedBy,
                comments: p.comments,
                media: localMedia,
              );
            }
            return p;
          }),
        );
      if (_currentUser?.canModerate ?? false) {
        _reports
          ..clear()
          ..addAll(snap.reports);
      }
      if (_authToken != null && _currentUser != null) {
        final liveJobIds = {for (final j in snap.jobs) j.id};
        final liveApps = [
          for (final a in snap.applications)
            if (liveJobIds.contains(a.job.id)) a,
        ];
        savedJobIds
          ..clear()
          ..addAll(snap.savedJobIds.where(liveJobIds.contains));
        applications
          ..clear()
          ..addAll(liveApps);
        appliedJobIds
          ..clear()
          ..addAll(liveApps.map((a) => a.job.id));
        _notifications
          ..removeWhere((n) => n.userId == _currentUser!.id)
          ..insertAll(0, snap.notifications);
        _chats
          ..clear()
          ..addAll(snap.chats);
        if (_currentUser?.canModerate ?? false) {
          _cancellations
            ..clear()
            ..addAll(snap.cancellations);
          _activityLog
            ..clear()
            ..addAll(snap.activityLog);
        }
        _trainingSubmissions
          ..clear()
          ..addAll(snap.trainingSubmissions);
        _trainingProgress.clear();
        for (final entry in snap.trainingProgress.entries) {
          _trainingProgress[entry.key] = Set<String>.from(entry.value);
        }
        _registeredTrainingIds
          ..clear()
          ..addAll(snap.registeredTrainingIds);
      }
      notifyListeners();
    } on Object {
      // Abaikan jika server sementara tidak terjangkau.
    } finally {
      _refreshingPortal = false;
      if (_pendingPortalRefresh && !_disposed) {
        _pendingPortalRefresh = false;
        unawaited(refreshPortalFromServer());
      } else {
        _portalIdle = null;
        idle.complete();
      }
    }
    return idle.future;
  }

  /// Pendaftaran anggota baru yang otomatis tersimpan di server bila aktif.
  Future<PortalUser?> registerMemberWithServer(
    PortalUser draft, {
    required OtpChannel channel,
    String? password,
  }) async {
    final api = userApi;
    if (api == null) return registerMember(draft, password: password);
    try {
      final result = await api.register(
        draft: draft,
        channel: channel,
        otpProof: _takeOtpProof(),
        password: password,
      );
      if (result == null) return null;
      _startSession(result.token, result.user, result.expiresAt);
      _users.add(result.user);
      if (password != null && password.isNotEmpty) {
        _passwords[result.user.id] = password;
      }
      notifyListeners();
      return result.user;
    } on Object {
      return null;
    }
  }

  // --------------------------------------------- Data pribadi (perlu login)

  // Set & list ini dimutasi (bukan diganti) supaya halaman yang sedang
  // terbuka tetap memegang referensi yang sama.
  final Set<String> savedJobIds = {};
  final Set<String> appliedJobIds = {};
  final List<ApplicationItem> applications = [];

  /// Demo: akun Andi punya satu lamaran & satu loker tersimpan (hanya mode demo).
  void _resetPersonalData(PortalUser? user) {
    savedJobIds.clear();
    appliedJobIds.clear();
    applications.clear();
    _chats.clear();
    _cancellations.clear();
    _activityLog.clear();
    _registeredTrainingIds.clear();
    if (seedDemo && user?.id == 'u-andi' && sampleJobs.length > 1) {
      savedJobIds.add('job-1');
      applications.add(
        ApplicationItem(
          job: sampleJobs[1],
          status: 'Review HR',
          appliedAt: 'Dikirim 2 hari lalu',
          stepIndex: 1,
        ),
      );
      appliedJobIds.add(sampleJobs[1].id);
    }
  }

  void toggleSave(String jobId) {
    if (!savedJobIds.add(jobId)) savedJobIds.remove(jobId);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.toggleSaveJob(token, jobId).catchError((_) {}));
    }
  }

  /// Melamar lowongan, dengan surat lamaran (PDF) opsional.
  ///
  /// Mengembalikan `ok=false` beserta `error`:
  /// - `forbidden`  : akun belum boleh melamar
  /// - `closed`     : masa pendaftaran sudah ditutup
  /// - `already_applied` : sudah pernah melamar
  Future<({bool ok, String? error})> applyJob(
    JobItem job, {
    PickedDocumentFile? coverLetter,
  }) async {
    if (!(_currentUser?.canParticipate ?? false)) {
      return (ok: false, error: 'forbidden');
    }
    if (job.isClosed) return (ok: false, error: 'closed');
    if (appliedJobIds.contains(job.id)) {
      return (ok: false, error: 'already_applied');
    }

    final api = userApi;
    final token = _authToken;

    // Online: tunggu server agar error (closed/already) tertangani akurat.
    if (api != null && token != null) {
      final res = await api.applyJob(
        token,
        job.id,
        coverLetter: coverLetter == null
            ? null
            : {
                'data': base64Encode(coverLetter.bytes),
                'name': coverLetter.name,
                'mimeType': coverLetter.mimeType,
              },
      );
      if (!res.ok) return res;
    }

    appliedJobIds.add(job.id);
    applications.insert(
      0,
      ApplicationItem(
        job: job,
        status: 'Terkirim',
        appliedAt: 'Baru saja',
        stepIndex: 0,
        appliedAtMs: DateTime.now().millisecondsSinceEpoch,
        coverLetterName: coverLetter?.name ?? '',
      ),
    );
    notifyListeners();
    return (ok: true, error: null);
  }

  /// Ambil lampiran surat lamaran seorang pelamar (khusus admin/staff).
  Future<({String data, String name, String mimeType})?>
  fetchApplicantCoverLetter(String userId, String jobId) async {
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) return null;
    return api.fetchApplicantCoverLetter(token, userId, jobId);
  }

  Future<bool> withdrawApplication(String jobId, String reason) async {
    ApplicationItem? application;
    for (final item in applications) {
      if (item.job.id == jobId) {
        application = item;
        break;
      }
    }
    if (application == null) return false;
    if (reason.trim().isEmpty) return false;
    if (application.appliedAtMs > 0 &&
        DateTime.now().millisecondsSinceEpoch - application.appliedAtMs >=
            const Duration(hours: 24).inMilliseconds) {
      return false;
    }
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) {
      applications.removeWhere((item) => item.job.id == jobId);
      appliedJobIds.remove(jobId);
      notifyListeners();
      return true;
    }
    final ok = await api.withdrawApplication(token, jobId, reason);
    if (ok) await refreshPortalFromServer();
    return ok;
  }

  /// Pelamar mengonfirmasi tahap lamarannya sendiri: maju ke tahap
  /// [applicationStages] berikutnya (boleh melompati), "Diterima" setelah
  /// wawancara, atau "Tidak diterima" di tahap mana pun. Mengembalikan pesan
  /// galat, atau `null` bila berhasil.
  Future<String?> updateMyApplicationStatus(String jobId, String status) async {
    final index = applications.indexWhere((item) => item.job.id == jobId);
    if (index < 0) return 'Lamaran tidak ditemukan.';
    final application = applications[index];
    if (application.isFinal) return 'Hasil lamaran ini sudah final.';
    final step = application.stepIndex;
    final target = applicationStages.indexOf(status);
    final ({String status, int step})? next;
    if (target >= 0) {
      next = target > step ? (status: status, step: target) : null;
    } else if (status == 'Diterima') {
      next = step >= 2 ? (status: 'Diterima', step: 3) : null;
    } else if (status == 'Tidak diterima' || status == 'Ditolak') {
      next = (status: 'Ditolak', step: step);
    } else {
      next = null;
    }
    if (next == null) return 'Tahap ini tidak bisa dipilih.';

    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      final ok = await api.updateMyApplicationStatus(token, jobId, status);
      if (!ok) return 'Gagal memperbarui tahap lamaran. Coba lagi.';
    }
    final i = applications.indexWhere((item) => item.job.id == jobId);
    if (i >= 0) {
      applications[i] = ApplicationItem(
        job: application.job,
        status: next.status,
        appliedAt: application.appliedAt,
        stepIndex: next.step,
        appliedAtMs: application.appliedAtMs,
        coverLetterName: application.coverLetterName,
      );
      notifyListeners();
    }
    if (api != null && token != null) unawaited(refreshPortalFromServer());
    return null;
  }

  // ------------------------------------------------------------ Lowongan

  /// Lowongan diunggah admin atau staff, langsung resmi tayang.
  JobItem? postJob(JobDraft draft) {
    if (!(_currentUser?.canModerate ?? false)) return null;
    final job = draft.toJob(
      id: _nextId('job'),
      postedAgo: 'Baru saja',
      postedAtMs: _nowMs(),
    );
    _jobs.insert(0, job);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      // Server yang mengirim notifikasi lowongan baru ke anggota.
      unawaited(api.createJob(token, job).catchError((_) {}));
    } else {
      _notifyNewJob(job);
    }
    return job;
  }

  /// Mode demo: kabari anggota aktif; yang cocok syarat utama dapat pesan khusus.
  void _notifyNewJob(JobItem job) {
    final label = job.company.isEmpty
        ? job.title
        : '${job.title} di ${job.company}';
    for (final u in List.of(_users)) {
      if (u.role != UserRole.anggota || u.status != AccountStatus.active) {
        continue;
      }
      _notify(
        u.id,
        NotificationType.announcement,
        job.matchFor(u).isMatch
            ? 'Lowongan cocok untukmu: $label. Sesuai jenjang & jurusanmu, '
                  'cek sekarang!'
            : 'Lowongan baru: $label.',
        jobId: job.id,
      );
    }
  }

  // "userId:jobId" yang sudah dicatat dilihat (hindari kirim ulang).
  final Set<String> _viewedJobIds = {};
  // Mode demo: jobId -> anggota yang pernah membuka detailnya.
  final Map<String, Set<String>> _localJobViews = {};

  /// Catat anggota membuka detail lowongan (staff/admin tidak dihitung).
  void recordJobView(String jobId) {
    final me = _currentUser;
    if (me == null || me.role != UserRole.anggota) return;
    if (!_viewedJobIds.add('${me.id}:$jobId')) return;
    _localJobViews.putIfAbsent(jobId, () => {}).add(me.id);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.recordJobView(token, jobId).catchError((_) {}));
    }
  }

  /// Statistik per lowongan untuk staff/admin: dilihat, disimpan, pelamar
  /// per tahap, dan jumlah anggota yang cocok dengan syarat utama.
  Future<List<JobStat>> fetchJobStats() async {
    if (!(_currentUser?.canModerate ?? false)) return const [];
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      try {
        return await api.fetchJobStats(token);
      } on Object {
        return const [];
      }
    }
    // Mode demo: hitung dari data lokal.
    final members = _users.where(
      (u) => u.role == UserRole.anggota && u.status == AccountStatus.active,
    );
    return [
      for (final job in _jobs)
        () {
          final apps = applications.where((a) => a.job.id == job.id).toList();
          final stages = <String, int>{
            for (final s in [...applicationStages, 'Diterima', 'Ditolak']) s: 0,
          };
          for (final a in apps) {
            final key = stages.containsKey(a.status) ? a.status : 'Terkirim';
            stages[key] = stages[key]! + 1;
          }
          return JobStat(
            jobId: job.id,
            title: job.title,
            company: job.company,
            postedAtMs: job.postedAtMs,
            deadlineMs: job.deadlineMs,
            views: _localJobViews[job.id]?.length ?? 0,
            saves: savedJobIds.contains(job.id) ? 1 : 0,
            applicants: apps.length,
            eligible: members.where((u) => job.matchFor(u).isMatch).length,
            stages: stages,
          );
        }(),
    ];
  }

  void updateJob(JobItem updated) {
    if (!(_currentUser?.canModerate ?? false)) return;
    _updateJob(updated.id, (_) => updated);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateJob(token, updated).catchError((_) {}));
    }
  }

  void deleteJob(String jobId) {
    if (!(_currentUser?.canModerate ?? false)) return;
    _jobs.removeWhere((j) => j.id == jobId);
    applications.removeWhere((a) => a.job.id == jobId);
    appliedJobIds.remove(jobId);
    savedJobIds.remove(jobId);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.deleteJob(token, jobId).catchError((_) {}));
    }
  }

  void _updateJob(String jobId, JobItem Function(JobItem) change) {
    final index = _jobs.indexWhere((j) => j.id == jobId);
    if (index < 0) return;
    _jobs[index] = change(_jobs[index]);
    notifyListeners();
  }

  // ------------------------------------------------ Mitra Perusahaan (MoU)

  final List<CompanyInfo> _companies = [];

  List<CompanyInfo> get companies => List.unmodifiable(_companies);

  CompanyInfo? companyById(String companyId) {
    for (final c in _companies) {
      if (c.id == companyId) return c;
    }
    if (seedDemo) return findCompanyById(companyId);
    return null;
  }

  /// Tambah perusahaan mitra / MoU (khusus admin & staff).
  CompanyInfo? postCompany(CompanyInfo item) {
    if (!(_currentUser?.canModerate ?? false)) return null;
    final created = CompanyInfo(
      id: item.id.isNotEmpty ? item.id : _nextId('pt'),
      name: item.name.trim(),
      industry: item.industry.trim().isEmpty ? 'Umum' : item.industry.trim(),
      location: item.location.trim(),
      address: item.address.trim().isEmpty
          ? item.location.trim()
          : item.address.trim(),
      employeeCount: item.employeeCount.trim().isEmpty
          ? '-'
          : item.employeeCount.trim(),
      foundedYear: item.foundedYear.trim().isEmpty
          ? '-'
          : item.foundedYear.trim(),
      website: item.website.trim().isEmpty ? '-' : item.website.trim(),
      about: item.about.trim(),
      alumniCount: item.alumniCount,
      isOfficialPartner: item.isOfficialPartner,
      badgeLabel: item.badgeLabel.trim().isEmpty
          ? (item.isOfficialPartner ? 'Mitra Resmi MoU' : 'Alumni Referral')
          : item.badgeLabel.trim(),
      mouNumber: item.mouNumber.trim(),
      logoText: item.logoText.trim().isEmpty ? 'PT' : item.logoText.trim(),
      logoSubtext: item.logoSubtext.trim(),
      logoColor: item.logoColor,
      logoImage: item.logoImage.trim(),
    );
    _companies.insert(0, created);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.createCompany(token, created).catchError((_) => null));
    }
    return created;
  }

  void updateCompany(CompanyInfo updated) {
    if (!(_currentUser?.canModerate ?? false)) return;
    final idx = _companies.indexWhere((c) => c.id == updated.id);
    if (idx < 0) return;
    _companies[idx] = updated;
    for (var i = 0; i < _jobs.length; i++) {
      if (_jobs[i].companyId == updated.id) {
        _jobs[i] = _jobs[i].copyWith(
          company: updated.name,
          badgeLabel: updated.badgeLabel,
          logoText: updated.logoText,
          logoSubtext: updated.logoSubtext,
          logoColor: updated.logoColor,
          logoImage: updated.logoImage,
        );
      }
    }
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateCompany(token, updated).catchError((_) => null));
    }
  }

  void deleteCompany(String companyId) {
    if (!(_currentUser?.canModerate ?? false)) return;
    _companies.removeWhere((c) => c.id == companyId);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.deleteCompany(token, companyId).catchError((_) => false));
    }
  }

  // --------------------------------------------------- Kelas Pelatihan

  final List<TrainingItem> _trainings = [];
  final List<TrainingSubmission> _trainingSubmissions = [];
  final Map<String, Set<String>> _trainingProgress = {};

  /// Id pelatihan yang sudah didaftari anggota yang login.
  final Set<String> _registeredTrainingIds = {};

  List<TrainingItem> get trainings => List.unmodifiable(_trainings);

  List<TrainingSubmission> get trainingSubmissions =>
      List.unmodifiable(_trainingSubmissions);

  Set<String> completedModulesFor(String trainingId) =>
      Set.unmodifiable(_trainingProgress[trainingId] ?? const <String>{});

  bool isRegisteredForTraining(String trainingId) =>
      _registeredTrainingIds.contains(trainingId);

  /// Anggota mendaftar ([register]=true) atau membatalkan pendaftaran pelatihan.
  Future<({bool ok, String? error})> registerForTraining(
    String trainingId, {
    bool register = true,
    String reason = '',
  }) async {
    final user = _currentUser;
    if (user == null) return (ok: false, error: 'not_signed_in');
    // Optimistik lokal.
    if (register) {
      _registeredTrainingIds.add(trainingId);
    } else {
      _registeredTrainingIds.remove(trainingId);
    }
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) return (ok: true, error: null);
    final res = await api.registerTraining(
      token,
      trainingId,
      register: register,
      reason: reason,
    );
    if (res.ok) {
      await refreshPortalFromServer();
    } else {
      // Kembalikan state bila gagal.
      if (register) {
        _registeredTrainingIds.remove(trainingId);
      } else {
        _registeredTrainingIds.add(trainingId);
      }
      notifyListeners();
    }
    return res;
  }

  double progressForTraining(TrainingItem item) {
    final modules = item.effectiveModules;
    if (modules.isEmpty) return item.progress;
    final done = completedModulesFor(
      item.id,
    ).where((id) => modules.any((m) => m.id == id)).length;
    if (done > 0) return (done / modules.length).clamp(0.0, 1.0);
    return seedDemo ? item.progress : 0.0;
  }

  TrainingSubmission? mySubmissionFor(String trainingId, String moduleId) {
    final uid = _currentUser?.id;
    if (uid == null) return null;
    for (final s in _trainingSubmissions) {
      if (s.trainingId == trainingId &&
          s.moduleId == moduleId &&
          s.userId == uid) {
        return s;
      }
    }
    return null;
  }

  List<TrainingSubmission> submissionsForTraining(String trainingId) => [
    for (final s in _trainingSubmissions)
      if (s.trainingId == trainingId) s,
  ];

  int pendingSubmissionsCountFor(String trainingId) => _trainingSubmissions
      .where(
        (s) =>
            s.trainingId == trainingId &&
            s.status == TrainingSubmissionStatus.submitted,
      )
      .length;

  /// Tambah kelas pelatihan (khusus admin & staff).
  TrainingItem? postTraining(TrainingItem item) {
    if (!(_currentUser?.canModerate ?? false)) return null;
    final modules = item.effectiveModules;
    final created = TrainingItem(
      id: item.id.isNotEmpty ? item.id : _nextId('tr'),
      category: item.category,
      title: item.title,
      bannerHeadline: item.bannerHeadline.isNotEmpty
          ? item.bannerHeadline
          : item.title,
      instructor: item.instructor,
      duration: item.duration,
      badgeLabel: item.badgeLabel,
      darkBanner: item.darkBanner,
      progress: item.progress,
      lessonsCount: modules.isNotEmpty ? modules.length : item.lessonsCount,
      summary: item.summary,
      syllabus: modules.isNotEmpty
          ? [for (final m in modules) m.title]
          : item.syllabus,
      modules: modules,
      flyerData: item.flyerData,
    );
    _trainings.insert(0, created);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.createTraining(token, created).catchError((_) => null));
    }
    return created;
  }

  void updateTraining(TrainingItem updated) {
    if (!(_currentUser?.canModerate ?? false)) return;
    final index = _trainings.indexWhere((t) => t.id == updated.id);
    if (index < 0) return;
    final modules = updated.effectiveModules;
    final normalized = TrainingItem(
      id: updated.id,
      category: updated.category,
      title: updated.title,
      bannerHeadline: updated.bannerHeadline.isNotEmpty
          ? updated.bannerHeadline
          : updated.title,
      instructor: updated.instructor,
      duration: updated.duration,
      badgeLabel: updated.badgeLabel,
      darkBanner: updated.darkBanner,
      progress: updated.progress,
      lessonsCount: modules.isNotEmpty ? modules.length : updated.lessonsCount,
      summary: updated.summary,
      syllabus: modules.isNotEmpty
          ? [for (final m in modules) m.title]
          : updated.syllabus,
      modules: modules,
      flyerData: updated.flyerData,
    );
    _trainings[index] = normalized;
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateTraining(token, normalized).catchError((_) => null));
    }
  }

  void deleteTraining(String trainingId) {
    if (!(_currentUser?.canModerate ?? false)) return;
    _trainings.removeWhere((t) => t.id == trainingId);
    _trainingSubmissions.removeWhere((s) => s.trainingId == trainingId);
    _trainingProgress.remove(trainingId);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.deleteTraining(token, trainingId).catchError((_) => false));
    }
  }

  Future<bool> toggleModuleCompleted(
    String trainingId,
    String moduleId, {
    required bool completed,
  }) async {
    final user = _currentUser;
    if (user == null) return false;
    final set = _trainingProgress.putIfAbsent(trainingId, () => <String>{});
    if (completed) {
      set.add(moduleId);
    } else {
      set.remove(moduleId);
    }
    notifyListeners();

    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      final serverSet = await api.setTrainingModuleCompleted(
        token,
        trainingId,
        moduleId,
        completed: completed,
      );
      if (serverSet != null && !_disposed) {
        _trainingProgress[trainingId] = serverSet;
        notifyListeners();
      }
    }
    return true;
  }

  Future<String?> submitTrainingTask({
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
    final user = _currentUser;
    if (user == null || !user.isActive) {
      return 'Akun harus masuk & terverifikasi untuk mengumpulkan tugas.';
    }
    if (note.trim().isEmpty &&
        linkUrl.trim().isEmpty &&
        fileData.isEmpty &&
        !keepExistingFile) {
      return 'Isi catatan, tautan, atau unggah berkas tugas terlebih dahulu.';
    }
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      final res = await api.submitTrainingTask(
        token,
        trainingId: trainingId,
        moduleId: moduleId,
        note: note,
        linkUrl: linkUrl,
        fileName: fileName,
        mimeType: mimeType,
        sizeBytes: sizeBytes,
        fileData: fileData,
        keepExistingFile: keepExistingFile,
      );
      if (res.error != null || res.submission == null) {
        return res.error == 'file_too_large'
            ? 'Ukuran berkas melebihi batas maksimal 1,5 MB.'
            : 'Gagal mengirim tugas ke server.';
      }
      _upsertLocalSubmission(res.submission!);
      return null;
    }

    final existing = mySubmissionFor(trainingId, moduleId);
    _upsertLocalSubmission(
      TrainingSubmission(
        id: existing?.id ?? _nextId('sub'),
        trainingId: trainingId,
        moduleId: moduleId,
        userId: user.id,
        userName: user.name,
        userEmail: user.email,
        note: note.trim(),
        linkUrl: linkUrl.trim(),
        fileName: fileData.isNotEmpty
            ? fileName
            : (keepExistingFile ? existing?.fileName ?? '' : ''),
        mimeType: fileData.isNotEmpty
            ? mimeType
            : (keepExistingFile ? existing?.mimeType ?? '' : ''),
        sizeBytes: fileData.isNotEmpty
            ? sizeBytes
            : (keepExistingFile ? existing?.sizeBytes ?? 0 : 0),
        fileData: fileData.isNotEmpty
            ? fileData
            : (keepExistingFile ? existing?.fileData ?? '' : ''),
        hasFile:
            fileData.isNotEmpty ||
            (keepExistingFile && (existing?.hasAttachment ?? false)),
        status: TrainingSubmissionStatus.submitted,
        submittedAt: DateTime.now().toIso8601String(),
      ),
    );
    return null;
  }

  void _upsertLocalSubmission(TrainingSubmission item) {
    final idx = _trainingSubmissions.indexWhere(
      (s) =>
          s.id == item.id ||
          (s.trainingId == item.trainingId &&
              s.moduleId == item.moduleId &&
              s.userId == item.userId),
    );
    if (idx >= 0) {
      _trainingSubmissions[idx] = item;
    } else {
      _trainingSubmissions.insert(0, item);
    }
    notifyListeners();
  }

  Future<TrainingSubmission?> loadSubmissionFile(
    String trainingId,
    TrainingSubmission sub,
  ) async {
    if (sub.fileData.isNotEmpty) return sub;
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) return null;
    return api.fetchSubmissionFile(token, trainingId, sub.id);
  }

  Future<bool> gradeTrainingSubmission({
    required String trainingId,
    required String submissionId,
    required TrainingSubmissionStatus status,
    int? score,
    required String feedback,
  }) async {
    final mod = _currentUser;
    if (mod == null || !mod.canModerate) return false;
    final idx = _trainingSubmissions.indexWhere(
      (s) => s.trainingId == trainingId && s.id == submissionId,
    );
    if (idx < 0) return false;
    final prev = _trainingSubmissions[idx];

    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      final updated = await api.gradeTrainingSubmission(
        token,
        trainingId: trainingId,
        submissionId: submissionId,
        status: status,
        score: score,
        feedback: feedback,
      );
      if (updated == null) return false;
      _trainingSubmissions[idx] = updated;
    } else {
      _trainingSubmissions[idx] = TrainingSubmission(
        id: prev.id,
        trainingId: prev.trainingId,
        moduleId: prev.moduleId,
        userId: prev.userId,
        userName: prev.userName,
        userEmail: prev.userEmail,
        note: prev.note,
        linkUrl: prev.linkUrl,
        fileName: prev.fileName,
        mimeType: prev.mimeType,
        sizeBytes: prev.sizeBytes,
        fileData: prev.fileData,
        hasFile: prev.hasFile,
        status: status,
        score: score,
        feedback: feedback.trim(),
        submittedAt: prev.submittedAt,
        gradedAt: DateTime.now().toIso8601String(),
        gradedBy: mod.name,
      );
    }

    if (status == TrainingSubmissionStatus.passed && prev.userId == mod.id) {
      _trainingProgress
          .putIfAbsent(trainingId, () => <String>{})
          .add(prev.moduleId);
    }
    notifyListeners();
    return true;
  }

  // ------------------------------------------------------- Feed Beranda

  final List<FeedPost> _posts = [];

  List<FeedPost> get posts => List.unmodifiable(_posts);

  FeedPost? findPost(String postId) {
    for (final post in _posts) {
      if (post.id == postId) return post;
    }
    return null;
  }

  /// Anggota memposting langsung ke feed (admin bisa menghapus bila
  /// melanggar). Postingan admin selalu berkategori Pengumuman.
  FeedPost? createPost(
    String content,
    PostCategory category, {
    List<PostMedia> media = const [],
  }) {
    final post = _insertLocalPost(content, category, media: media);
    if (post == null) return null;
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(_syncCreatedPost(api, token, post.id, post));
    }
    return post;
  }

  Future<({FeedPost? post, String? error})> publishPost(
    String content,
    PostCategory category, {
    List<PostMedia> media = const [],
  }) async {
    final post = _insertLocalPost(content, category, media: media);
    if (post == null) {
      return (post: null, error: 'Postingan tidak valid atau melebihi batas.');
    }
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) {
      return (post: post, error: null);
    }
    return _syncCreatedPost(api, token, post.id, post);
  }

  FeedPost? _insertLocalPost(
    String content,
    PostCategory category, {
    List<PostMedia> media = const [],
  }) {
    final user = _currentUser;
    final text = content.trim();
    if (user == null || (text.isEmpty && media.isEmpty)) return null;
    if (!user.canParticipate) return null;
    if (!MediaLimits.isWithinLimits(media)) return null;
    final post = FeedPost(
      id: _nextId('post'),
      authorId: user.id,
      authorName: user.name,
      content: text,
      createdAgo: 'Baru saja',
      createdAtMs: _nowMs(),
      category: user.canModerate ? PostCategory.pengumuman : category,
      media: List.unmodifiable(media),
    );
    _posts.insert(0, post);
    notifyListeners();
    return post;
  }

  Future<({FeedPost? post, String? error})> _syncCreatedPost(
    UserApiService api,
    String token,
    String localId,
    FeedPost draft,
  ) async {
    try {
      final res = await api.createPostWithResult(token, draft);
      if (res.error != null) {
        _posts.removeWhere((p) => p.id == localId);
        notifyListeners();
        return (post: null, error: res.error);
      }
      final serverPost = res.post;
      if (serverPost == null) return (post: draft, error: null);
      _updatePost(
        localId,
        (local) => FeedPost(
          id: serverPost.id,
          authorId: local.authorId,
          authorName: local.authorName,
          content: local.content,
          createdAgo: serverPost.createdAgo,
          createdAtMs: serverPost.createdAtMs,
          category: local.category,
          likedBy: local.likedBy,
          comments: local.comments,
          media: local.media,
        ),
      );
      return (post: serverPost, error: null);
    } on Object {
      return (
        post: null,
        error: 'Koneksi ke server terputus saat mengirim postingan.',
      );
    }
  }

  void toggleLike(String postId) {
    final user = _currentUser;
    if (user == null) return;
    var liked = false;
    _updatePost(postId, (post) {
      final likes = {...post.likedBy};
      liked = likes.add(user.id);
      if (!liked) likes.remove(user.id);
      return post.copyWith(likedBy: likes);
    });
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.toggleLikePost(token, postId).catchError((_) {}));
    }
    final post = findPost(postId);
    if (liked && post != null) {
      _notify(
        post.authorId,
        NotificationType.like,
        '${user.name} menyukai postinganmu.',
        postId: postId,
      );
    }
  }

  void addComment(String postId, String text) {
    final user = _currentUser;
    final body = text.trim();
    if (user == null || body.isEmpty || !user.canParticipate) return;
    final commentId = _nextId('c');
    _updatePost(
      postId,
      (post) => post.copyWith(
        comments: [
          ...post.comments,
          FeedComment(
            id: commentId,
            authorId: user.id,
            authorName: user.name,
            text: body,
            createdAgo: 'Baru saja',
            createdAtMs: _nowMs(),
          ),
        ],
      ),
    );
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(_syncAddedComment(api, token, postId, commentId, body));
    }
    final post = findPost(postId);
    if (post != null) {
      final preview = body.length > 60 ? '${body.substring(0, 60)}…' : body;
      _notify(
        post.authorId,
        NotificationType.comment,
        '${user.name} mengomentari postinganmu: "$preview"',
        postId: postId,
      );
    }
  }

  // ---------------------------------------------------- Laporan postingan

  final List<PostReport> _reports = [];

  bool hasReportedPost(String postId) {
    final userId = _currentUser?.id;
    return _reports.any((r) => r.postId == postId && r.reporterId == userId);
  }

  /// Anggota boleh melaporkan postingan orang lain, sekali per postingan.
  bool canReportPost(FeedPost post) {
    final user = _currentUser;
    return user != null &&
        !user.canModerate &&
        user.id != post.authorId &&
        !hasReportedPost(post.id);
  }

  bool reportPost(String postId, String reason, {String note = ''}) {
    final user = _currentUser;
    final post = findPost(postId);
    if (user == null || post == null || !canReportPost(post)) return false;
    _reports.insert(
      0,
      PostReport(
        id: _nextId('r'),
        postId: postId,
        reporterId: user.id,
        reporterName: user.name,
        reason: reason,
        note: note.trim(),
        createdAgo: 'Baru saja',
        createdAtMs: _nowMs(),
      ),
    );
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(
        api.reportPost(token, postId, reason, note.trim()).catchError((_) {}),
      );
    }
    return true;
  }

  /// Laporan yang masih menunggu, dikelompokkan per postingan (khusus admin;
  /// staff & anggota mendapat daftar kosong).
  Map<String, List<PostReport>> get pendingReportsByPost {
    if (!(_currentUser?.canModerate ?? false)) return const {};
    final result = <String, List<PostReport>>{};
    for (final r in _reports) {
      if (r.status != ReportStatus.pending || findPost(r.postId) == null) {
        continue;
      }
      result.putIfAbsent(r.postId, () => []).add(r);
    }
    return result;
  }

  /// Pengelola menilai laporan tidak beralasan; postingan tetap tayang.
  void dismissReports(String postId) {
    if (!(_currentUser?.canModerate ?? false)) return;
    _resolveReports(postId, ReportStatus.dismissed);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.dismissReports(token, postId).catchError((_) {}));
    }
  }

  void _resolveReports(String postId, ReportStatus status) {
    var changed = false;
    for (var i = 0; i < _reports.length; i++) {
      final r = _reports[i];
      if (r.postId == postId && r.status == ReportStatus.pending) {
        _reports[i] = r.withStatus(status);
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
      final api = userApi;
      final token = _authToken;
      if (api != null && token != null) {
        unawaited(api.markNotificationsRead(token).catchError((_) {}));
      }
    }
  }

  // ------------------------------------------------ Customer Service (chat)

  final List<ChatThread> _chats = [];

  List<ChatThread> get chats => List.unmodifiable(_chats);

  /// Pembatalan lamaran (hanya terisi untuk staff/admin).
  final List<JobCancellation> _cancellations = [];

  List<JobCancellation> get cancellations => List.unmodifiable(_cancellations);

  /// Log aktivitas sistem (hanya terisi untuk staff/admin).
  final List<ActivityLogEntry> _activityLog = [];

  List<ActivityLogEntry> get activityLog => List.unmodifiable(_activityLog);

  /// Thread CS milik anggota yang login (null bila belum ada).
  ChatThread? get myChat {
    final uid = _currentUser?.id;
    if (uid == null) return null;
    for (final c in _chats) {
      if (c.userId == uid) return c;
    }
    return null;
  }

  /// Thread untuk inbox staff (percakapan terbaru di atas).
  List<ChatThread> get staffChatThreads {
    final list = [..._chats];
    list.sort((a, b) => b.lastMessageMs.compareTo(a.lastMessageMs));
    return list;
  }

  ChatThread? chatForUser(String userId) {
    for (final c in _chats) {
      if (c.userId == userId) return c;
    }
    return null;
  }

  /// Jumlah hal CS yang perlu perhatian (badge).
  int get unreadChatCount {
    final user = _currentUser;
    if (user == null) return 0;
    if (user.canModerate) {
      var n = 0;
      for (final c in _chats) {
        n += c.unreadForStaff;
      }
      return n;
    }
    final c = myChat;
    if (c == null) return 0;
    return c.unreadForUser;
  }

  int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  ChatThread _rebuildChat(
    ChatThread c, {
    String? initiatedBy,
    ChatThreadStatus? status,
    String? requestReason,
    List<ChatMessage>? messages,
    int? lastMessageMs,
    int? unreadForUser,
    int? unreadForStaff,
    String? userName,
  }) => ChatThread(
    id: c.id,
    userId: c.userId,
    userName: userName ?? c.userName,
    initiatedBy: initiatedBy ?? c.initiatedBy,
    status: status ?? c.status,
    requestReason: requestReason ?? c.requestReason,
    messages: messages ?? c.messages,
    lastMessageMs: lastMessageMs ?? c.lastMessageMs,
    unreadForUser: unreadForUser ?? c.unreadForUser,
    unreadForStaff: unreadForStaff ?? c.unreadForStaff,
  );

  /// Anggota mengirim pesan ke CS (otomatis membuka/menyambung thread).
  Future<({bool ok, String? error})> sendSupportMessage(String text) async {
    final user = _currentUser;
    final body = text.trim();
    if (user == null) return (ok: false, error: 'not_signed_in');
    if (body.isEmpty) return (ok: false, error: 'empty');
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) {
      _localUserMessage(user, body);
      return (ok: true, error: null);
    }
    final res = await api.sendChatMessage(token, body);
    if (res.ok) await refreshPortalFromServer();
    return res;
  }

  /// Tanyakan pertanyaan ke endpoint AI server bila tersedia (`null` bila tidak).
  Future<String?> askAiAssistant(String message) async {
    final api = userApi;
    if (api == null) return null;
    return api.askAiAssistant(message: message, token: _authToken);
  }

  /// Staff/CS menerima (accept) atau menolak permintaan chat dari anggota.
  Future<({bool ok, String? error})> respondToChatRequest(
    String userId,
    bool accept,
  ) async {
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) {
      _localRespond(userId, accept);
      return (ok: true, error: null);
    }
    final res = await api.respondChatRequest(token, userId, accept);
    if (res.ok) await refreshPortalFromServer();
    return res;
  }

  /// Staff mengirim pesan ke anggota (butuh thread sudah disetujui/open).
  Future<({bool ok, String? error})> sendChatToUser(
    String userId,
    String text,
  ) async {
    final body = text.trim();
    if (body.isEmpty) return (ok: false, error: 'empty');
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) {
      _localStaffMessage(userId, body);
      return (ok: true, error: null);
    }
    final res = await api.sendStaffChatMessage(token, userId, body);
    if (res.ok) await refreshPortalFromServer();
    return res;
  }

  /// Edit satu pesan chat. [userId] = pemilik thread (untuk staff); anggota
  /// hanya bisa mengedit pesannya sendiri (server yang memverifikasi).
  Future<({bool ok, String? error})> editChatMessage(
    String userId,
    String messageId,
    String text,
  ) async {
    final body = text.trim();
    if (body.isEmpty) return (ok: false, error: 'empty');
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) {
      _localEditMessage(userId, messageId, body);
      return (ok: true, error: null);
    }
    final res = await api.editChatMessage(token, userId, messageId, body);
    if (res.ok) await refreshPortalFromServer();
    return res;
  }

  /// Hapus (soft-delete) satu pesan chat.
  Future<({bool ok, String? error})> deleteChatMessage(
    String userId,
    String messageId,
  ) async {
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) {
      _localDeleteMessage(userId, messageId);
      return (ok: true, error: null);
    }
    final res = await api.deleteChatMessage(token, userId, messageId);
    if (res.ok) await refreshPortalFromServer();
    return res;
  }

  void _localEditMessage(String userId, String messageId, String text) {
    final idx = _chats.indexWhere((c) => c.userId == userId);
    if (idx == -1) return;
    final c = _chats[idx];
    final msgs = [
      for (final m in c.messages)
        if (m.id == messageId && !m.isDeleted)
          ChatMessage(
            id: m.id,
            senderId: m.senderId,
            senderRole: m.senderRole,
            text: text,
            createdAgo: m.createdAgo,
            createdAtMs: m.createdAtMs,
            editedAtMs: _nowMs(),
          )
        else
          m,
    ];
    _chats[idx] = _rebuildChat(c, messages: msgs);
    notifyListeners();
  }

  void _localDeleteMessage(String userId, String messageId) {
    final idx = _chats.indexWhere((c) => c.userId == userId);
    if (idx == -1) return;
    final c = _chats[idx];
    final msgs = [
      for (final m in c.messages)
        if (m.id == messageId && !m.isDeleted)
          ChatMessage(
            id: m.id,
            senderId: m.senderId,
            senderRole: m.senderRole,
            text: '',
            createdAgo: m.createdAgo,
            createdAtMs: m.createdAtMs,
            deletedAtMs: _nowMs(),
          )
        else
          m,
    ];
    _chats[idx] = _rebuildChat(c, messages: msgs);
    notifyListeners();
  }

  /// Tandai thread sudah dibaca. [userId] null = thread anggota sendiri;
  /// berisi id = staff membaca thread anggota tsb.
  void markChatRead({String? userId}) {
    final targetId = userId ?? _currentUser?.id;
    if (targetId != null) {
      var changed = false;
      for (var i = 0; i < _chats.length; i++) {
        final c = _chats[i];
        if (c.userId != targetId) continue;
        _chats[i] = _rebuildChat(
          c,
          unreadForUser: userId == null ? 0 : null,
          unreadForStaff: userId == null ? null : 0,
        );
        changed = true;
      }
      if (changed) notifyListeners();
    }
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.markChatRead(token, userId: userId).catchError((_) {}));
    }
  }

  void _localUserMessage(PortalUser user, String text) {
    final ts = _nowMs();
    final msg = ChatMessage(
      id: _nextId('m'),
      senderId: user.id,
      senderRole: 'anggota',
      text: text,
      createdAgo: 'Baru saja',
      createdAtMs: ts,
    );
    final idx = _chats.indexWhere((c) => c.userId == user.id);
    if (idx == -1) {
      _chats.insert(
        0,
        ChatThread(
          id: _nextId('chat'),
          userId: user.id,
          userName: user.name,
          initiatedBy: 'user',
          status: ChatThreadStatus.pending,
          messages: [msg],
          lastMessageMs: ts,
        ),
      );
    } else {
      final c = _chats[idx];
      _chats[idx] = _rebuildChat(
        c,
        // Selama belum diterima CS, tetap menunggu (pending); bila sudah open,
        // tetap open.
        status: c.status == ChatThreadStatus.open
            ? ChatThreadStatus.open
            : ChatThreadStatus.pending,
        messages: [...c.messages, msg],
        lastMessageMs: ts,
      );
    }
    notifyListeners();
  }

  /// Staff/CS menerima/menolak permintaan chat anggota (optimistik lokal).
  void _localRespond(String userId, bool accept) {
    final idx = _chats.indexWhere((c) => c.userId == userId);
    if (idx == -1) return;
    _chats[idx] = _rebuildChat(
      _chats[idx],
      status: accept ? ChatThreadStatus.open : ChatThreadStatus.rejected,
    );
    notifyListeners();
  }

  void _localStaffMessage(String userId, String text) {
    final me = _currentUser;
    if (me == null) return;
    final idx = _chats.indexWhere((c) => c.userId == userId);
    if (idx == -1) return;
    final c = _chats[idx];
    if (c.status != ChatThreadStatus.open) return;
    final ts = _nowMs();
    final msg = ChatMessage(
      id: _nextId('m'),
      senderId: me.id,
      senderRole: me.role.name,
      text: text,
      createdAgo: 'Baru saja',
      createdAtMs: ts,
    );
    _chats[idx] = _rebuildChat(
      c,
      messages: [...c.messages, msg],
      lastMessageMs: ts,
    );
    notifyListeners();
  }

  // --------------------------------------------------------- Notifikasi

  final List<AppNotification> _notifications = [];

  /// Notifikasi milik pengguna yang login (terbaru di atas).
  List<AppNotification> get myNotifications {
    final userId = _currentUser?.id;
    if (userId == null) return const [];
    return _notifications.where((n) => n.userId == userId).toList();
  }

  int get unreadNotificationCount =>
      myNotifications.where((n) => !n.isRead).length;

  void markAllNotificationsRead() {
    final userId = _currentUser?.id;
    if (userId == null) return;
    var changed = false;
    for (var i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (n.userId == userId && !n.isRead) {
        _notifications[i] = n.markRead();
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
      final api = userApi;
      final token = _authToken;
      if (api != null && token != null) {
        unawaited(api.markNotificationsRead(token).catchError((_) {}));
      }
    }
  }

  /// Kirim notifikasi ke [recipientId]; aksi pada konten sendiri tidak
  /// menghasilkan notifikasi.
  void _notify(
    String recipientId,
    NotificationType type,
    String message, {
    String? postId,
    String? jobId,
  }) {
    if (recipientId == _currentUser?.id) return;
    // Hormati pengaturan notifikasi penerima (notifikasi akun selalu dikirim).
    final recipient = userById(recipientId);
    if (recipient != null &&
        ((type == NotificationType.like && !recipient.notifyLikes) ||
            (type == NotificationType.comment && !recipient.notifyComments))) {
      return;
    }
    if (_disposed) return;
    _notifications.insert(
      0,
      AppNotification(
        id: _nextId('n'),
        userId: recipientId,
        type: type,
        message: message,
        createdAgo: 'Baru saja',
        createdAtMs: _nowMs(),
        postId: postId,
        jobId: jobId,
      ),
    );
    notifyListeners();
  }

  /// Hanya penulis atau admin yang boleh menghapus.
  bool canDeletePost(FeedPost post) {
    // Keamanan: hanya admin/staff yang boleh menghapus. Anggota bisa membuat
    // postingan tetapi tidak bisa menghapus (termasuk postingannya sendiri).
    final user = _currentUser;
    return user != null && user.canModerate;
  }

  /// Hanya staff/admin yang menghapus postingan yang tidak relevan
  /// (penulis diberi notifikasi). Anggota tidak bisa menghapus.
  void deletePost(String postId) {
    final post = findPost(postId);
    if (post == null || !canDeletePost(post)) return;
    _posts.removeWhere((p) => p.id == postId);
    _resolveReports(postId, ReportStatus.actioned);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.deletePost(token, postId).catchError((_) {}));
    }
    if (post.authorId != _currentUser?.id) {
      _notify(
        post.authorId,
        NotificationType.moderation,
        'Postinganmu dihapus admin karena tidak sesuai aturan komunitas.',
      );
    }
  }

  /// Penulis komentar, pemilik postingan, atau staff/admin.
  bool canDeleteComment(FeedPost post, FeedComment comment) {
    final user = _currentUser;
    return user != null &&
        (user.canModerate ||
            user.id == comment.authorId ||
            user.id == post.authorId);
  }

  Future<void> _syncAddedComment(
    UserApiService api,
    String token,
    String postId,
    String localCommentId,
    String text,
  ) async {
    try {
      final serverPost = await api.addComment(token, postId, text);
      if (serverPost == null || serverPost.comments.isEmpty) return;
      final serverComment = serverPost.comments.last;
      _updatePost(postId, (post) {
        final hasLocal = post.comments.any((c) => c.id == localCommentId);
        if (!hasLocal) return post;
        return post.copyWith(
          comments: [
            for (final c in post.comments)
              c.id == localCommentId ? serverComment : c,
          ],
        );
      });
    } on Object {
      // Abaikan jika server sementara tidak terjangkau.
    }
  }

  void deleteComment(String postId, String commentId) {
    final post = findPost(postId);
    final comment = post?.comments.where((c) => c.id == commentId).firstOrNull;
    if (post == null || comment == null || !canDeleteComment(post, comment)) {
      return;
    }
    _updatePost(
      postId,
      (p) => p.copyWith(
        comments: p.comments.where((c) => c.id != commentId).toList(),
      ),
    );
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.deleteComment(token, postId, commentId).catchError((_) {}));
    }
  }

  void _updatePost(String postId, FeedPost Function(FeedPost) change) {
    final index = _posts.indexWhere((p) => p.id == postId);
    if (index < 0) return;
    _posts[index] = change(_posts[index]);
    notifyListeners();
  }

  // ------------------------------------------------------------- Anggota

  /// Pencarian anggota untuk publik, berdasarkan nama atau universitas.
  /// Admin dan akun nonaktif disembunyikan; kontak tidak ikut dicari agar
  /// email & nomor WA tidak bisa ditebak.
  List<PortalUser> searchMembers(String query) {
    final q = query.trim().toLowerCase();
    // Semua anggota publik tampil di pencarian (tanpa opsi sembunyi).
    final visible = _users.where(isPublicMember);
    if (q.isEmpty) return visible.toList();
    return visible
        .where(
          (u) =>
              u.name.toLowerCase().contains(q) ||
              u.university.toLowerCase().contains(q),
        )
        .toList();
  }

  PortalUser? userById(String userId) {
    for (final user in _users) {
      if (user.id == userId) return user;
    }
    if (_currentUser?.id == userId) return _currentUser;
    return null;
  }

  /// Anggota yang boleh muncul di pencarian & profil publik.
  /// Staff/admin, pendaftar yang belum diverifikasi, dan akun diblokir
  /// tidak tampil ke publik.
  bool isPublicMember(PortalUser user) =>
      user.role == UserRole.anggota &&
      (user.status == AccountStatus.active ||
          user.status == AccountStatus.restricted);

  /// Profil publik anggota, `null` untuk admin / akun nonaktif / tak dikenal.
  PortalUser? publicMemberById(String userId) {
    for (final user in _users) {
      if (user.id == userId) return isPublicMember(user) ? user : null;
    }
    return null;
  }

  /// Admin & staff mengubah data anggota, termasuk memberi/mencabut peran staff.
  /// Pengelola tidak bisa mengubah peran dirinya sendiri atau akun admin.
  Future<bool> updateUser(PortalUser updated) async {
    final me = _currentUser;
    final current = userById(updated.id);
    if (me == null || !me.canModerate || current == null) return false;
    if (current.id == me.id && updated.role != current.role) return false;
    if (current.isAdmin && !me.isAdmin) return false;
    if (updated.role == UserRole.admin && !me.isAdmin) return false;
    _replaceUser(updated);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      try {
        final saved = await api.updateUserByAdmin(token, updated);
        if (saved == null) {
          _replaceUser(current);
          return false;
        }
        _replaceUser(saved);
      } catch (_) {
        _replaceUser(current);
        return false;
      }
    }
    return true;
  }

  /// Admin menjadikan anggota sebagai staff, atau mencabutnya.
  Future<bool> setRole(String userId, UserRole role) async {
    final target = userById(userId);
    if (target == null) return false;
    final ok = await updateUser(target.copyWith(role: role));
    if (_disposed) return ok;
    if (ok && userById(userId)?.role == role && target.role != role) {
      _notify(
        userId,
        NotificationType.moderation,
        role == UserRole.anggota
            ? 'Peranmu dikembalikan menjadi anggota.'
            : 'Admin menetapkanmu sebagai ${role.label} PAMAS.',
      );
    }
    return ok;
  }

  void _replaceUser(PortalUser updated) {
    if (_disposed) return;
    if (_currentUser?.id == updated.id) _currentUser = updated;
    final index = _users.indexWhere((u) => u.id == updated.id);
    if (index >= 0) {
      _users[index] = updated;
    }
    notifyListeners();
  }

  /// Pendaftaran mandiri setelah kontak lolos OTP. Akun dibuat sebagai
  /// anggota yang menunggu verifikasi staff. Mengembalikan `null` bila email
  /// atau nomor WA sudah terdaftar.
  PortalUser? registerMember(PortalUser draft, {String? password}) {
    final taken =
        findUserByContact(OtpChannel.email, draft.email) != null ||
        findUserByContact(OtpChannel.whatsapp, draft.whatsapp) != null;
    if (taken) return null;
    final user = PortalUser(
      id: _nextId('u'),
      name: draft.name.trim(),
      email: draft.email.trim(),
      whatsapp: normalizePhone(draft.whatsapp),
      role: UserRole.anggota,
      status: AccountStatus.pending,
      gender: draft.gender,
      birthPlace: draft.birthPlace.trim(),
      birthDate: draft.birthDate,
      city: draft.city.trim(),
      university: draft.university.trim(),
      educationLevel: draft.educationLevel,
      major: draft.major.trim(),
      studyStatus: draft.studyStatus,
      graduationYear: draft.graduationYear.trim(),
      experience: draft.experience.trim(),
      skills: draft.skills.trim(),
      workPreference: draft.workPreference.trim(),
      summary: draft.summary.trim(),
      degrees: draft.degrees,
    );
    _users.add(user);
    if (password != null && password.isNotEmpty) {
      _passwords[user.id] = password;
    }
    notifyListeners();
    return user;
  }

  /// Anggota memperbarui profilnya sendiri.
  void updateMyProfile(PortalUser updated) {
    final me = _currentUser;
    if (me == null || me.id != updated.id) return;
    // Peran & status tidak bisa diubah sendiri.
    var next = updated.copyWith(role: me.role, status: me.status);
    // Anggota yang profil identitas & pendidikannya sudah lengkap terkunci;
    // bila belum lengkap, anggota masih bisa melengkapinya (kecuali gelar sah
    // yang tetap diajukan/disetujui admin/staff).
    if (me.isIdentityLocked) {
      next = me.copyWith(
        avatarData: next.avatarData,
        experience: next.experience,
        experiences: next.experiences,
        skills: next.skills,
        workPreference: next.workPreference,
        summary: next.summary,
        portfolio: next.portfolio,
        notifyLikes: next.notifyLikes,
        notifyComments: next.notifyComments,
        showInSearch: next.showInSearch,
        documents: next.documents,
      );
    } else if (!me.canModerate) {
      // Profil belum lengkap: pertahankan kolom identitas/pendidikan yang sudah
      // terisi dan izinkan anggota melengkapi kolom yang masih kosong.
      next = next.copyWith(
        name: me.name.trim().isNotEmpty ? me.name : next.name,
        email: me.email.trim().isNotEmpty ? me.email : next.email,
        gender: me.gender ?? next.gender,
        birthPlace: me.birthPlace.trim().isNotEmpty
            ? me.birthPlace
            : next.birthPlace,
        birthDate: me.birthDate ?? next.birthDate,
        city: me.city.trim().isNotEmpty ? me.city : next.city,
        university: me.university.trim().isNotEmpty
            ? me.university
            : next.university,
        educationLevel: me.educationLevel.trim().isNotEmpty
            ? me.educationLevel
            : next.educationLevel,
        major: me.major.trim().isNotEmpty ? me.major : next.major,
        studyStatus: me.studyStatus ?? next.studyStatus,
        graduationYear: me.graduationYear.trim().isNotEmpty
            ? me.graduationYear
            : next.graduationYear,
        degrees: me.degrees,
        pendingDegrees: me.pendingDegrees,
      );
    }
    _replaceUser(next);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateSelf(token, next));
    }
  }

  // ----------------------------------------- Gelar akademik

  /// Anggota mengajukan gelar baru (mis. sudah S.Kom., kini ingin menambah
  /// S.E.). Gelar baru tampil setelah disetujui admin/staff. Mengembalikan
  /// pesan error, atau `null` bila pengajuan terkirim.
  String? requestDegree(String raw) {
    final me = _currentUser;
    if (me == null) return 'Belum masuk.';
    final degree = normalizeDegree(raw);
    if (degree.isEmpty) return 'Isi gelar yang ingin diajukan.';
    if (degree.length > 30) return 'Gelar terlalu panjang.';
    bool same(String d) => d.toLowerCase() == degree.toLowerCase();
    if (me.degrees.any(same)) return 'Gelar $degree sudah tercatat.';
    if (me.pendingDegrees.any(same)) {
      return 'Gelar $degree sudah diajukan dan menunggu verifikasi.';
    }
    if (me.pendingDegrees.length >= 5) {
      return 'Masih ada 5 pengajuan gelar yang menunggu verifikasi.';
    }
    _savePendingDegrees(me, [...me.pendingDegrees, degree]);
    for (final mod in _users.where((u) => u.canModerate)) {
      _notify(
        mod.id,
        NotificationType.moderation,
        '${me.name} mengajukan gelar baru: $degree.',
      );
    }
    return null;
  }

  /// Anggota membatalkan pengajuan gelar yang belum diverifikasi.
  void cancelDegreeRequest(String degree) {
    final me = _currentUser;
    if (me == null) return;
    _savePendingDegrees(me, [
      for (final d in me.pendingDegrees)
        if (d != degree) d,
    ]);
  }

  void _savePendingDegrees(PortalUser me, List<String> pending) {
    final next = me.copyWith(pendingDegrees: List.unmodifiable(pending));
    _replaceUser(next);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateSelf(token, next));
    }
  }

  /// Semua anggota yang punya pengajuan gelar (untuk panel admin/staff).
  List<PortalUser> get degreeRequests => [
    for (final u in _users)
      if (u.pendingDegrees.isNotEmpty) u,
  ];

  /// Admin/staff menyetujui atau menolak satu pengajuan gelar.
  void reviewDegree(String userId, String degree, {required bool approve}) {
    final me = _currentUser;
    final target = userById(userId);
    if (me == null || !me.canModerate || target == null) return;
    if (!target.pendingDegrees.contains(degree)) return;
    final pending = [
      for (final d in target.pendingDegrees)
        if (d != degree) d,
    ];
    final degrees =
        approve &&
            !target.degrees.any((d) => d.toLowerCase() == degree.toLowerCase())
        ? [...target.degrees, degree]
        : target.degrees;
    updateUser(
      target.copyWith(
        degrees: List.unmodifiable(degrees),
        pendingDegrees: List.unmodifiable(pending),
      ),
    );
    _notify(
      userId,
      NotificationType.moderation,
      approve
          ? 'Gelar $degree sudah diverifikasi dan tampil di profilmu.'
          : 'Pengajuan gelar $degree ditolak. Hubungi admin PAMAS bila '
                'perlu bukti tambahan.',
    );
  }

  // ----------------------------------------- Pelamar (admin/staff)

  /// Ambil semua pelamar lintas anggota (hanya admin/staff, perlu server).
  Future<List<JobApplicant>> fetchApplicants() async {
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) return const [];
    if (!(_currentUser?.canModerate ?? false)) return const [];
    try {
      return await api.fetchApplications(token);
    } on Object {
      return const [];
    }
  }

  Future<String?> saveMyDocuments(List<UserDocument> docs) async {
    final me = _currentUser;
    if (me == null) return 'Silakan masuk dahulu.';
    final prev = me;
    final next = me.copyWith(documents: List.unmodifiable(docs));
    _replaceUser(next);
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) return null;
    try {
      final res = await api.saveMyDocuments(token, docs);
      if (res.error != null) {
        _replaceUser(prev);
        return res.error;
      }
      if (res.user != null) {
        final localDataById = {
          for (final d in docs)
            if (d.data.isNotEmpty) d.id: d.data,
        };
        final hydrated = res.user!.copyWith(
          documents: [
            for (final d in res.user!.documents)
              d.data.isEmpty && localDataById.containsKey(d.id)
                  ? d.copyWith(data: localDataById[d.id])
                  : d,
          ],
        );
        _replaceUser(hydrated);
      }
      return null;
    } on Object {
      _replaceUser(prev);
      return 'Gagal terhubung ke server saat menyimpan dokumen.';
    }
  }

  Future<UserDocument?> loadDocumentFile(
    String userId,
    UserDocument doc,
  ) async {
    if (doc.data.isNotEmpty) return doc;
    final local = userById(
      userId,
    )?.documents.where((d) => d.id == doc.id && d.data.isNotEmpty).firstOrNull;
    if (local != null) return local;
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) return null;
    try {
      return await api.fetchUserDocument(token, userId, doc.id);
    } on Object {
      return null;
    }
  }

  // -------------------------------------------------- Pengaturan akun

  /// Notifikasi & privasi milik pengguna yang login.
  void updateMySettings({
    bool? notifyLikes,
    bool? notifyComments,
    bool? showInSearch,
  }) {
    final me = _currentUser;
    if (me == null) return;
    final next = me.copyWith(
      notifyLikes: notifyLikes,
      notifyComments: notifyComments,
      showInSearch: showInSearch,
    );
    _replaceUser(next);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateSelf(token, next));
    }
  }

  /// Ganti kata sandi sendiri dengan kata sandi lama. Mengembalikan pesan
  /// error, atau `null` bila berhasil.
  Future<String?> changeMyPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final me = _currentUser;
    if (me == null) return 'Belum masuk.';
    if (newPassword.length < 8) return 'Kata sandi baru minimal 8 karakter.';
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      try {
        return await api.changePassword(
          token,
          currentPassword: currentPassword,
          newPassword: newPassword,
        );
      } on Object {
        return 'Server tidak dapat dihubungi. Coba beberapa saat lagi.';
      }
    }
    if ((_passwords[me.id] ?? 'pamas123') != currentPassword) {
      return 'Kata sandi lama salah.';
    }
    _passwords[me.id] = newPassword;
    return null;
  }

  /// Apakah email / nomor WA sudah dipakai akun lain.
  bool isContactTaken(OtpChannel channel, String value, {String? exceptId}) {
    final other = findUserByContact(channel, value);
    return other != null && other.id != exceptId;
  }

  /// Ganti email/WA login setelah OTP WhatsApp berhasil (nomor baru untuk
  /// ganti nomor, nomor akun untuk ganti email). Bukti OTP ikut dikirim ke
  /// server. Mengembalikan pesan error, atau `null` bila berhasil.
  Future<String?> changeMyContact(OtpChannel channel, String value) async {
    final me = _currentUser;
    if (me == null) return 'Belum masuk.';
    if (isContactTaken(channel, value, exceptId: me.id)) {
      return channel == OtpChannel.email
          ? 'Email sudah dipakai akun lain.'
          : 'Nomor sudah dipakai akun lain.';
    }
    if (channel == OtpChannel.email && me.isIdentityLocked) {
      return 'Email akun terkunci. Hubungi admin PAMAS untuk mengubahnya.';
    }
    final next = channel == OtpChannel.email
        ? me.copyWith(email: value.trim())
        : me.copyWith(whatsapp: normalizePhone(value));
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      try {
        final saved = await api.updateSelf(
          token,
          next,
          otpProof: _takeOtpProof(),
        );
        if (saved == null) {
          return 'Gagal menyimpan. Verifikasi OTP WhatsApp lalu coba lagi.';
        }
        _replaceUser(saved);
      } on Object {
        return 'Server tidak dapat dihubungi. Coba beberapa saat lagi.';
      }
      return null;
    }
    _replaceUser(next);
    return null;
  }

  void _removeUserLocally(String userId) {
    _users.removeWhere((u) => u.id == userId);
    _posts.removeWhere((p) => p.authorId == userId);
    for (var i = 0; i < _posts.length; i++) {
      final p = _posts[i];
      _posts[i] = p.copyWith(
        likedBy: {...p.likedBy}..remove(userId),
        comments: p.comments.where((c) => c.authorId != userId).toList(),
      );
    }
    _reports.removeWhere(
      (r) => r.reporterId == userId || findPost(r.postId) == null,
    );
    _notifications.removeWhere((n) => n.userId == userId);
  }

  /// Hapus akun sendiri setelah verifikasi 2 langkah (konfirmasi + OTP WA).
  Future<({bool ok, String? error})> deleteMyAccount() async {
    final me = _currentUser;
    if (me == null || me.isAdmin) {
      return (ok: false, error: 'Akun admin tidak dapat dihapus dari sini.');
    }
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      try {
        final res = await api.deleteSelf(token, otpProof: _takeOtpProof());
        if (!res.ok) {
          return (
            ok: false,
            error: switch (res.error) {
              'otp_required' => 'Verifikasi OTP WhatsApp diperlukan.',
              _ => 'Gagal menghapus akun.',
            },
          );
        }
      } on Object {
        return (
          ok: false,
          error: 'Server tidak dapat dihubungi. Coba beberapa saat lagi.',
        );
      }
    }
    _removeUserLocally(me.id);
    signOut();
    return (ok: true, error: null);
  }

  /// Admin menghapus akun anggota/staff setelah verifikasi 2 langkah (konfirmasi + OTP WA).
  Future<({bool ok, String? error})> deleteMemberByAdmin(
    String targetUserId,
  ) async {
    final me = _currentUser;
    final target = userById(targetUserId);
    if (me == null || !me.canModerate || target == null) {
      return (ok: false, error: 'Tidak memiliki izin.');
    }
    if (target.id == me.id || target.isAdmin) {
      return (ok: false, error: 'Akun admin tidak dapat dihapus.');
    }
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      try {
        final res = await api.deleteUserByAdmin(
          token,
          targetUserId,
          otpProof: _takeOtpProof(),
        );
        if (!res.ok) {
          return (
            ok: false,
            error: switch (res.error) {
              'otp_required' => 'Verifikasi OTP WhatsApp diperlukan.',
              _ => 'Gagal menghapus akun.',
            },
          );
        }
      } on Object {
        return (
          ok: false,
          error: 'Server tidak dapat dihubungi. Coba beberapa saat lagi.',
        );
      }
    }
    _removeUserLocally(targetUserId);
    notifyListeners();
    return (ok: true, error: null);
  }

  /// Admin & staff memiliki akses penuh untuk memverifikasi, membatasi,
  /// memblokir, maupun memulihkan akun non-admin.
  bool canSetStatus(PortalUser target, AccountStatus status) {
    final user = _currentUser;
    if (user == null || !user.canModerate || target.id == user.id) {
      return false;
    }
    if (target.isAdmin) return false;
    return true;
  }

  Future<bool> setAccountStatus(String userId, AccountStatus status) async {
    final target = userById(userId);
    if (target == null || !canSetStatus(target, status)) return false;
    final updated = target.copyWith(status: status);
    final ok = await updateUser(updated);
    if (!ok || _disposed) return ok;
    final message = switch (status) {
      AccountStatus.active when target.status == AccountStatus.pending =>
        'Akunmu sudah diverifikasi. Selamat bergabung di PAMAS!',
      AccountStatus.active => 'Pembatasan akunmu sudah dicabut.',
      AccountStatus.restricted =>
        'Akunmu dibatasi admin: sementara tidak bisa posting, komentar, '
            'atau melamar.',
      _ => null,
    };
    if (message != null) {
      _notify(userId, NotificationType.moderation, message);
    }
    return true;
  }

  /// Tambah satu anggota baru langsung oleh admin (dengan role & kata sandi).
  Future<({PortalUser? user, String? error})> createUserByAdmin({
    required String name,
    required String email,
    required String whatsapp,
    String university = '',
    required UserRole role,
    required String password,
  }) async {
    if (!(_currentUser?.canModerate ?? false)) {
      return (user: null, error: 'Hanya pengelola yang bisa menambah akun.');
    }
    final cleanEmail = email.trim().toLowerCase();
    final cleanPhone = normalizePhone(whatsapp);
    final exists = _users.any(
      (u) =>
          u.email.toLowerCase() == cleanEmail ||
          normalizePhone(u.whatsapp) == cleanPhone,
    );
    if (exists) {
      return (user: null, error: 'Email atau nomor WhatsApp sudah terdaftar.');
    }

    final draft = PortalUser(
      id: _nextId('u'),
      name: name.trim(),
      email: cleanEmail,
      whatsapp: cleanPhone,
      role: role,
      status: AccountStatus.active,
      university: university.trim(),
    );

    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      try {
        final res = await api.createUserByAdmin(
          token,
          draft,
          password: password,
        );
        if (res.user != null) {
          _users.add(res.user!);
          _passwords[res.user!.id] = password;
          notifyListeners();
          return (user: res.user, error: null);
        }
        return (
          user: null,
          error: res.error == 'contact_taken'
              ? 'Email atau nomor WhatsApp sudah terdaftar.'
              : 'Gagal menyimpan anggota ke server.',
        );
      } on Object {
        return (
          user: null,
          error: 'Server tidak dapat dihubungi. Coba beberapa saat lagi.',
        );
      }
    }

    _users.add(draft);
    _passwords[draft.id] = password;
    notifyListeners();
    return (user: draft, error: null);
  }

  /// Tambah anggota hasil upload data. Kontak yang sudah terdaftar dilewati.
  /// Mengembalikan jumlah anggota yang benar-benar ditambahkan.
  int importUsers(List<PortalUser> incoming) {
    var added = 0;
    final imported = <PortalUser>[];
    for (final user in incoming) {
      final exists = _users.any(
        (u) =>
            u.email.toLowerCase() == user.email.toLowerCase() ||
            normalizePhone(u.whatsapp) == normalizePhone(user.whatsapp),
      );
      if (exists) continue;
      final created = PortalUser(
        id: _nextId('u'),
        name: user.name,
        email: user.email,
        whatsapp: normalizePhone(user.whatsapp),
        // Upload data tidak pernah membuat admin.
        role: UserRole.anggota,
        university: user.university,
      );
      _users.add(created);
      imported.add(created);
      added++;
    }
    if (added > 0) {
      notifyListeners();
      final api = userApi;
      final token = _authToken;
      if (api != null && token != null) {
        unawaited(api.importMembers(token, imported));
      }
    }
    return added;
  }
}

/// Isian formulir lowongan sebelum disimpan.
class JobDraft {
  const JobDraft({
    required this.title,
    required this.company,
    required this.location,
    required this.workType,
    required this.workMode,
    required this.description,
    required this.requirements,
    required this.benefits,
    this.flyerData = '',
    this.deadlineMs = 0,
    this.minEducation = '',
    this.majors = const [],
  });

  final String title;

  /// Syarat utama untuk label "Cocok untukmu" ('' / kosong = semua).
  final String minEducation;
  final List<String> majors;

  /// Mitra terdaftar atau perusahaan non-mitra (nama diketik manual).
  final CompanyChoice company;
  final String location;
  final String workType;
  final String workMode;
  final String description;
  final List<String> requirements;
  final List<String> benefits;

  /// Flyer/desain lowongan (base64 gambar terkompres), opsional.
  final String flyerData;

  /// Batas tutup pendaftaran (epoch ms). 0 = tanpa batas.
  final int deadlineMs;

  JobItem toJob({
    required String id,
    required String postedAgo,
    int postedAtMs = 0,
  }) {
    final partner = company.partner;
    final name = partner?.name ?? company.customName.trim();
    final initials = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && w.toUpperCase() != 'PT')
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();
    return JobItem(
      id: id,
      companyId: partner?.id ?? '',
      title: title.trim(),
      company: name,
      location: location.trim(),
      workType: workType,
      workMode: workMode,
      postedAgo: postedAgo,
      postedAtMs: postedAtMs,
      badgeType: partner?.isOfficialPartner ?? false
          ? JobBadgeType.officialPartner
          : JobBadgeType.alumniReferral,
      badgeLabel: partner != null ? partner.badgeLabel : 'Alumni Referral',
      logoText: partner?.logoText ?? (initials.isEmpty ? '?' : initials),
      logoSubtext: partner?.logoSubtext ?? '',
      logoColor: partner?.logoColor ?? AppColors.accent,
      logoImage: partner?.logoImage ?? '',
      description: description.trim(),
      requirements: requirements,
      benefits: benefits,
      verified: partner != null,
      flyerData: flyerData,
      deadlineMs: deadlineMs,
      minEducation: minEducation,
      majors: majors,
    );
  }
}

class CompanyChoice {
  const CompanyChoice.partner(CompanyInfo this.partner) : customName = '';
  const CompanyChoice.custom(this.customName) : partner = null;

  final CompanyInfo? partner;
  final String customName;
}

/// Menyediakan [PortalStore] ke seluruh widget tree.
class PortalScope extends InheritedNotifier<PortalStore> {
  const PortalScope({
    required PortalStore store,
    required super.child,
    super.key,
  }) : super(notifier: store);

  static PortalStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PortalScope>();
    assert(scope != null, 'PortalScope tidak ditemukan di widget tree.');
    return scope!.notifier!;
  }

  /// Ambil store tanpa berlangganan perubahan (untuk callback).
  static PortalStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<PortalScope>();
    return scope!.notifier!;
  }
}
