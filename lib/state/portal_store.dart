import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// State aplikasi (in-memory) untuk prototipe: anggota, lowongan, sesi login.
///
/// Saat backend tersedia, ganti isi method di sini dengan pemanggilan API —
/// widget cukup membaca/menulis lewat [PortalScope].
class PortalStore extends ChangeNotifier {
  PortalStore({OtpService? otpService})
    : otpService = otpService ?? MockOtpService();

  final OtpService otpService;

  final List<PortalUser> _users = [...sampleUsers];
  final List<JobItem> _jobs = [...sampleJobs];
  PortalUser? _currentUser;
  int _idCounter = 0;

  PortalUser? get currentUser => _currentUser;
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

  bool get isGuest => _currentUser == null;

  void signIn(PortalUser user) {
    _currentUser = user;
    _resetPersonalData(user);
    notifyListeners();
  }

  void signOut() {
    _currentUser = null;
    _resetPersonalData(null);
    notifyListeners();
  }

  // --------------------------------------------- Data pribadi (perlu login)

  // Set & list ini dimutasi (bukan diganti) supaya halaman yang sedang
  // terbuka tetap memegang referensi yang sama.
  final Set<String> savedJobIds = {};
  final Set<String> appliedJobIds = {};
  final List<ApplicationItem> applications = [];

  /// Demo: akun Andi punya satu lamaran & satu loker tersimpan.
  void _resetPersonalData(PortalUser? user) {
    savedJobIds.clear();
    appliedJobIds.clear();
    applications.clear();
    if (user?.id == 'u-andi') {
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
      ),
    );
    notifyListeners();
    return true;
  }

  // ------------------------------------------------------------ Lowongan

  /// Lowongan hanya diunggah admin, jadi semuanya resmi dan langsung tayang.
  /// Mengembalikan `null` bila yang memanggil bukan admin.
  JobItem? postJob(JobDraft draft) {
    if (!(_currentUser?.isAdmin ?? false)) return null;
    final job = draft.toJob(id: _nextId('job'), postedAgo: 'Baru saja');
    _jobs.insert(0, job);
    notifyListeners();
    return job;
  }

  void updateJob(JobItem updated) {
    if (!(_currentUser?.isAdmin ?? false)) return;
    _updateJob(updated.id, (_) => updated);
  }

  void deleteJob(String jobId) {
    if (!(_currentUser?.isAdmin ?? false)) return;
    _jobs.removeWhere((j) => j.id == jobId);
    notifyListeners();
  }

  void _updateJob(String jobId, JobItem Function(JobItem) change) {
    final index = _jobs.indexWhere((j) => j.id == jobId);
    if (index < 0) return;
    _jobs[index] = change(_jobs[index]);
    notifyListeners();
  }

  // ------------------------------------------------------- Feed Beranda

  final List<FeedPost> _posts = [...samplePosts];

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

  // --------------------------------------------------------- Notifikasi

  final List<AppNotification> _notifications = [...sampleNotifications];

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
    if (changed) notifyListeners();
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
    notifyListeners();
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

  void updateUser(PortalUser updated) {
    final index = _users.indexWhere((u) => u.id == updated.id);
    if (index < 0) return;
    _users[index] = updated;
    if (_currentUser?.id == updated.id) _currentUser = updated;
    notifyListeners();
  }

  /// Pendaftaran mandiri (setelah OTP). Akun berstatus menunggu verifikasi
  /// staff. Mengembalikan `null` bila email/nomor sudah terdaftar.
  PortalUser? registerMember({
    required String name,
    required String email,
    required String whatsapp,
    String university = '',
    String education = '',
    String skills = '',
    String workPreference = '',
  }) {
    final taken = _users.any(
      (u) =>
          u.email.toLowerCase() == email.trim().toLowerCase() ||
          normalizePhone(u.whatsapp) == normalizePhone(whatsapp),
    );
    if (taken) return null;
    final user = PortalUser(
      id: _nextId('u'),
      name: name.trim(),
      email: email.trim(),
      whatsapp: normalizePhone(whatsapp),
      role: UserRole.anggota,
      status: AccountStatus.pending,
      university: university.trim(),
      education: education.trim(),
      skills: skills.trim(),
      workPreference: workPreference.trim(),
    );
    _users.add(user);
    notifyListeners();
    return user;
  }

  /// Anggota memperbarui profilnya sendiri.
  void updateMyProfile(PortalUser updated) {
    final me = _currentUser;
    if (me == null || me.id != updated.id) return;
    // Peran & status tidak bisa diubah sendiri.
    updateUser(updated.copyWith(role: me.role, status: me.status));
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
    updateUser(target.copyWith(status: status));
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

  /// Tambah anggota hasil upload data. Kontak yang sudah terdaftar dilewati.
  /// Mengembalikan jumlah anggota yang benar-benar ditambahkan.
  int importUsers(List<PortalUser> incoming) {
    var added = 0;
    for (final user in incoming) {
      final exists = _users.any(
        (u) =>
            u.email.toLowerCase() == user.email.toLowerCase() ||
            normalizePhone(u.whatsapp) == normalizePhone(user.whatsapp),
      );
      if (exists) continue;
      _users.add(
        PortalUser(
          id: _nextId('u'),
          name: user.name,
          email: user.email,
          whatsapp: normalizePhone(user.whatsapp),
          // Upload data tidak pernah membuat admin.
          role: UserRole.anggota,
          university: user.university,
        ),
      );
      added++;
    }
    if (added > 0) notifyListeners();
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
