import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/services/otp_service.dart';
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
      for (final u in sampleUsers) {
        _passwords[u.id] = 'pamas123';
      }
      _posts.addAll(samplePosts);
      _reports.addAll(sampleReports);
      _notifications.addAll(sampleNotifications);
    }
    sessionRestored = this.userApi != null
        ? _restoreSession().whenComplete(() {
            unawaited(refreshUsersFromServer());
            unawaited(refreshPortalFromServer());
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

  /// `true` setelah sesi web habis (24 jam) dan pengguna dikeluarkan.
  bool sessionExpired = false;

  final List<PortalUser> _users = [];
  final List<JobItem> _jobs = [];
  final Map<String, String> _passwords = {};
  PortalUser? _currentUser;
  String? _authToken;
  int _idCounter = 0;
  int _usersRevision = 0;
  ThemeMode _themeMode = ThemeMode.light;
  final List<SupportMessage> _supportMessages = [];

  PortalUser? get currentUser => _currentUser;
  List<PortalUser> get users => List.unmodifiable(_users);
  ThemeMode get themeMode => _themeMode;
  bool get isDarkMode => _themeMode == ThemeMode.dark;

  List<JobItem> get savedJobs =>
      List.unmodifiable(_jobs.where((job) => savedJobIds.contains(job.id)));
  List<JobItem> get approvedJobs => jobs;

  /// Semua lowongan (diunggah admin, sudah resmi).
  List<JobItem> get jobs => List.unmodifiable(_jobs);

  String _nextId(String prefix) =>
      '$prefix-${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void toggleDarkMode(bool enabled) =>
      setThemeMode(enabled ? ThemeMode.dark : ThemeMode.light);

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

  void signIn(PortalUser user) {
    _currentUser = user;
    _resetPersonalData(user);
    notifyListeners();
  }

  void signOut() {
    final token = _authToken;
    final api = userApi;
    if (token != null && api != null) {
      unawaited(api.logout(token).catchError((_) {}));
    }
    _endSession();
    _currentUser = null;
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
    PortalUser user = saved.user;
    try {
      final me = await api.fetchMe(saved.token);
      if (me.unauthorized || me.user == null) {
        await _sessionStorage.clear().catchError((_) {});
        return;
      }
      user = me.user!;
    } on Object {
      // Server tidak terjangkau (mis. HP sedang offline): tetap masuk dengan
      // data terakhir; server menolak sendiri bila sesinya sudah tidak sah.
    }
    if (_currentUser != null) return; // sudah login lewat layar Masuk
    _authToken = saved.token;
    _scheduleExpiry(saved.expiresAt);
    final idx = _users.indexWhere((u) => u.id == user.id);
    if (idx >= 0) {
      _users[idx] = user;
    } else {
      _users.add(user);
    }
    signIn(user);
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    super.dispose();
  }

  String? _takeOtpProof() {
    final service = otpService;
    return service is WhatsAppBotOtpService ? service.takeOtpProof() : null;
  }

  /// Muat ulang daftar anggota (atau semua akun bila admin/staff) dari server.
  Future<void> refreshUsersFromServer() async {
    final api = userApi;
    if (api == null) return;
    try {
      final revision = _usersRevision;
      final remote = await api.fetchUsers(token: _authToken);
      if (revision != _usersRevision) return;
      if (remote.isEmpty) return;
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
        if (refreshedMe != null) _currentUser = refreshedMe;
      }
      notifyListeners();
    } on Object {
      // Abaikan jika server sementara tidak terjangkau.
    }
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
          _usersRevision++;
          signIn(result.user!);
          unawaited(refreshUsersFromServer());
          unawaited(refreshPortalFromServer());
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
    if (api == null) return;
    try {
      final snap = await api.fetchPortal(token: _authToken);
      _jobs
        ..clear()
        ..addAll(snap.jobs);
      _posts
        ..clear()
        ..addAll(snap.posts);
      adminApplications
        ..clear()
        ..addAll(snap.adminApplications);
      if (_currentUser?.isAdmin ?? false) {
        _reports
          ..clear()
          ..addAll(snap.reports);
      }
      if (_authToken != null && _currentUser != null) {
        savedJobIds
          ..clear()
          ..addAll(snap.savedJobIds);
        applications
          ..clear()
          ..addAll(snap.applications);
        appliedJobIds
          ..clear()
          ..addAll(snap.applications.map((a) => a.job.id));
        _notifications
          ..removeWhere((n) => n.userId == _currentUser!.id)
          ..insertAll(0, snap.notifications);
      }
      notifyListeners();
    } on Object {
      // Abaikan jika server sementara tidak terjangkau.
    }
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
      _usersRevision++;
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
  final List<ApplicationItem> adminApplications = [];

  /// Demo: akun Andi punya satu lamaran & satu loker tersimpan (hanya mode demo).
  void _resetPersonalData(PortalUser? user) {
    savedJobIds.clear();
    appliedJobIds.clear();
    applications.clear();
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

  /// Mengembalikan `false` bila sudah pernah melamar.
  bool applyJob(JobItem job) {
    if (!(_currentUser?.canParticipate ?? false)) return false;
    if (!appliedJobIds.add(job.id)) return false;
    applications.insert(
      0,
      ApplicationItem(
        job: job,
        status: 'Terkirim',
        appliedAt: 'Baru saja',
        stepIndex: 0,
        appliedAtEpoch: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.applyJob(token, job.id).catchError((_) {}));
    }
    return true;
  }

  Future<bool> withdrawApplication(String jobId) async {
    ApplicationItem? application;
    for (final item in applications) {
      if (item.job.id == jobId) {
        application = item;
        break;
      }
    }
    if (application == null) return false;
    final submittedAt = application.appliedAtEpoch;
    if (submittedAt != null &&
        DateTime.now().millisecondsSinceEpoch - submittedAt >=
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
    final result = await api.withdrawApplication(token, jobId);
    if (result.ok) await refreshPortalFromServer();
    return result.ok;
  }

  Future<bool> updateMyApplicationStatus(String jobId, String status) async {
    if (!{'Wawancara', 'Diterima', 'Tidak diterima'}.contains(status)) {
      return false;
    }
    ApplicationItem? application;
    for (final item in applications) {
      if (item.job.id == jobId) {
        application = item;
        break;
      }
    }
    if (application == null) return false;
    if (status == 'Wawancara' && application.stepIndex < 1) return false;
    if (status != 'Wawancara' && application.stepIndex < 2) return false;
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) {
      final stepIndex = switch (status) {
        'Wawancara' => 2,
        'Diterima' => 3,
        'Tidak diterima' => 3,
        _ => application.stepIndex,
      };
      final index = applications.indexWhere((item) => item.job.id == jobId);
      if (index >= 0) {
        applications[index] = ApplicationItem(
          job: application.job,
          status: status,
          appliedAt: application.appliedAt,
          stepIndex: stepIndex,
          appliedAtEpoch: application.appliedAtEpoch,
        );
        notifyListeners();
        return true;
      }
      return false;
    }
    final result = await api.updateMyApplicationStatus(token, jobId, status);
    if (result.ok) await refreshPortalFromServer();
    return result.ok;
  }

  // ------------------------------------------------------------ Lowongan

  /// Lowongan hanya diunggah admin, jadi semuanya resmi dan langsung tayang.
  /// Mengembalikan `null` bila yang memanggil bukan admin.
  JobItem? postJob(JobDraft draft) {
    if (!(_currentUser?.isAdmin ?? false)) return null;
    final job = draft.toJob(id: _nextId('job'), postedAgo: 'Baru saja');
    _jobs.insert(0, job);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.createJob(token, job).catchError((_) {}));
    }
    return job;
  }

  void updateJob(JobItem updated) {
    if (!(_currentUser?.isAdmin ?? false)) return;
    _updateJob(updated.id, (_) => updated);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateJob(token, updated).catchError((_) {}));
    }
  }

  void deleteJob(String jobId) {
    if (!(_currentUser?.isAdmin ?? false)) return;
    _jobs.removeWhere((j) => j.id == jobId);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.deleteJob(token, jobId).catchError((_) {}));
    }
  }

  Future<bool> updateApplicationStatus({
    required String userId,
    required String jobId,
    required String status,
  }) async {
    ApplicationItem? application;
    for (final item in adminApplications) {
      if (item.userId == userId && item.job.id == jobId) {
        application = item;
        break;
      }
    }
    if (application == null || application.stepIndex >= 2) return false;
    final api = userApi;
    final token = _authToken;
    if (api == null || token == null) return false;
    final ok = await api.updateApplicationStatus(
      token: token,
      userId: userId,
      jobId: jobId,
      status: status,
    );
    if (ok) await refreshPortalFromServer();
    return ok;
  }

  void _updateJob(String jobId, JobItem Function(JobItem) change) {
    final index = _jobs.indexWhere((j) => j.id == jobId);
    if (index < 0) return;
    _jobs[index] = change(_jobs[index]);
    notifyListeners();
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
      category: user.canModerate ? PostCategory.pengumuman : category,
      media: List.unmodifiable(media),
    );
    _posts.insert(0, post);
    notifyListeners();
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.createPost(token, post).catchError((_) {}));
    }
    return post;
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
    _updatePost(
      postId,
      (post) => post.copyWith(
        comments: [
          ...post.comments,
          FeedComment(
            id: _nextId('c'),
            authorId: user.id,
            authorName: user.name,
            text: body,
            createdAgo: 'Baru saja',
          ),
        ],
      ),
    );
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.addComment(token, postId, body).catchError((_) {}));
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
    if (!(_currentUser?.isAdmin ?? false)) return const {};
    final result = <String, List<PostReport>>{};
    for (final r in _reports) {
      if (r.status != ReportStatus.pending || findPost(r.postId) == null) {
        continue;
      }
      result.putIfAbsent(r.postId, () => []).add(r);
    }
    return result;
  }

  /// Admin menilai laporan tidak beralasan; postingan tetap tayang.
  void dismissReports(String postId) {
    if (!(_currentUser?.isAdmin ?? false)) return;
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
    _notifications.insert(
      0,
      AppNotification(
        id: _nextId('n'),
        userId: recipientId,
        type: type,
        message: message,
        createdAgo: 'Baru saja',
        postId: postId,
        jobId: jobId,
      ),
    );
    notifyListeners();
  }

  /// Hanya penulis atau admin yang boleh menghapus.
  bool canDeletePost(FeedPost post) {
    final user = _currentUser;
    return user != null && (user.canModerate || user.id == post.authorId);
  }

  /// Penulis menghapus postingannya sendiri, atau staff/admin menghapus
  /// postingan yang tidak relevan (penulis diberi notifikasi).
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
    final visible = _users.where((u) => isPublicMember(u) && u.showInSearch);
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

  /// Admin mengubah data anggota, termasuk memberi/mencabut peran staff.
  /// Admin tidak bisa mengubah peran akunnya sendiri.
  void updateUser(PortalUser updated) {
    final me = _currentUser;
    final current = userById(updated.id);
    if (me == null || !me.isAdmin || current == null) return;
    if (current.id == me.id && updated.role != current.role) return;
    _replaceUser(updated);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateUserByAdmin(token, updated));
    }
  }

  /// Admin menjadikan anggota sebagai staff, atau mencabutnya.
  void setRole(String userId, UserRole role) {
    final target = userById(userId);
    if (target == null) return;
    updateUser(target.copyWith(role: role));
    if (userById(userId)?.role == role && target.role != role) {
      _notify(
        userId,
        NotificationType.moderation,
        role == UserRole.anggota
            ? 'Peranmu dikembalikan menjadi anggota.'
            : 'Admin menetapkanmu sebagai ${role.label} PAMAS.',
      );
    }
  }

  void _replaceUser(PortalUser updated) {
    final index = _users.indexWhere((u) => u.id == updated.id);
    if (index < 0) return;
    _users[index] = updated;
    _usersRevision++;
    if (_currentUser?.id == updated.id) _currentUser = updated;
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
      graduationYear: draft.graduationYear.trim(),
      experience: draft.experience.trim(),
      skills: draft.skills.trim(),
      workPreference: draft.workPreference.trim(),
      summary: draft.summary.trim(),
    );
    _users.add(user);
    _usersRevision++;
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
    final locked = me.role == UserRole.anggota && me.isVerified;
    final next = updated.copyWith(
      role: me.role,
      status: me.status,
      isVerified: me.isVerified,
      name: locked ? me.name : updated.name,
      nim: locked ? me.nim : updated.nim,
      gender: locked ? me.gender : updated.gender,
      birthPlace: locked ? me.birthPlace : updated.birthPlace,
      birthDate: locked ? me.birthDate : updated.birthDate,
      city: locked ? me.city : updated.city,
      graduationOrigin: locked ? me.graduationOrigin : updated.graduationOrigin,
      university: locked ? me.university : updated.university,
      educationLevel: locked ? me.educationLevel : updated.educationLevel,
      major: locked ? me.major : updated.major,
      graduationYear: locked ? me.graduationYear : updated.graduationYear,
    );
    _replaceUser(next);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateSelf(token, next));
    }
  }

  /// Anggota mengubah foto dan profil tambahan; data identitas/pendidikan
  /// telah dikunci di [updateMyProfile] setelah staff memverifikasi akun.
  void updateCurrentUserAvatar(Uint8List? bytes) {
    final me = _currentUser;
    if (me == null || me.canModerate) return;
    updateMyProfile(
      me.copyWith(avatarBytes: bytes, clearAvatarBytes: bytes == null),
    );
  }

  void updateCurrentUserProfile({
    required String name,
    required String nim,
    required String graduationOrigin,
    required String bio,
    required List<String> skills,
    required List<WorkExperience> workExperiences,
    required SocialLinks socialLinks,
  }) {
    final me = _currentUser;
    if (me == null || me.canModerate) return;
    updateMyProfile(
      me.copyWith(
        name: name,
        nim: nim,
        graduationOrigin: graduationOrigin,
        bio: bio,
        skills: skills.join(', '),
        workExperiences: workExperiences,
        socialLinks: socialLinks,
      ),
    );
  }

  void upsertProfileDocument({
    required DocumentType type,
    required String fileName,
    required String title,
    required Uint8List? bytes,
    required int sizeBytes,
  }) {
    final me = _currentUser;
    if (me == null || me.canModerate) return;
    final documents = [...me.documents];
    if (!type.allowMultiple) {
      documents.removeWhere((document) => document.type == type);
    }
    documents.add(
      ProfileDocument(
        id: _nextId('doc'),
        type: type,
        fileName: fileName,
        title: title,
        bytes: bytes,
        sizeBytes: sizeBytes,
        uploadedAt: 'Baru saja',
      ),
    );
    updateMyProfile(me.copyWith(documents: documents));
  }

  void removeProfileDocument(String documentId) {
    final me = _currentUser;
    if (me == null || me.canModerate) return;
    updateMyProfile(
      me.copyWith(
        documents: me.documents
            .where((document) => document.id != documentId)
            .toList(),
      ),
    );
  }

  List<SupportMessage> supportMessagesFor(
    SupportChannel channel, {
    String? userId,
  }) {
    final ownerId = userId ?? _currentUser?.id;
    if (ownerId == null) return const [];
    return List.unmodifiable(
      _supportMessages.where(
        (message) => message.channel == channel && message.userId == ownerId,
      ),
    );
  }

  List<SupportThread> supportThreadsFor(SupportChannel channel) {
    final lastByMember = <String, SupportMessage>{};
    for (final message in _supportMessages) {
      if (message.channel == channel) lastByMember[message.userId] = message;
    }
    final threads = <SupportThread>[];
    for (final entry in lastByMember.entries) {
      final member = _users.where((user) => user.id == entry.key).firstOrNull;
      if (member == null) continue;
      threads.add(
        SupportThread(
          userId: member.id,
          userName: member.name,
          lastMessage: entry.value,
        ),
      );
    }
    threads.sort(
      (a, b) => b.lastMessage.sentAt.compareTo(a.lastMessage.sentAt),
    );
    return List.unmodifiable(threads);
  }

  void sendSupportMessage({
    required SupportChannel channel,
    required String text,
  }) {
    final sender = _currentUser;
    final body = text.trim();
    if (sender == null || sender.canModerate || body.isEmpty) return;
    _supportMessages.add(
      SupportMessage(
        id: _nextId('support'),
        userId: sender.id,
        channel: channel,
        senderName: sender.name,
        text: body,
        isFromTeam: false,
        sentAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  void replySupportMessage({
    required SupportChannel channel,
    required String targetUserId,
    required String text,
  }) {
    final sender = _currentUser;
    final body = text.trim();
    final canReply =
        sender != null &&
        ((channel == SupportChannel.staff && sender.isStaff) ||
            (channel == SupportChannel.admin && sender.isAdmin));
    if (!canReply || body.isEmpty) return;
    _supportMessages.add(
      SupportMessage(
        id: _nextId('support'),
        userId: targetUserId,
        channel: channel,
        senderName: sender.name,
        text: body,
        isFromTeam: true,
        sentAt: DateTime.now(),
      ),
    );
    notifyListeners();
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

  /// Hapus akun sendiri beserta postingan, komentar, suka, laporan, dan
  /// notifikasinya. Admin tidak bisa menghapus akunnya sendiri dari sini.
  void deleteMyAccount() {
    final me = _currentUser;
    if (me == null || me.isAdmin) return;
    _users.removeWhere((u) => u.id == me.id);
    _usersRevision++;
    _posts.removeWhere((p) => p.authorId == me.id);
    for (var i = 0; i < _posts.length; i++) {
      final p = _posts[i];
      _posts[i] = p.copyWith(
        likedBy: {...p.likedBy}..remove(me.id),
        comments: p.comments.where((c) => c.authorId != me.id).toList(),
      );
    }
    _reports.removeWhere(
      (r) => r.reporterId == me.id || findPost(r.postId) == null,
    );
    _notifications.removeWhere((n) => n.userId == me.id);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.deleteSelf(token));
    }
    signOut();
  }

  /// Staff boleh memverifikasi pendaftar; mengubah ke dibatasi/diblokir
  /// (atau membuka kembali) hanya admin.
  bool canSetStatus(PortalUser target, AccountStatus status) {
    final user = _currentUser;
    if (user == null || !user.canModerate || target.id == user.id) {
      return false;
    }
    if (target.canModerate && !user.isAdmin) return false;
    if (user.isAdmin) return true;
    return target.status == AccountStatus.pending &&
        status == AccountStatus.active;
  }

  void setAccountStatus(String userId, AccountStatus status) {
    final target = userById(userId);
    if (target == null || !canSetStatus(target, status)) return;
    final updated = target.copyWith(
      status: status,
      isVerified: status == AccountStatus.active ? true : target.isVerified,
    );
    _replaceUser(updated);
    final api = userApi;
    final token = _authToken;
    if (api != null && token != null) {
      unawaited(api.updateUserByAdmin(token, updated));
    }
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
    if (!(_currentUser?.isAdmin ?? false)) {
      return (user: null, error: 'Hanya admin yang bisa menambah akun.');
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
          _usersRevision++;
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
    _usersRevision++;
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
      _usersRevision++;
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
  });

  final String title;

  /// Mitra terdaftar atau perusahaan non-mitra (nama diketik manual).
  final CompanyChoice company;
  final String location;
  final String workType;
  final String workMode;
  final String description;
  final List<String> requirements;
  final List<String> benefits;

  JobItem toJob({required String id, required String postedAgo}) {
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
      badgeType: partner?.isOfficialPartner ?? false
          ? JobBadgeType.officialPartner
          : JobBadgeType.alumniReferral,
      badgeLabel: partner?.isOfficialPartner ?? false
          ? 'Mitra Resmi Aspirasi'
          : 'Alumni Referral',
      logoText: partner?.logoText ?? (initials.isEmpty ? '?' : initials),
      logoSubtext: partner?.logoSubtext ?? '',
      logoColor: partner?.logoColor ?? AppColors.accent,
      description: description.trim(),
      requirements: requirements,
      benefits: benefits,
      verified: partner != null,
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
