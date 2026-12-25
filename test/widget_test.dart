import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sambung_app/main.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_upload_page.dart';
import 'package:sambung_app/screens/admin/job_stats_page.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 3200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Aplikasi HP langsung membuka Beranda; bila layar login belum tampil,
/// buka lewat halaman informasi (web) atau tab Profil → Masuk / Daftar.
Future<void> _openLogin(WidgetTester tester) async {
  await tester.pumpAndSettle();
  if (find.byKey(const Key('login-identifier')).evaluate().isNotEmpty) return;
  if (find.byKey(const Key('landing-enter-header')).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const Key('landing-enter-header')));
    await tester.pumpAndSettle();
    return;
  }
  if (find.text('Masuk / Daftar').evaluate().isEmpty) {
    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.text('Masuk / Daftar'));
  await tester.pumpAndSettle();
}

Future<void> _goToBeranda(WidgetTester tester) async {
  await tester.tap(find.text('Beranda'));
  await tester.pumpAndSettle();
}

/// Satu pintu masuk: email / nomor WhatsApp + kata sandi, lalu kode OTP
/// WhatsApp (mode demo menampilkan kodenya di layar).
Future<void> _submitPasswordLogin(
  WidgetTester tester, {
  String identifier = 'andi@example.com',
  String password = 'pamas123',
}) async {
  await tester.enterText(find.byKey(const Key('login-identifier')), identifier);
  await tester.enterText(find.byKey(const Key('login-password')), password);
  await tester.tap(find.byKey(const Key('login-submit')));
  await tester.pumpAndSettle();
  if (find.byKey(const Key('otp-input')).evaluate().isNotEmpty) {
    await tester.enterText(
      find.byKey(const Key('otp-input')),
      _demoCode(tester),
    );
    await tester.pumpAndSettle();
  }
}

/// Tamu: login lewat tab Profil sebagai Andi, lalu kembali ke Beranda.
Future<void> _loginWithGoogle(WidgetTester tester) async {
  await _openLogin(tester);
  await _submitPasswordLogin(tester);
  await _goToBeranda(tester);
}

