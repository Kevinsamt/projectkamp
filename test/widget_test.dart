import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sambung_app/main.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_upload_page.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/moderation_widgets.dart';

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Tombol masuk hanya ada di tab Profil.
Future<void> _openLogin(WidgetTester tester) async {
  await tester.tap(find.text('Profil'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Masuk / Daftar'));
  await tester.pumpAndSettle();
}

Future<void> _goToBeranda(WidgetTester tester) async {
  await tester.tap(find.text('Beranda'));
  await tester.pumpAndSettle();
}

/// Tamu: login lewat tab Profil (akun demo Google), lalu kembali ke Beranda.
Future<void> _loginWithGoogle(WidgetTester tester) async {
  await _openLogin(tester);
  await tester.tap(find.text('Lanjut dengan Google'));
  await tester.pumpAndSettle();
  await _goToBeranda(tester);
}

/// Login via OTP, membaca kode dari banner mode demo.
Future<void> _loginWithOtp(
  WidgetTester tester, {
  required String contact,
  bool whatsapp = false,
}) async {
  await _openLogin(tester);
  if (whatsapp) {
    await tester.tap(find.text('WhatsApp'));
    await tester.pump();
  }
  await tester.enterText(find.byType(TextFormField), contact);
  await tester.tap(find.textContaining('Kirim kode via'));
  await tester.pumpAndSettle();
  expect(find.text('Masukkan kode verifikasi'), findsOneWidget);
  await tester.enterText(find.byKey(const Key('otp-input')), _demoCode(tester));
  await tester.pumpAndSettle();
}

String _demoCode(WidgetTester tester) {
  final text = tester.widget<Text>(find.byKey(const Key('otp-demo-code')));
  return RegExp(r'(\d{6})$').firstMatch(text.data!)!.group(1)!;
}

Future<void> _logoutAlumni(WidgetTester tester) async {
  await tester.tap(find.text('Profil'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Keluar'));
  await tester.pumpAndSettle();
}

/// Galeri palsu: setiap "pilih foto" mengembalikan 2 foto PNG kecil.
class _FakeMediaService extends MediaService {
  static final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=',
  );

  @override
  Future<MediaPickResult> pickPhotos({required int remaining}) async =>
      MediaPickResult([
        for (var i = 0; i < 2 && i < remaining; i++)
          PostMedia(
            type: PostMediaType.image,
            bytes: _png,
            sizeBytes: _png.length,
          ),
      ]);
}

PostMedia _photo() => const PostMedia(type: PostMediaType.image);
PostMedia _video() => const PostMedia(type: PostMediaType.video, path: 'v');

void main() {
  testWidgets('Guest lands on Beranda without login; salaries hidden', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());

    expect(find.text('Lanjut dengan Google'), findsNothing);
    // Bar atas: ikon notifikasi, bukan tombol Masuk.
    expect(find.byKey(const Key('notification-bell')), findsOneWidget);
    expect(find.text('Masuk'), findsNothing);

    // Beranda = feed postingan; lowongan hanya di tab Lowongan.
    expect(find.text('Kabar Pasukan'), findsOneWidget);
    // Universitas tampil di bawah nama penulis.
    final andiPost = find.ancestor(
      of: find.textContaining('resmi bergabung'),
      matching: find.byType(FeedPostCard),
    );
    expect(
      find.descendant(
        of: andiPost,
        matching: find.text('Universitas Sumatera Utara'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('resmi bergabung'), findsOneWidget);
    expect(find.text('Digital Marketing Specialist'), findsNothing);

    await tester.tap(find.text('Lowongan'));
    await tester.pumpAndSettle();
    expect(find.text('Digital Marketing Specialist'), findsOneWidget);
    expect(find.textContaining('/bulan'), findsNothing);
    expect(find.textContaining('Rp'), findsNothing);

    await tester.tap(find.text('Digital Marketing Specialist').first);
    await tester.pumpAndSettle();
    expect(find.text('Detail Lowongan'), findsOneWidget);
    expect(find.text('Estimasi Gaji'), findsNothing);
    expect(find.textContaining('Rp'), findsNothing);
  });

  testWidgets('OTP login: validates, rejects unregistered, needs right code', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _openLogin(tester);

    await tester.tap(find.text('Kirim kode via Gmail'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan alamat email yang valid'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'orang.asing@gmail.com');
    await tester.tap(find.text('Kirim kode via Gmail'));
    await tester.pumpAndSettle();
    expect(find.textContaining('belum terdaftar'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'andi@example.com');
    await tester.tap(find.text('Kirim kode via Gmail'));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan kode verifikasi'), findsOneWidget);

    final code = _demoCode(tester);
    final wrong = code == '000000' ? '111111' : '000000';
    await tester.enterText(find.byKey(const Key('otp-input')), wrong);
    await tester.pumpAndSettle();
    expect(
      find.text('Kode salah. Periksa kembali pesan Anda.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('otp-input')), code);
    await tester.pumpAndSettle();
    expect(find.text('Andi Pratama'), findsWidgets); // tab Profil
    await _goToBeranda(tester);
    expect(find.text('Mulai posting, Andi...'), findsOneWidget);
  });

  testWidgets(
    'Guest applying is asked to log in, then the apply goes through',
    (tester) async {
      _usePhoneSize(tester);
      await tester.pumpWidget(const SambungApp());

      await tester.tap(find.text('Lowongan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Junior Data Analyst'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kirim Lamaran Sekarang'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Masuk dulu untuk mengirim lamaran ke PT Pelindo Multi Terminal.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Lanjut dengan Google'));
      await tester.pumpAndSettle();

      expect(find.text('Detail Lowongan'), findsOneWidget);
      expect(find.text('Lamaran Sudah Terkirim'), findsOneWidget);
    },
  );

  testWidgets('Guest can close login screen and keep browsing', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Anda belum masuk'), findsOneWidget);

    await tester.tap(find.text('Masuk / Daftar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tutup'));
    await tester.pumpAndSettle();
    expect(find.text('Anda belum masuk'), findsOneWidget);
  });

  testWidgets('Admin logs in with WhatsApp OTP and sees admin panel', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginWithOtp(tester, contact: '0812-0000-0001', whatsapp: true);

    expect(find.text('Panel Admin PAMAS'), findsOneWidget);
    expect(find.text('Kabar Pasukan'), findsNothing);

    await tester.tap(find.text('Postingan'));
    await tester.pumpAndSettle();
    expect(find.text('Pengumuman'), findsWidgets);
  });

  testWidgets('Submitted job stays hidden until admin approves it', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginWithGoogle(tester);

    // Alumni mengajukan lowongan.
    await tester.tap(find.text('Lowongan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Punya info loker? Ajukan di sini'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('job-title')),
      'Teller Cabang Medan',
    );
    await tester.enterText(find.byKey(const Key('job-location')), 'Medan');
    await tester.enterText(
      find.byKey(const Key('job-description')),
      'Melayani transaksi nasabah.',
    );
    await tester.tap(find.byKey(const Key('job-submit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('menunggu verifikasi admin'), findsOneWidget);
    expect(find.text('Teller Cabang Medan'), findsNothing);
    expect(
      store.allJobs.firstWhere((j) => j.title == 'Teller Cabang Medan').status,
      JobStatus.pending,
    );

    // Admin memverifikasi.
    await _logoutAlumni(tester);
    await _loginWithOtp(tester, contact: 'admin.pamas@gmail.com');
    await tester.tap(find.text('Verifikasi').last);
    await tester.pumpAndSettle();

    final card = find.ancestor(
      of: find.text('Teller Cabang Medan'),
      matching: find.byType(ModerationJobCard),
    );
    await tester.tap(find.descendant(of: card, matching: find.text('Setujui')));
    await tester.pumpAndSettle();

    expect(
      store.approvedJobs.map((j) => j.title),
      contains('Teller Cabang Medan'),
    );
  });

  testWidgets('Job detail opens PT profile; companies list works', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginWithGoogle(tester);
    await tester.tap(find.text('Lowongan'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Digital Marketing Specialist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat PT'));
    await tester.pumpAndSettle();
    expect(find.text('Profil Perusahaan'), findsOneWidget);
    expect(find.text('Tentang PT Bank Sumut'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lihat PT'));
    await tester.pumpAndSettle();
    expect(find.text('Mitra Perusahaan (PT)'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await _logoutAlumni(tester);
    expect(find.byKey(const Key('notification-bell')), findsOneWidget);
    expect(find.text('Kabar Pasukan'), findsOneWidget);
  });

  testWidgets('Feed: guest like asks login; member posts and comments', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));

    // Tamu menekan Suka → diminta login → like langsung tercatat.
    final sariPost = find.ancestor(
      of: find.textContaining('tips persiapan Management Trainee'),
      matching: find.byType(FeedPostCard),
    );
    await tester.tap(
      find.descendant(of: sariPost, matching: find.text('Suka')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Masuk untuk menyukai postingan.'), findsOneWidget);
    await tester.tap(find.text('Lanjut dengan Google'));
    await tester.pumpAndSettle();
    // Like yang tertunda langsung tercatat setelah login.
    expect(store.findPost('post-3')!.likedBy, contains('u-andi'));

    // Membuat postingan baru.
    await tester.tap(find.text('Mulai posting, Andi...'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('post-content')),
      'Lowongan magang di kantor saya segera dibuka, pantau tab Lowongan ya!',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('post-publish')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Lowongan magang di kantor saya'),
      findsOneWidget,
    );
    expect(store.posts.first.authorId, 'u-andi');

    // Berkomentar di postingan Sari.
    await tester.tap(
      find.descendant(of: sariPost, matching: find.text('Komentar')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('comment-input')),
      'Banyak latihan tes logika ya!',
    );
    await tester.tap(find.byTooltip('Kirim komentar'));
    await tester.pumpAndSettle();
    expect(find.text('Banyak latihan tes logika ya!'), findsOneWidget);
    expect(store.findPost('post-3')!.comments, hasLength(1));
  });

  test('Only the author or an admin can delete a post', () {
    final store = PortalStore();
    final sariPost = store.findPost('post-3')!;
    store.signIn(sampleUsers.firstWhere((u) => u.id == 'u-andi'));
    expect(store.canDeletePost(sariPost), isFalse);
    store.deletePost('post-3');
    expect(store.findPost('post-3'), isNotNull);

    store.signIn(sampleUsers.firstWhere((u) => u.isAdmin));
    store.deletePost('post-3');
    expect(store.findPost('post-3'), isNull);
    store.dispose();
  });

  group('MockOtpService', () {
    test('accepts the right code once and limits attempts', () async {
      final otp = MockOtpService();
      final ticket = await otp.sendCode(OtpChannel.whatsapp, '6281234567890');
      final code = ticket.debugCode!;
      for (var i = 0; i < OtpService.maxAttempts; i++) {
        expect(
          await otp.verifyCode(ticket, code == '000000' ? '111111' : '000000'),
          OtpVerifyResult.invalid,
        );
      }
      expect(
        await otp.verifyCode(ticket, code),
        OtpVerifyResult.tooManyAttempts,
      );
    });

    test('expires codes after validity window', () async {
      var now = DateTime(2026, 1, 1, 8);
      final otp = MockOtpService(clock: () => now);
      final ticket = await otp.sendCode(OtpChannel.email, 'a@gmail.com');
      now = now.add(OtpService.validity + const Duration(seconds: 1));
      expect(
        await otp.verifyCode(ticket, ticket.debugCode!),
        OtpVerifyResult.expired,
      );
    });
  });

  test('parseMemberCsv validates rows and never creates admins', () {
    final rows = parseMemberCsv(
      'nama,email,whatsapp,universitas\n'
      'Budi,budi@gmail.com,081311112222,Universitas Sumatera Utara,admin\n'
      'Rina,bukan-email,081322223333,mahasiswa\n'
      'Tono,tono@gmail.com,0813\n',
    );
    expect(rows, hasLength(3));
    // Kolom ke-4 = universitas; kolom setelahnya (mis. "admin") diabaikan.
    expect(rows[0].user!.university, 'Universitas Sumatera Utara');
    expect(rows[0].user!.role, UserRole.anggota);
    expect(rows[0].user!.whatsapp, '6281311112222');
    expect(rows[1].error, 'Email tidak valid');
    expect(rows[2].error, 'Nomor WA tidak valid');
  });

  testWidgets('Member search finds people and opens their public profile', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());

    await tester.tap(find.byKey(const Key('member-search-bar')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('member-search-input')),
      'sari',
    );
    await tester.pumpAndSettle();
    expect(find.text('Sari Lubis'), findsOneWidget);
    expect(find.text('Andi Pratama'), findsNothing);

    // Admin tidak muncul di pencarian publik.
    await tester.enterText(
      find.byKey(const Key('member-search-input')),
      'admin',
    );
    await tester.pumpAndSettle();
    expect(find.text('Admin PAMAS'), findsNothing);
    expect(find.text('Anggota tidak ditemukan.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('member-search-input')), '');
    await tester.pumpAndSettle();
    expect(find.text('Admin PAMAS'), findsNothing);
    await tester.enterText(
      find.byKey(const Key('member-search-input')),
      'sari',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sari Lubis'));
    await tester.pumpAndSettle();
    expect(find.text('Profil Anggota'), findsOneWidget);
    expect(find.textContaining('tips persiapan Management'), findsOneWidget);
    // Di kartu profil + di bawah nama pada postingannya.
    expect(find.text('Universitas Negeri Medan'), findsNWidgets(2));
    // Kontak pribadi, angkatan, dan status alumni/mahasiswa tidak tampil.
    expect(find.textContaining('sari.lubis@gmail.com'), findsNothing);
    expect(find.textContaining('Semester'), findsNothing);
    expect(find.textContaining('Mahasiswa'), findsNothing);
  });

  testWidgets('Post with photos shows a grid and opens the viewer', (
    tester,
  ) async {
    _usePhoneSize(tester);
    debugMediaServiceOverride = _FakeMediaService();
    addTearDown(() => debugMediaServiceOverride = null);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginWithGoogle(tester);
    // Tunggu snackbar "Login berhasil" hilang agar tidak menutupi tombol.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mulai posting, Andi...'));
    await tester.pumpAndSettle();
    expect(find.text('Foto 0/10'), findsOneWidget);
    expect(find.text('Video 0/5'), findsOneWidget);

    await tester.tap(find.byKey(const Key('post-add-photo')));
    await tester.pumpAndSettle();
    expect(find.text('Foto 2/10'), findsOneWidget);

    // Postingan hanya foto (tanpa teks) tetap boleh.
    await tester.tap(find.byKey(const Key('post-publish')));
    await tester.pumpAndSettle();
    expect(store.posts.first.media, hasLength(2));

    await tester.tap(find.byKey(const Key('post-media-1')).first);
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);
  });

  test('Media limits: max 10 photos and 5 videos per post', () {
    final store = PortalStore();
    store.signIn(sampleUsers.firstWhere((u) => u.id == 'u-andi'));

    expect(
      store.createPost(
        '',
        PostCategory.berbagi,
        media: List.filled(10, _photo()),
      ),
      isNotNull,
    );
    expect(
      store.createPost(
        '',
        PostCategory.berbagi,
        media: List.filled(11, _photo()),
      ),
      isNull,
    );
    expect(
      store.createPost(
        'ok',
        PostCategory.berbagi,
        media: List.filled(5, _video()),
      ),
      isNotNull,
    );
    expect(
      store.createPost(
        'ok',
        PostCategory.berbagi,
        media: List.filled(6, _video()),
      ),
      isNull,
    );
    expect(store.createPost('   ', PostCategory.berbagi), isNull);
    store.dispose();
  });

  test('University is searchable and edits show up on existing posts', () {
    final store = PortalStore();
    expect(store.searchMembers('negeri medan').map((u) => u.name), [
      'Sari Lubis',
    ]);
    final andi = store.userById('u-andi')!;
    store.updateUser(andi.copyWith(university: 'Universitas Medan Area'));
    expect(store.userById('u-andi')!.university, 'Universitas Medan Area');
    expect(store.searchMembers('medan area').single.id, 'u-andi');
    store.dispose();
  });

  testWidgets('Notification bell: guest is sent to Profil, member sees list', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());

    // Tamu → halaman notifikasi mengarahkan ke tab Profil.
    await tester.tap(find.byKey(const Key('notification-bell')));
    await tester.pumpAndSettle();
    expect(find.text('Anda belum masuk'), findsOneWidget);
    await tester.tap(find.text('Buka Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk / Daftar'), findsOneWidget);

    // Login → badge 2 notifikasi belum dibaca.
    await tester.tap(find.text('Masuk / Daftar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lanjut dengan Google'));
    await tester.pumpAndSettle();
    await _goToBeranda(tester);
    final badge = find.descendant(
      of: find.byKey(const Key('notification-bell')),
      matching: find.text('2'),
    );
    expect(badge, findsOneWidget);

    await tester.tap(find.byKey(const Key('notification-bell')));
    await tester.pumpAndSettle();
    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('Sari Lubis menyukai postinganmu.'), findsOneWidget);

    // Setelah dibuka, semua ditandai sudah dibaca.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(badge, findsNothing);
  });

  test('Likes, comments and job reviews notify the right person', () {
    final store = PortalStore();
    final andi = store.userById('u-andi')!;
    final sari = store.userById('u-sari')!;
    final admin = sampleUsers.firstWhere((u) => u.isAdmin);

    // Sari menyukai & mengomentari postingan Andi.
    store.signIn(sari);
    store.toggleLike('post-2'); // sudah disukai → batal, tanpa notifikasi
    store.toggleLike('post-2'); // suka lagi → notifikasi
    store.addComment('post-2', 'Keren!');
    // Menyukai postingan sendiri tidak menghasilkan notifikasi.
    store.toggleLike('post-3');
    expect(store.myNotifications, isEmpty);

    // Admin menyetujui loker yang diajukan Sari.
    store.signIn(admin);
    store.approveJob('job-p1');

    store.signIn(andi);
    expect(store.unreadNotificationCount, 4); // 2 contoh + suka + komentar
    expect(store.myNotifications.first.message, contains('Keren!'));
    store.markAllNotificationsRead();
    expect(store.unreadNotificationCount, 0);

    store.signIn(sari);
    expect(store.myNotifications.single.type, NotificationType.jobApproved);
    store.dispose();
  });
}