/// Masuk sebagai akun tertentu dari tab Profil (kata sandi demo + OTP).
Future<void> _loginAs(WidgetTester tester, String contact) async {
  await _openLogin(tester);
  await _submitPasswordLogin(tester, identifier: contact);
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

/// Isi kelima langkah formulir pendaftaran. Kontak yang sudah terverifikasi
/// (terkunci) dilewati otomatis karena field-nya nonaktif.
Future<void> _fillRegistration(
  WidgetTester tester, {
  required String name,
  String? email,
  String? phone,
}) async {
  Future<void> next(int step) async {
    final button = find.byKey(Key('register-next-$step'));
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  // 1. Data diri
  await tester.enterText(find.byKey(const Key('register-name')), name);
  await tester.tap(find.byKey(const Key('register-gender-lakiLaki')));
  await tester.enterText(
    find.byKey(const Key('register-birth-place')),
    'Medan',
  );
  await tester.tap(find.byKey(const Key('register-birth-date')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('register-city')), 'Medan');
  await tester.enterText(
    find.byKey(const Key('register-nik')),
    '1234567890123456',
  );
  await next(0);
  expect(tester.widget<Stepper>(find.byType(Stepper)).currentStep, 1);
  // 2. Kontak
  if (email != null) {
    await tester.enterText(find.byKey(const Key('register-email')), email);
  }
  if (phone != null) {
    await tester.enterText(find.byKey(const Key('register-phone')), phone);
  }
  await tester.enterText(
    find.byKey(const Key('register-password')),
    'sandibaru123',
  );
  await next(1);
  // 3. Pendidikan
  await tester.tap(find.byKey(const Key('register-level')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('S1').last);
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byKey(const Key('register-university')),
    'Universitas Sumatera Utara',
  );
  await tester.enterText(find.byKey(const Key('register-major')), 'Akuntansi');
  await tester.enterText(find.byKey(const Key('register-grad-year')), '2024');
  await next(2);
  // 4. Karier
  await tester.enterText(
    find.byKey(const Key('register-skills')),
    'Excel, pembukuan',
  );
  await next(3);
  // 5. Konfirmasi
  await tester.tap(find.byKey(const Key('register-agree')));
  await tester.pump();
}

PostMedia _photo() => const PostMedia(type: PostMediaType.image);
PostMedia _video() => const PostMedia(type: PostMediaType.video, path: 'v');

void main() {
  testWidgets('Web: halaman informasi tampil sebelum Beranda', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp(showLanding: true));

    expect(
      find.text('Lowongan resmi dan kabar sesama anggota PAMAS'),
      findsOneWidget,
    );
    // Kartu melayang di hero + section "Lowongan terbaru" yang terkunci.
    expect(find.text('Lowongan terbaru'), findsWidgets);
    // Angka karangan sudah tidak ada (anti-slop R-17).
    expect(find.text('mitra perusahaan'), findsNothing);
    // Belum masuk portal: belum ada bar atas dengan notifikasi.
    expect(find.byKey(const Key('notification-bell')), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Tentang PAMAS'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    // Halaman informasi panjang: gulir balik ke tombol di hero.
    await tester.scrollUntilVisible(
      find.byKey(const Key('landing-enter')),
      -400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    // Di web: tombol "Buka Beranda" membuka Beranda & UMKM; fitur lain terkunci.
    await tester.tap(find.byKey(const Key('landing-enter')));
    await tester.pumpAndSettle();
    expect(find.text('Kabar Pasukan'), findsWidgets);
    expect(find.byKey(const Key('top-bar-info')), findsOneWidget);

    // Tab UMKM terbuka tanpa login.
    await tester.tap(find.byKey(const Key('quick-nav-umkm')));
    await tester.pumpAndSettle();
    expect(find.text('Etalase UMKM Segera Hadir'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Lowongan & Pelatihan tetap terkunci sebelum login.
    await tester.tap(find.text('Lowongan'));
    await tester.pumpAndSettle();
    expect(find.text('Anda belum masuk'), findsOneWidget);
    await tester.tap(find.text('Masuk / Daftar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('login-identifier')), findsOneWidget);
    await _submitPasswordLogin(tester);
    await _goToBeranda(tester);
    expect(find.byKey(const Key('notification-bell')), findsOneWidget);
    expect(find.byKey(const Key('top-bar-info')), findsOneWidget);

    // Dari portal bisa kembali ke halaman informasi.
    await tester.tap(find.byKey(const Key('top-bar-info')));
    await tester.pumpAndSettle();
    expect(find.text('Tentang PAMAS'), findsWidgets);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notification-bell')), findsOneWidget);
  });

  testWidgets('Web: halaman informasi rapi di layar desktop', (tester) async {
    tester.view.physicalSize = const Size(1366, 4000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SambungApp(showLanding: true));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Cara bergabung'), findsWidgets);
    // Isi lowongan & kabar tidak tampil sebelum login.
    expect(find.textContaining('resmi bergabung'), findsNothing);
    expect(find.text('Digital Marketing Specialist'), findsNothing);
    await tester.tap(find.byKey(const Key('landing-enter-header')));
    await tester.pumpAndSettle();
    await _submitPasswordLogin(tester);
    expect(find.byKey(const Key('notification-bell')), findsOneWidget);
    expect(find.byKey(const Key('top-bar-info')), findsOneWidget);
  });

  testWidgets(
    'Aplikasi: langsung ke Beranda tanpa halaman informasi & tanpa wajib login di awal',
    (tester) async {
      _usePhoneSize(tester);
      await tester.pumpWidget(const SambungApp());
      await tester.pumpAndSettle();
      expect(
        find.text('Lowongan resmi dan kabar sesama anggota PAMAS'),
        findsNothing,
      );
      // Layar pertama APK = langsung Beranda (Kabar Pasukan), bukan layar login.
      expect(find.byKey(const Key('login-identifier')), findsNothing);
      expect(find.text('Kabar Pasukan'), findsWidgets);

      // Masuk lewat tab Profil -> Masuk / Daftar.
      await _openLogin(tester);
      await _submitPasswordLogin(tester);
      await _goToBeranda(tester);
      expect(find.text('Kabar Pasukan'), findsWidgets);
      expect(find.byKey(const Key('top-bar-info')), findsNothing);

      // Keluar → tetap kembali ke Beranda tanpa memaksa layar informasi/login-gate.
      await _logoutAlumni(tester);
      expect(find.text('Kabar Pasukan'), findsWidgets);
      expect(find.byKey(const Key('login-identifier')), findsNothing);
    },
  );

  testWidgets('Member sees Beranda & jobs after login; salaries hidden', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginWithGoogle(tester);

    // Beranda = feed postingan; lowongan hanya di tab Lowongan.
    expect(find.text('Kabar Pasukan'), findsWidgets);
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

  testWidgets('Password login validates credentials and blocks wrong input', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _openLogin(tester);

    expect(find.text('Lanjut dengan Google'), findsNothing);
    await _submitPasswordLogin(
      tester,
      identifier: 'andi@example.com',
      password: 'salah',
    );
    expect(
      find.text('Email / nomor WhatsApp atau kata sandi salah.'),
      findsOneWidget,
    );

    await _submitPasswordLogin(
      tester,
      identifier: '081234567890',
      password: 'pamas123',
    );
    expect(find.text('Andi Pratama'), findsWidgets);
  });

  testWidgets('One login door: password first, then WhatsApp OTP', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _openLogin(tester);
    // Tidak ada lagi pilihan terpisah "Kata Sandi / Kode OTP".
    expect(find.byKey(const Key('login-mode-otp')), findsNothing);

    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('Masukkan email atau nomor WhatsApp yang valid'),
      findsOneWidget,
    );

    // Sandi salah: berhenti di sini, kode OTP tidak dikirim.
    await tester.enterText(
      find.byKey(const Key('login-identifier')),
      'andi@example.com',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'salah');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('Email / nomor WhatsApp atau kata sandi salah.'),
      findsOneWidget,
    );
    expect(find.text('Masukkan kode verifikasi'), findsNothing);

    // Sandi benar → verifikasi OTP ke nomor WhatsApp akun.
    await tester.enterText(find.byKey(const Key('login-password')), 'pamas123');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan kode verifikasi'), findsOneWidget);
    expect(find.textContaining('WhatsApp ke 6281'), findsOneWidget);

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

  testWidgets('Login layout fits a short viewport without zooming', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(659, 660);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SambungApp());
    await _openLogin(tester);

    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomRight(find.byKey(const Key('login-submit'))).dy,
      lessThanOrEqualTo(660),
    );
    expect(
      tester.getBottomRight(find.byKey(const Key('open-register'))).dy,
      lessThanOrEqualTo(660),
    );
  });

  testWidgets('Member applies to a job after logging in', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginWithGoogle(tester);
    await tester.tap(find.text('Lowongan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Junior Data Analyst'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim Lamaran Sekarang'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply-step1-next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply-confirm-check')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('apply-confirm-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Detail Lowongan'), findsOneWidget);
    expect(find.text('Lamaran Sudah Terkirim'), findsOneWidget);
  });

  testWidgets('Admin logs in with WhatsApp OTP and sees admin panel', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginAs(tester, '0812-0000-0001');

    expect(find.text('Panel Admin PAMAS'), findsOneWidget);
    expect(find.text('Kabar Pasukan'), findsNothing);

    // Panel: Dasbor, Lowongan, Postingan, Anggota — tanpa laporan/verifikasi
    // lowongan.
    expect(find.text('Moderasi'), findsNothing);
    expect(find.text('Verifikasi'), findsNothing);
    await tester.tap(find.text('Postingan').last);
    await tester.pumpAndSettle();
    expect(find.text('Pengumuman'), findsWidgets);
  });

  testWidgets('Members cannot submit jobs; only admin uploads', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginWithGoogle(tester);
    await tester.tap(find.text('Lowongan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ajukan'), findsNothing);

    final store = PortalStore();
    addTearDown(store.dispose);
    const draft = JobDraft(
      title: 'Teller Cabang Medan',
      company: CompanyChoice.custom('PT Contoh'),
      location: 'Medan',
      workType: 'Full-time',
      workMode: 'On-site',
      description: 'Melayani transaksi nasabah.',
      requirements: [],
      benefits: [],
    );
    store.signIn(store.userById('u-andi')!);
    expect(store.postJob(draft), isNull);
    store.signIn(store.userById('u-staff')!);
    expect(store.postJob(draft), isNotNull);
    expect(store.jobs.first.title, 'Teller Cabang Medan');
    store.signIn(store.userById('u-admin')!);
    expect(store.postJob(draft), isNotNull);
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
    expect(find.text('Kabar Pasukan'), findsWidgets);
    expect(find.byKey(const Key('login-identifier')), findsNothing);
  });

  testWidgets('Feed: member likes, posts and comments', (tester) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginWithGoogle(tester);

    final sariPost = find.ancestor(
      of: find.textContaining('tips persiapan Management Trainee'),
      matching: find.byType(FeedPostCard),
    );
    await tester.tap(
      find.descendant(of: sariPost, matching: find.text('Suka')),
    );
    await tester.pumpAndSettle();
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
    await tester.tap(find.text('Lanjut').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.byKey(const Key('post-publish-confirm')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Lowongan magang di kantor saya'),
      findsOneWidget,
    );
    final published = store.posts.firstWhere(
      (post) => post.content.contains('Lowongan magang di kantor saya'),
    );
    expect(published.authorId, 'u-andi');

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

  testWidgets('Admin adds member one by one with role and password', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    store.signIn(store.userById('u-admin')!);
    await tester.pumpWidget(SambungApp(store: store));

    await tester.tap(find.text('Anggota'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-open-add-member')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('upload-csv')), findsNothing);
    await tester.enterText(
      find.byKey(const Key('admin-add-name')),
      'Dewi Anggraini',
    );
    await tester.enterText(
      find.byKey(const Key('admin-add-email')),
      'dewi.staff@gmail.com',
    );
    await tester.enterText(
      find.byKey(const Key('admin-add-phone')),
      '081366667777',
    );
    await tester.enterText(
      find.byKey(const Key('admin-add-university')),
      'Universitas Sumatera Utara',
    );
    await tester.tap(find.byKey(const Key('admin-add-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Staff').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('admin-add-password')),
      'sandistaff123',
    );
    await tester.tap(find.byKey(const Key('admin-add-submit')));
    await tester.pumpAndSettle();

    final created = store.findUserByIdentifier('dewi.staff@gmail.com');
    expect(created, isNotNull);
    expect(created!.role, UserRole.staff);
    expect(created.status, AccountStatus.active);
  });

  testWidgets('Lowongan tab shows job listings without promo banner', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginWithGoogle(tester);

    expect(find.byKey(const Key('member-search-bar')), findsNothing);

    await tester.tap(find.text('Lowongan'));
    await tester.pumpAndSettle();

    expect(find.text('Digital Marketing Specialist'), findsOneWidget);
    // Tanpa angka & avatar karangan (anti-slop R-17, R-18).
    expect(find.textContaining('1.200+'), findsNothing);
    expect(find.byKey(const Key('hero-find-opportunities')), findsNothing);

    expect(find.byKey(const Key('job-filter-position')), findsOneWidget);
    expect(find.byKey(const Key('job-filter-city')), findsOneWidget);
    expect(find.byKey(const Key('job-filter-worktype')), findsOneWidget);
    expect(find.byKey(const Key('job-filter-workmode')), findsOneWidget);
    expect(find.byKey(const Key('job-filter-source')), findsOneWidget);

    await tester.tap(find.byKey(const Key('job-filter-workmode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hybrid').last);
    await tester.pumpAndSettle();

    expect(find.text('UI/UX Product Designer'), findsOneWidget);
    expect(find.text('Digital Marketing Specialist'), findsNothing);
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
    await tester.tap(find.text('Lanjut').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.tap(find.byKey(const Key('post-publish-confirm')));
    await tester.pumpAndSettle();
    expect(
      store.posts
          .firstWhere(
            (post) =>
                post.authorId == store.currentUser!.id &&
                post.media.length == 2,
          )
          .media,
      hasLength(2),
    );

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
    store.signIn(store.userById('u-admin')!);
    store.updateUser(andi.copyWith(university: 'Universitas Medan Area'));
    expect(store.userById('u-andi')!.university, 'Universitas Medan Area');
    expect(store.searchMembers('medan area').single.id, 'u-andi');
    store.dispose();
  });

  testWidgets('Notification bell: member sees unread badge and list', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());

    // Login → badge 2 notifikasi belum dibaca.
    await _loginWithGoogle(tester);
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

  test('Likes, comments and admin removals notify the right person', () {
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

    // Admin menghapus postingan Sari yang tidak relevan.
    store.signIn(admin);
    store.deletePost('post-3');

    store.signIn(andi);
    expect(store.unreadNotificationCount, 4); // 2 contoh + suka + komentar
    expect(store.myNotifications.first.message, contains('Keren!'));
    store.markAllNotificationsRead();
    expect(store.unreadNotificationCount, 0);

    store.signIn(sari);
    expect(store.myNotifications.single.type, NotificationType.moderation);
    store.dispose();
  });

  testWidgets(
    'New member registers, waits for staff verification, logs in again',
    (tester) async {
      _usePhoneSize(tester);
      final store = PortalStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(SambungApp(store: store));

      await _openLogin(tester);
      await tester.tap(find.byKey(const Key('open-register')));
      await tester.pumpAndSettle();
      expect(find.text('Daftar Anggota PAMAS'), findsOneWidget);
      await _fillRegistration(
        tester,
        name: 'Budi Baru',
        email: 'budi.baru@gmail.com',
        phone: '081355566677',
      );
      await tester.tap(find.byKey(const Key('register-next-4')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('otp-input')),
        _demoCode(tester),
      );
      await tester.pumpAndSettle();

      final budi = store.currentUser!;
      expect(budi.name, 'Budi Baru');
      expect(budi.status, AccountStatus.pending);
      // Belum di-ACC staff: hanya layar status, portal belum terbuka.
      expect(find.byKey(const Key('verification-gate')), findsOneWidget);
      expect(find.text('Menunggu verifikasi'), findsOneWidget);
      expect(find.text('Profil'), findsNothing);
      expect(find.text('Beranda'), findsNothing);

      // Keluar, lalu masuk lagi lewat satu pintu: sandi pendaftaran + OTP.
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.byKey(const Key('verification-logout')));
      await tester.pumpAndSettle();
      await _loginAs(tester, 'budi.baru@gmail.com');
      expect(store.currentUser, isNull); // sandi demo salah
      await _submitPasswordLogin(
        tester,
        identifier: 'budi.baru@gmail.com',
        password: 'sandibaru123',
      );
      expect(store.currentUser?.name, 'Budi Baru');
      expect(find.byKey(const Key('verification-gate')), findsOneWidget);

      // Staff menolak: NIK salah + catatan.
      final staff = store.userById('u-staff')!;
      store.signIn(staff);
      expect(
        await store.rejectRegistration(budi.id, issues: const []),
        isNotNull, // wajib menyebut data yang kurang/salah
      );
      expect(
        await store.rejectRegistration(
          budi.id,
          issues: const ['nik'],
          note: 'NIK kurang 1 digit.',
        ),
        isNull,
      );
      store.signIn(store.userById(budi.id)!);
      await tester.pumpAndSettle();
      expect(find.text('Pendaftaran ditolak'), findsOneWidget);
      expect(find.byKey(const Key('review-issue-nik')), findsOneWidget);
      expect(find.text('NIK kurang 1 digit.'), findsOneWidget);
      expect(find.text('Profil'), findsNothing);

      // Pendaftar memperbaiki NIK lalu mengajukan ulang → menunggu lagi.
      await tester.tap(find.byKey(const Key('verification-fix')));
      await tester.pumpAndSettle();
      expect(find.text('Ditandai staff: periksa & perbaiki'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('fix-nik')), '123');
      await tester.ensureVisible(find.byKey(const Key('fix-submit')));
      await tester.tap(find.byKey(const Key('fix-submit')));
      await tester.pumpAndSettle();
      expect(find.text('NIK harus 16 digit angka'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('fix-nik')),
        '1271000000000001',
      );
      await tester.tap(find.byKey(const Key('fix-submit')));
      await tester.pumpAndSettle();
      expect(store.currentUser!.status, AccountStatus.pending);
      expect(store.currentUser!.nik, '1271000000000001');
      expect(store.currentUser!.reviewIssues, isEmpty);
      expect(find.text('Menunggu verifikasi'), findsOneWidget);

      // Di-ACC staff → portal terbuka. Staff diberi tahu pengajuan ulang.
      store.signIn(staff);
      expect(
        store.myNotifications.any(
          (n) => n.message.contains('mengajukan ulang'),
        ),
        isTrue,
      );
      store.setAccountStatus(budi.id, AccountStatus.active);
      store.signIn(store.userById(budi.id)!);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('verification-gate')), findsNothing);
      expect(find.text('Profil'), findsWidgets);
    },
  );

  testWidgets('Staff rejects a registrant and marks the wrong data', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));

    await _loginAs(tester, 'nadia.staff@gmail.com');
    await tester.tap(find.text('Anggota').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rizky Ramadhan'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('member-reject')));
    await tester.tap(find.byKey(const Key('member-reject')));
    await tester.pumpAndSettle();
    // Tanpa alasan tidak bisa menolak.
    await tester.tap(find.byKey(const Key('reject-submit')));
    await tester.pumpAndSettle();
    expect(
      find.text('Pilih minimal satu data atau tulis catatan.'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('reject-issue-university')));
    await tester.enterText(
      find.byKey(const Key('reject-note')),
      'Nama kampus belum lengkap.',
    );
    await tester.tap(find.byKey(const Key('reject-submit')));
    await tester.pumpAndSettle();

    final rizky = store.userById('u-rizky')!;
    expect(rizky.status, AccountStatus.rejected);
    expect(rizky.reviewIssues, ['university']);
    expect(rizky.reviewNote, 'Nama kampus belum lengkap.');
    // Staff melihat alasan penolakan; tombol tolak hilang, verifikasi tetap ada.
    expect(
      find.text('Pendaftaran ditolak — menunggu perbaikan dari pendaftar'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('member-reject')), findsNothing);
    expect(find.byKey(const Key('member-verify')), findsOneWidget);
  });

  testWidgets('Staff verifies a registrant and has full moderation actions', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));

    await _loginAs(tester, 'nadia.staff@gmail.com');
    expect(find.text('Panel Staff PAMAS'), findsOneWidget);

    await tester.tap(find.text('Anggota').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rizky Ramadhan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('D3 Akuntansi'), findsOneWidget);
    // Data pribadi dan tombol moderasi penuh terlihat oleh staff.
    expect(find.text('Jenis kelamin'), findsOneWidget);
    expect(find.text('Blokir akun'), findsOneWidget);

    await tester.tap(find.byKey(const Key('member-verify')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya'));
    await tester.pumpAndSettle();
    expect(store.userById('u-rizky')!.status, AccountStatus.active);
  });

  testWidgets('Admin panel groups jobs per company', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginAs(tester, 'admin.pamas@gmail.com');

    await tester.tap(find.text('Lowongan').last);
    await tester.pumpAndSettle();
    expect(find.text('PT Musim Mas · 1 posisi'), findsOneWidget);

    // Tambah posisi kedua untuk perusahaan yang sama → langsung tayang.
    final musimMas = find.ancestor(
      of: find.text('PT Musim Mas · 1 posisi'),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: musimMas, matching: find.text('Tambah posisi')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('job-title')), 'Staff Gudang');
    await tester.enterText(find.byKey(const Key('job-location')), 'Medan');
    await tester.enterText(
      find.byKey(const Key('job-description')),
      'Mengelola stok gudang.',
    );
    await tester.tap(find.byKey(const Key('job-submit')));
    await tester.pumpAndSettle();
    expect(find.text('PT Musim Mas · 2 posisi'), findsOneWidget);
  });

  test('Staff and admin can restrict or block non-admin accounts', () async {
    final store = PortalStore();
    final staff = store.userById('u-staff')!;
    final admin = store.userById('u-admin')!;
    final sari = store.userById('u-sari')!;
    final andi = store.userById('u-andi')!;

    // Anggota biasa tidak bisa membatasi akun.
    store.signIn(sari);
    await store.setAccountStatus(andi.id, AccountStatus.restricted);
    expect(store.userById(andi.id)!.status, AccountStatus.active);

    // Staff bisa membatasi anggota, tetapi tidak bisa membatasi admin.
    store.signIn(staff);
    await store.setAccountStatus(andi.id, AccountStatus.restricted);
    expect(store.userById(andi.id)!.status, AccountStatus.restricted);
    await store.setAccountStatus(admin.id, AccountStatus.restricted);
    expect(store.userById(admin.id)!.status, AccountStatus.active);

    store.signIn(admin);
    await store.setAccountStatus(andi.id, AccountStatus.active);
    expect(store.userById(andi.id)!.status, AccountStatus.active);
    await store.setAccountStatus(andi.id, AccountStatus.restricted);

    store.signIn(store.userById(andi.id)!);
    expect(store.currentUser!.canParticipate, isFalse);
    expect(store.createPost('Halo', PostCategory.berbagi), isNull);

    // Akun diblokir tidak tampil di pencarian publik.
    store.signIn(admin);
    await store.setAccountStatus(andi.id, AccountStatus.banned);
    expect(store.searchMembers('andi'), isEmpty);
    store.dispose();
  });

  testWidgets('Banned account cannot log in', (tester) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    store.signIn(store.userById('u-admin')!);
    store.setAccountStatus('u-sari', AccountStatus.banned);
    store.signOut();
    await tester.pumpWidget(SambungApp(store: store));

    await _openLogin(tester);
    await _submitPasswordLogin(tester, identifier: 'sari.lubis@gmail.com');
    expect(find.text('Akun diblokir. Hubungi admin PAMAS.'), findsOneWidget);
    expect(find.text('Masukkan kode verifikasi'), findsNothing);
    expect(store.currentUser, isNull);
  });

  testWidgets('Member reports a post from the ⋯ menu', (tester) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginAs(tester, 'sari.lubis@gmail.com');
    await _goToBeranda(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('post-menu-post-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Laporkan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spam atau promosi'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('report-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Laporan terkirim ke admin PAMAS.'), findsOneWidget);
    expect(store.hasReportedPost('post-2'), isTrue);
  });

  testWidgets('Staff and admin see reported posts and can remove them', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));

    // Staff juga melihat laporan & bisa menghapusnya.
    await _loginAs(tester, 'nadia.staff@gmail.com');
    await tester.tap(find.text('Postingan').last);
    await tester.pumpAndSettle();
    expect(find.text('Postingan dilaporkan (1)'), findsOneWidget);
    store.signOut();
    await tester.pumpAndSettle();

    // Admin melihat & menghapus.
    await _loginAs(tester, 'admin.pamas@gmail.com');
    await tester.tap(find.text('Postingan').last);
    await tester.pumpAndSettle();
    expect(find.text('Postingan dilaporkan (1)'), findsOneWidget);
    expect(find.textContaining('Tidak relevan dengan PAMAS'), findsOneWidget);

    await tester.tap(find.byKey(const Key('report-delete-post-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus').last);
    await tester.pumpAndSettle();
    expect(store.findPost('post-3'), isNull);
    expect(find.textContaining('Postingan dilaporkan'), findsNothing);
  });

  test(
    'Reports: once per member, visible to staff/admin, dismiss keeps post',
    () {
      final store = PortalStore();
      store.signIn(store.userById('u-sari')!);
      expect(store.reportPost('post-2', reportReasons.first), isTrue);
      expect(store.reportPost('post-2', reportReasons.first), isFalse);
      // Tidak bisa melaporkan postingan sendiri.
      expect(store.reportPost('post-3', reportReasons.first), isFalse);

      store.signIn(store.userById('u-andi')!);
      expect(store.pendingReportsByPost, isEmpty);
      store.dismissReports('post-2');

      store.signIn(store.userById('u-staff')!);
      expect(
        store.pendingReportsByPost.keys,
        containsAll(['post-2', 'post-3']),
      );
      store.dismissReports('post-2');
      expect(store.pendingReportsByPost.keys, ['post-3']);
      expect(store.findPost('post-2'), isNotNull);
      store.dispose();
    },
  );

  test('Staff and admin can give or revoke staff role, not admin', () async {
    final store = PortalStore();
    final andi = store.userById('u-andi')!;

    store.signIn(store.userById('u-andi')!);
    await store.updateUser(andi.copyWith(role: UserRole.admin));
    expect(store.userById(andi.id)!.role, UserRole.anggota);

    store.signIn(store.userById('u-staff')!);
    await store.setRole(andi.id, UserRole.staff);
    expect(store.userById(andi.id)!.role, UserRole.staff);
    await store.setRole('u-admin', UserRole.anggota);
    expect(store.userById('u-admin')!.role, UserRole.admin);

    store.signIn(store.userById('u-admin')!);
    await store.setRole(andi.id, UserRole.anggota);
    expect(store.userById(andi.id)!.role, UserRole.anggota);
    await store.setRole(andi.id, UserRole.staff);
    expect(store.userById(andi.id)!.role, UserRole.staff);
    // Admin tidak bisa mengubah perannya sendiri.
    await store.setRole('u-admin', UserRole.anggota);
    expect(store.userById('u-admin')!.role, UserRole.admin);

    store.signIn(store.userById(andi.id)!);
    expect(store.myNotifications.first.message, contains('Staff'));
    store.dispose();
  });

  testWidgets('Admin promotes a member to staff from the profile page', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginAs(tester, 'admin.pamas@gmail.com');

    await tester.tap(find.text('Anggota').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-member-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semua').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Andi Pratama'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('member-make-staff')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya'));
    await tester.pumpAndSettle();

    expect(store.userById('u-andi')!.role, UserRole.staff);
    expect(find.byKey(const Key('member-revoke-staff')), findsOneWidget);
  });

  Future<void> openSettings(WidgetTester tester) async {
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengaturan akun'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Settings: staff changes login email with OTP to the new address',
    (tester) async {
      _usePhoneSize(tester);
      final store = PortalStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(SambungApp(store: store));
      // Email anggota terkunci; staff/admin tetap bisa menggantinya via OTP.
      await _loginAs(tester, 'nadia.staff@gmail.com');
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('top-bar-avatar')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('panel-account-settings')));
      await tester.pumpAndSettle();

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('settings-email')),
          matching: find.text('Ubah'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('settings-new-contact')),
        'nadia.baru@gmail.com',
      );
      await tester.tap(find.byKey(const Key('settings-send-otp')));
      await tester.pumpAndSettle();
      expect(find.text('Masukkan kode verifikasi'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('otp-input')),
        _demoCode(tester),
      );
      await tester.pumpAndSettle();

      expect(store.currentUser!.email, 'nadia.baru@gmail.com');
      expect(find.text('nadia.baru@gmail.com'), findsOneWidget);
      expect(
        store.findUserByContact(OtpChannel.email, 'nadia.baru@gmail.com')?.id,
        'u-staff',
      );
    },
  );

  testWidgets('Settings: delete account needs typing HAPUS', (tester) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginWithGoogle(tester);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await openSettings(tester);

    await tester.tap(find.byKey(const Key('settings-delete-account')));
    await tester.pumpAndSettle();
    final submit = find.byKey(const Key('settings-delete-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.enterText(
      find.byKey(const Key('settings-delete-confirm')),
      'hapus',
    );
    await tester.pump();
    await tester.tap(submit);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('otp-input')),
      _demoCode(tester),
    );
    await tester.pumpAndSettle();

    expect(store.currentUser, isNull);
    expect(store.userById('u-andi'), isNull);
    expect(store.posts.where((p) => p.authorId == 'u-andi'), isEmpty);
    // Kembali ke portal (belum login).
    expect(find.text('Anda belum masuk'), findsOneWidget);
  });

  test(
    'Settings: notification preferences; semua anggota selalu dicari',
    () async {
      final store = PortalStore();
      store.signIn(store.userById('u-andi')!);
      store.updateMySettings(notifyLikes: false);

      store.signIn(store.userById('u-sari')!);
      store.toggleLike('post-2'); // batal suka (sudah suka di data contoh)
      store.toggleLike('post-2'); // suka lagi → Andi tidak diberi notifikasi
      store.addComment('post-2', 'Mantap');
      // Tak ada opsi privasi: setiap anggota publik selalu muncul di pencarian.
      expect(store.searchMembers('andi'), isNotEmpty);
      // Email Andi tidak boleh dipakai akun lain.
      expect(
        await store.changeMyContact(OtpChannel.email, 'andi@example.com'),
        isNotNull,
      );

      store.signIn(store.userById('u-andi')!);
      final types = store.myNotifications.take(1).map((n) => n.type);
      expect(types, [NotificationType.comment]);
      expect(
        store.myNotifications.where(
          (n) => n.type == NotificationType.like && n.createdAgo == 'Baru saja',
        ),
        isEmpty,
      );
      store.dispose();
    },
  );

  Future<void> openPanelSettings(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('top-bar-avatar')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('panel-account-settings')));
    await tester.pumpAndSettle();
  }

  testWidgets('Admin settings: rename, see role, cannot delete account', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginAs(tester, 'admin.pamas@gmail.com');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await openPanelSettings(tester);

    expect(find.text('Pengaturan akun'), findsOneWidget);
    expect(find.text('Akses penuh'), findsOneWidget);
    expect(find.byKey(const Key('settings-email')), findsOneWidget);
    expect(find.byKey(const Key('settings-delete-account')), findsNothing);
    expect(find.byKey(const Key('settings-notify-likes')), findsNothing);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('settings-name')),
        matching: find.text('Ubah'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('settings-name-input')),
      'Admin Pusat PAMAS',
    );
    await tester.tap(find.byKey(const Key('settings-name-save')));
    await tester.pumpAndSettle();
    expect(store.currentUser!.name, 'Admin Pusat PAMAS');
    expect(store.currentUser!.isAdmin, isTrue);
  });

  testWidgets('Staff settings: full access label, can delete own account', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginAs(tester, 'nadia.staff@gmail.com');
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await openPanelSettings(tester);

    expect(find.text('Akses penuh'), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-delete-account')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('settings-delete-confirm')),
      'HAPUS',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('settings-delete-submit')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('otp-input')),
      _demoCode(tester),
    );
    await tester.pumpAndSettle();

    expect(store.userById('u-staff'), isNull);
    expect(store.currentUser, isNull);
    expect(find.text('Beranda'), findsOneWidget);
  });

  testWidgets('Sign up from the Daftar button: full form, then OTP', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _openLogin(tester);
    await tester.tap(find.byKey(const Key('open-register')));
    await tester.pumpAndSettle();

    // Langkah pertama tidak bisa dilewati tanpa data wajib.
    await tester.tap(find.byKey(const Key('register-next-0')));
    await tester.pumpAndSettle();
    expect(find.text('Nama lengkap wajib diisi'), findsOneWidget);
    expect(find.text('Pilih jenis kelamin'), findsOneWidget);
    expect(find.text('Tanggal lahir wajib'), findsOneWidget);

    await _fillRegistration(
      tester,
      name: 'Rina Hutapea',
      email: 'rina.hutapea@gmail.com',
      phone: '081322223333',
    );
    // OTP dikirim ke WhatsApp (default) sebelum akun dibuat.
    await tester.tap(find.byKey(const Key('register-next-4')));
    await tester.pumpAndSettle();
    expect(find.text('Masukkan kode verifikasi'), findsOneWidget);
    expect(
      store.findUserByContact(OtpChannel.email, 'rina.hutapea@gmail.com'),
      isNull,
    );
    await tester.enterText(
      find.byKey(const Key('otp-input')),
      _demoCode(tester),
    );
    await tester.pumpAndSettle();

    final rina = store.currentUser!;
    expect(rina.name, 'Rina Hutapea');
    expect(rina.status, AccountStatus.pending);
    expect(rina.gender, Gender.lakiLaki);
    expect(rina.birthDate, isNotNull);
    expect(rina.city, 'Medan');
    expect(rina.educationLevel, 'S1');
    expect(rina.major, 'Akuntansi');
    expect(rina.graduationYear, '2024');
    expect(rina.whatsapp, '6281322223333');
  });

  testWidgets('Sign up rejects contacts that are already registered', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _openLogin(tester);
    await tester.tap(find.byKey(const Key('open-register')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('register-name')), 'Andi Lain');
    await tester.tap(find.byKey(const Key('register-gender-lakiLaki')));
    await tester.enterText(
      find.byKey(const Key('register-birth-place')),
      'Medan',
    );
    await tester.tap(find.byKey(const Key('register-birth-date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('register-city')), 'Medan');
    await tester.enterText(
      find.byKey(const Key('register-nik')),
      '1234567890123456',
    );
    await tester.tap(find.byKey(const Key('register-next-0')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('register-email')),
      'andi@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('register-phone')),
      '081399999999',
    );
    await tester.enterText(
      find.byKey(const Key('register-password')),
      'sandibaru123',
    );
    final nextButton = find.byKey(const Key('register-next-1'));
    await tester.ensureVisible(nextButton);
    await tester.pumpAndSettle();
    await tester.tap(nextButton);
    await tester.pumpAndSettle();
    expect(find.text('Email sudah terdaftar. Silakan masuk.'), findsOneWidget);
  });

  testWidgets('Forgot password resets password via PAMAS OTP and logs in', (
    tester,
  ) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _openLogin(tester);

    await tester.tap(find.byKey(const Key('login-forgot-password')));
    await tester.pumpAndSettle();
    // Langkah 1: hanya input nomor WA, password baru belum tampil sebelum OTP lolos.
    expect(find.byKey(const Key('reset-password')), findsNothing);
    await tester.enterText(
      find.byKey(const Key('reset-phone')),
      '081234567890',
    );
    await tester.tap(find.byKey(const Key('reset-verify-otp')));
    await tester.pumpAndSettle();

    expect(find.text('Masukkan kode verifikasi'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('otp-input')),
      _demoCode(tester),
    );
    await tester.pumpAndSettle();

    // Langkah 2: setelah OTP lolos, baru isi kata sandi baru.
    expect(find.byKey(const Key('reset-password')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('reset-password')),
      'SandiBaru99',
    );
    await tester.enterText(
      find.byKey(const Key('reset-confirm-password')),
      'SandiBaru99',
    );
    await tester.tap(find.byKey(const Key('reset-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text('Kata sandi berhasil diperbarui. Silakan masuk.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Verified member locks identity & education in EditProfilePage while career remains editable',
    (tester) async {
      _usePhoneSize(tester);
      final store = PortalStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(SambungApp(store: store));
      await _loginWithGoogle(tester);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit profil'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('identity-locked-banner')), findsOneWidget);
      for (final fieldKey in const [
        'profile-name',
        'profile-birth-place',
        'profile-city',
        'profile-university',
        'profile-major',
        'profile-grad-year',
      ]) {
        final field = tester.widget<TextFormField>(find.byKey(Key(fieldKey)));
        expect(field.enabled, isFalse, reason: '$fieldKey harus terkunci');
      }

      // Bagian lain (karier: keahlian) tetap bisa diedit.
      final skillsField = tester.widget<TextFormField>(
        find.byKey(const Key('profile-skills')),
      );
      expect(skillsField.enabled, isTrue);
      await tester.enterText(
        find.byKey(const Key('profile-skills')),
        'Flutter, Dart, SQL',
      );
      await tester.tap(find.byKey(const Key('profile-save')));
      await tester.pumpAndSettle();

      expect(store.currentUser!.skills, 'Flutter, Dart, SQL');
      expect(store.currentUser!.name, 'Andi Pratama');
      expect(store.currentUser!.university, 'Universitas Sumatera Utara');

      // Proteksi di level store: updateMyProfile tidak mengubah identitas/pendidikan.
      store.updateMyProfile(
        store.currentUser!.copyWith(
          name: 'Nama Palsu',
          city: 'Jakarta',
          university: 'Kampus Lain',
          major: 'Hukum',
          educationLevel: 'S3',
          graduationYear: '2030',
          summary: 'Ringkasan diperbarui',
        ),
      );
      expect(store.currentUser!.name, 'Andi Pratama');
      expect(store.currentUser!.city, 'Medan');
      expect(store.currentUser!.university, 'Universitas Sumatera Utara');
      expect(store.currentUser!.major, 'Teknik Informatika');
      expect(store.currentUser!.educationLevel, 'S1');
      expect(store.currentUser!.graduationYear, '2024');
      expect(store.currentUser!.summary, 'Ringkasan diperbarui');
    },
  );

  testWidgets(
    'Pending member only sees the verification screen; staff fixes data',
    (tester) async {
      _usePhoneSize(tester);
      final store = PortalStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(SambungApp(store: store));
      await _loginAs(tester, 'rizky.ramadhan@gmail.com');

      expect(find.byKey(const Key('verification-gate')), findsOneWidget);
      expect(find.text('Profil'), findsNothing);
      expect(store.currentUser!.isAwaitingVerification, isTrue);
      expect(store.currentUser!.isIdentityLocked, isTrue);

      // Staff tetap bisa membetulkan data anggota.
      final rizky = store.currentUser!;
      store.signIn(store.userById('u-staff')!);
      store.updateUser(rizky.copyWith(university: 'Universitas Medan Area'));
      expect(store.userById(rizky.id)!.university, 'Universitas Medan Area');
    },
  );

  testWidgets(
    'Member requests a new degree; staff approves it and it shows on the profile',
    (tester) async {
      _usePhoneSize(tester);
      final store = PortalStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(SambungApp(store: store));
      await _loginWithGoogle(tester);
      final andiId = store.currentUser!.id;
      // Gelar awal dari pendaftaran (dicek staff saat verifikasi akun).
      store.signIn(store.userById('u-staff')!);
      store.updateUser(store.userById(andiId)!.copyWith(degrees: ['S.Kom.']));
      store.signIn(store.userById(andiId)!);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Andi Pratama, S.Kom.'), findsOneWidget);
      await tester.tap(find.text('Edit profil'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('profile-request-degree')),
      );
      await tester.tap(find.byKey(const Key('profile-request-degree')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('degree-request-input')),
        'S.E.',
      );
      await tester.tap(find.byKey(const Key('degree-request-submit')));
      await tester.pumpAndSettle();

      // Belum sah: masih menunggu verifikasi, gelar belum bertambah.
      expect(store.currentUser!.pendingDegrees, ['S.E.']);
      expect(store.currentUser!.degrees, ['S.Kom.']);
      expect(find.text('S.E. · menunggu verifikasi'), findsOneWidget);
      // Anggota tidak bisa menambah gelar langsung lewat simpan profil.
      store.updateMyProfile(
        store.currentUser!.copyWith(degrees: ['S.Kom.', 'S.E.', 'M.M.']),
      );
      expect(store.currentUser!.degrees, ['S.Kom.']);
      // Pengajuan ganda ditolak.
      expect(store.requestDegree('s.e.'), isNotNull);

      // Staff menyetujui → gelar sah, pengajuan selesai, anggota diberi tahu.
      store.signIn(store.userById('u-staff')!);
      expect(store.degreeRequests.map((u) => u.id), contains(andiId));
      store.reviewDegree(andiId, 'S.E.', approve: true);
      final andi = store.userById(andiId)!;
      expect(andi.degrees, ['S.Kom.', 'S.E.']);
      expect(andi.pendingDegrees, isEmpty);
      expect(andi.nameWithDegrees, 'Andi Pratama, S.Kom., S.E.');
      store.signIn(andi);
      expect(
        store.myNotifications.map((n) => n.message),
        contains('Gelar S.E. sudah diverifikasi dan tampil di profilmu.'),
      );
    },
  );

  testWidgets('Member changes password from settings; email is locked', (
    tester,
  ) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await _loginWithGoogle(tester);
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengaturan akun'));
    await tester.pumpAndSettle();

    // Email anggota terkunci: tidak ada tombol "Ubah" di baris email.
    expect(
      find.descendant(
        of: find.byKey(const Key('settings-email')),
        matching: find.text('Ubah'),
      ),
      findsNothing,
    );
    expect(
      await store.changeMyContact(OtpChannel.email, 'andi.baru@gmail.com'),
      isNotNull,
    );

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('settings-password')),
        matching: find.text('Ubah'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('settings-password-current')),
      'salah123',
    );
    await tester.enterText(
      find.byKey(const Key('settings-password-new')),
      'SandiBaru123',
    );
    await tester.enterText(
      find.byKey(const Key('settings-password-confirm')),
      'SandiBaru123',
    );
    await tester.tap(find.byKey(const Key('settings-password-save')));
    await tester.pumpAndSettle();
    expect(find.text('Kata sandi lama salah.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('settings-password-current')),
      'pamas123',
    );
    await tester.tap(find.byKey(const Key('settings-password-save')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-password-save')), findsNothing);

    // Kata sandi baru dipakai untuk login berikutnya.
    store.signOut();
    await tester.pumpAndSettle();
    await _openLogin(tester);
    await _submitPasswordLogin(tester, password: 'SandiBaru123');
    expect(store.currentUser?.id, 'u-andi');
  });

  testWidgets(
    'Lamaran: tahap jadi tombol yang dikonfirmasi pelamar, bukan staff',
    (tester) async {
      _usePhoneSize(tester);
      final store = PortalStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(SambungApp(store: store));
      await _loginWithGoogle(tester);
      // Demo: Andi punya satu lamaran di tahap Review HR.
      final app = store.applications.single;
      final jobId = app.job.id;
      expect(app.stepIndex, 1);

      await tester.tap(find.byKey(const Key('quick-nav-lamaran')));
      await tester.pumpAndSettle();
      // Tahap yang sudah lewat tidak bisa diketuk; belum ada "Diterima"
      // sebelum wawancara.
      for (final done in [0, 1]) {
        expect(
          find.descendant(
            of: find.byKey(Key('application-stage-$jobId-$done')),
            matching: find.byType(InkWell),
          ),
          findsNothing,
        );
      }
      expect(find.byKey(Key('application-accepted-$jobId')), findsNothing);

      // Ketuk tahap "Wawancara" → konfirmasi 2 langkah → tersimpan.
      await tester.tap(find.byKey(Key('application-stage-$jobId-2')));
      await tester.pumpAndSettle();
      expect(find.text('Masuk tahap wawancara?'), findsOneWidget);
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('Ya, Tandai Wawancara'));
      await tester.pumpAndSettle();
      expect(store.applications.single.status, 'Wawancara');
      expect(store.applications.single.stepIndex, 2);

      // Setelah wawancara boleh menandai diterima; hasil akhir mengunci tahap.
      await tester.tap(find.byKey(Key('application-accepted-$jobId')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await tester.tap(find.text('Ya, Sudah Diterima'));
      await tester.pumpAndSettle();
      expect(store.applications.single.status, 'Diterima');
      expect(find.byKey(Key('application-rejected-$jobId')), findsNothing);
      expect(
        await store.updateMyApplicationStatus(jobId, 'Penawaran'),
        isNotNull,
      );

      // Tahap tidak bisa mundur.
      expect(
        await store.updateMyApplicationStatus(jobId, 'Terkirim'),
        isNotNull,
      );
    },
  );

  testWidgets(
    'Incomplete member profile stays unlocked until completed with Sedang kuliah / Sudah tamat',
    (tester) async {
      _usePhoneSize(tester);
      final store = PortalStore();
      addTearDown(store.dispose);
      await tester.pumpWidget(SambungApp(store: store));
      await _loginAs(tester, 'sari.lubis@gmail.com');

      expect(store.currentUser!.isProfileComplete, isFalse);
      expect(store.currentUser!.isIdentityLocked, isFalse);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit profil'));
      await tester.pumpAndSettle();

      // Profil belum lengkap → banner terbuka tampil; kolom yang masih kosong
      // terbuka agar bisa dilengkapi, sementara kolom yang sudah terisi tetap terjaga.
      expect(
        find.byKey(const Key('profile-incomplete-banner')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('identity-locked-banner')), findsNothing);
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('profile-birth-place')))
            .enabled,
        isTrue,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('profile-grad-year')))
            .enabled,
        isTrue,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('profile-name')))
            .enabled,
        isFalse,
      );

      // Pilih status "Sedang kuliah" & lengkapi tempat/tanggal lahir → setelah
      // lengkap, profil baru terkunci.
      store.updateMyProfile(
        store.currentUser!.copyWith(
          birthPlace: 'Medan',
          birthDate: DateTime(2004, 1, 15),
          studyStatus: StudyStatus.sedangKuliah,
        ),
      );
      expect(store.currentUser!.isSedangKuliah, isTrue);
      expect(store.currentUser!.isProfileComplete, isTrue);
      expect(store.currentUser!.isIdentityLocked, isTrue);
    },
  );

  test('Syarat utama lowongan dicocokkan dengan jenjang & jurusan', () {
    final store = PortalStore();
    addTearDown(store.dispose);
    final andi = store.userById('u-andi')!; // S1 Teknik Informatika
    final sari = store.userById('u-sari')!; // S1 Manajemen
    JobItem job(String min, List<String> majors) =>
        sampleJobs.first.copyWith(minEducation: min, majors: majors);

    expect(job('', const []).matchFor(andi).hasCriteria, isFalse);
    expect(job('S1', const ['Informatika']).matchFor(andi).isMatch, isTrue);
    expect(job('S1', const ['Informatika']).matchFor(sari).missing, [
      JobMatchGap.major,
    ]);
    expect(
      job('S2', const ['Manajemen']).matchFor(sari).gapLabel,
      'Belum sesuai: jenjang',
    );
    // D4 setara S1; jenjang lebih tinggi tetap memenuhi.
    expect(
      job('S1', const []).matchFor(andi.copyWith(educationLevel: 'D4')).isMatch,
      isTrue,
    );
    expect(job('D3', const []).matchFor(andi).isMatch, isTrue);
    expect(JobItem.fromJson(job('S1', const ['Statistika']).toJson()).majors, [
      'Statistika',
    ]);
  });

  test('Lowongan baru: anggota cocok dapat notifikasi khusus; statistik '
      'menghitung dilihat & pelamar', () async {
    final store = PortalStore();
    addTearDown(store.dispose);
    store.signIn(store.userById('u-staff')!);
    final job = store.postJob(
      const JobDraft(
        title: 'Backend Developer',
        company: CompanyChoice.custom('PT Maju'),
        location: 'Medan',
        workType: 'Full-time',
        workMode: 'On-site',
        description: 'Membangun API.',
        requirements: [],
        benefits: [],
        minEducation: 'S1',
        majors: ['Informatika'],
      ),
    )!;
    expect(job.minEducation, 'S1');

    store.signIn(store.userById('u-andi')!);
    expect(
      store.myNotifications.first.message,
      startsWith('Lowongan cocok untukmu: Backend Developer di PT Maju'),
    );
    store.recordJobView(job.id);
    store.recordJobView(job.id); // dihitung sekali
    store.signIn(store.userById('u-sari')!);
    expect(
      store.myNotifications.first.message,
      'Lowongan baru: Backend Developer di PT Maju.',
    );
    store.recordJobView(job.id);

    store.signIn(store.userById('u-andi')!);
    expect(await store.fetchJobStats(), isEmpty); // khusus staff/admin
    store.signIn(store.userById('u-staff')!);
    store.recordJobView(job.id); // staff tidak dihitung
    final stat = (await store.fetchJobStats()).firstWhere(
      (s) => s.jobId == job.id,
    );
    expect(stat.views, 2);
    expect(stat.eligible, 1);
    expect(stat.applicants, 0);
  });

  testWidgets('Lowongan: label Cocok untukmu, filter jenjang, urutan & cari '
      'jurusan', (tester) async {
    _usePhoneSize(tester);
    await tester.pumpWidget(const SambungApp());
    await _loginWithGoogle(tester); // Andi: S1 Teknik Informatika
    await tester.tap(find.text('Lowongan'));
    await tester.pumpAndSettle();

    // UI/UX (D3, T. Informatika) & Data Analyst (S1, T. Informatika) cocok;
    // Digital Marketing (Manajemen dkk.) belum sesuai jurusan.
    expect(find.byKey(const Key('job-match-yes')), findsNWidgets(2));
    expect(find.text('Belum sesuai: jurusan'), findsOneWidget);

    Future<void> pick(String key, String item) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item).last);
      await tester.pumpAndSettle();
    }

    await pick('job-filter-source', 'Cocok untukku');
    expect(find.text('UI/UX Product Designer'), findsOneWidget);
    expect(find.text('Junior Data Analyst'), findsOneWidget);
    expect(find.text('Digital Marketing Specialist'), findsNothing);
    expect(find.text('Staff Administrasi & Operasional'), findsNothing);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    // "Lulusan D3": lowongan minimal S1 disembunyikan.
    await pick('job-filter-education', 'Lulusan D3');
    expect(find.text('UI/UX Product Designer'), findsOneWidget);
    expect(find.text('Staff Administrasi & Operasional'), findsOneWidget);
    expect(find.text('Junior Data Analyst'), findsNothing);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    // Urutan "Paling cocok": lowongan yang cocok tampil paling atas.
    await pick('job-sort', 'Paling cocok');
    final titles = [
      'UI/UX Product Designer',
      'Junior Data Analyst',
      'Staff Administrasi & Operasional',
      'Digital Marketing Specialist',
    ];
    final ys = {for (final t in titles) t: tester.getTopLeft(find.text(t)).dy};
    expect(ys['Digital Marketing Specialist']!, greaterThan(ys.values.first));
    expect(
      ys['Staff Administrasi & Operasional']!,
      greaterThan(ys['Junior Data Analyst']!),
    );

    // Pencarian ikut mencocokkan jurusan.
    await tester.enterText(find.byType(TextField).first, 'statistika');
    await tester.pumpAndSettle();
    expect(find.text('Junior Data Analyst'), findsOneWidget);
    expect(find.text('UI/UX Product Designer'), findsNothing);

    // Detail menampilkan syarat utama & hasil cocok.
    await tester.tap(find.text('Junior Data Analyst'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('job-criteria')), findsOneWidget);
    expect(find.text('Minimal S1'), findsOneWidget);
    expect(
      find.text('Profilmu cocok dengan syarat utama lowongan ini.'),
      findsOneWidget,
    );
  });

  testWidgets('Staff melihat statistik lowongan', (tester) async {
    _usePhoneSize(tester);
    final store = PortalStore();
    addTearDown(store.dispose);
    store.signIn(store.userById('u-andi')!);
    store.recordJobView('job-1');
    store.signIn(store.userById('u-staff')!);
    await tester.pumpWidget(
      PortalScope(
        store: store,
        child: const MaterialApp(home: JobStatsPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Statistik lowongan'), findsOneWidget);
    final card = find.byKey(const Key('job-stat-job-1'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('Anggota cocok')),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: card,
        matching: find.text('0% anggota yang melihat lalu melamar.'),
      ),
      findsOneWidget,
    );
  });
}
