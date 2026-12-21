import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sambung_app/main.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_shell.dart';
import 'package:sambung_app/screens/assistant_hub.dart';
import 'package:sambung_app/screens/landing_page.dart';
import 'package:sambung_app/screens/umkm_tab.dart';
import 'package:sambung_app/services/applicant_bundle.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

void main() {
  testWidgets('semua 8 MascotAction terpasang pada baris unik & tampil aman', (
    tester,
  ) async {
    final rows = MascotAction.values.map((a) => a.rowIndex).toSet();
    expect(rows, hasLength(8));
    expect(rows, containsAll([0, 1, 2, 3, 4, 5, 6, 7]));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                for (final action in MascotAction.values)
                  MascotStatusBanner(action: action, title: action.caption),
                const MascotDialogTitle(
                  title: 'Konfirmasi test',
                  action: MascotAction.yakin,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final action in MascotAction.values) {
      expect(find.text(action.caption), findsOneWidget);
    }
    expect(find.text('Konfirmasi test'), findsOneWidget);
  });

  testWidgets('MascotSprite memutar frame saat forceAnimateInTests aktif', (
    tester,
  ) async {
    MascotSprite.forceAnimateInTests = true;
    addTearDown(() => MascotSprite.forceAnimateInTests = false);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: MascotSprite(action: MascotAction.semangatLompat, size: 72),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MascotSprite), findsOneWidget);
  });

  testWidgets('showMascotTwoStepConfirm menjalankan 2 langkah dengan maskot Yakin', (
    tester,
  ) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await showMascotTwoStepConfirm(
                  context: context,
                  title: 'Kirim lamaran?',
                  message: 'Posisi IT Developer',
                  confirmQuestion: 'Yakin nih mau melamar?',
                  checkLabel: 'Saya yakin berkas siap.',
                  confirmLabel: 'Ya, Kirim',
                  step1Key: const Key('test-step1'),
                  checkKey: const Key('test-check'),
                  confirmKey: const Key('test-confirm'),
                );
              },
              child: const Text('Buka'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
    expect(find.text('Kirim lamaran?'), findsOneWidget);

    await tester.tap(find.byKey(const Key('test-step1')));
    await tester.pumpAndSettle();
    expect(find.text('Yakin nih mau melamar?'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byKey(const Key('test-confirm'))).onPressed,
      isNull,
    );

    await tester.tap(find.byKey(const Key('test-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('test-confirm')));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('UmkmTab menampilkan status In Building, crane chibi, & banner UMKM', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: UmkmTab())),
    );
    await tester.pumpAndSettle();

    expect(find.text('UMKM PAMAS'), findsOneWidget);
    expect(find.text('IN BUILDING'), findsOneWidget);
    expect(find.text('Etalase UMKM Segera Hadir'), findsOneWidget);
    expect(find.text('Dukung Usaha Alumni PAMAS'), findsOneWidget);
  });

  testWidgets('Navbar mobile ringkas 3 tab & pintasan Lamaran/Pelatihan/UMKM di Beranda', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = PortalStore();
    addTearDown(store.dispose);
    // Beranda khusus anggota: masuk dulu.
    store.signIn(store.userById('u-andi')!);
    await tester.pumpWidget(SambungApp(store: store, showLanding: false));
    await tester.pumpAndSettle();

    // Navbar bawah mobile tetap ringkas 3 tab (Beranda, Lowongan, Profil);
    // Lamaran/Pelatihan/UMKM tampil sebagai strip pintasan di bawah postingan.
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Lowongan'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    expect(find.byKey(const Key('quick-nav-lamaran')), findsOneWidget);
    expect(find.byKey(const Key('quick-nav-pelatihan')), findsOneWidget);
    expect(find.byKey(const Key('quick-nav-umkm')), findsOneWidget);

    await tester.tap(find.byKey(const Key('quick-nav-umkm')));
    await tester.pumpAndSettle();
    expect(find.text('Etalase UMKM Segera Hadir'), findsOneWidget);
  });

  testWidgets('AdminShell mobile navbar ringkas 3 tab & 3 shortcut di Dasbor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final store = PortalStore();
    addTearDown(store.dispose);
    store.signIn(sampleUsers.firstWhere((u) => u.isAdmin));

    await tester.pumpWidget(
      PortalScope(
        store: store,
        child: MaterialApp(home: AdminShell(onLogout: () {})),
      ),
    );
    await tester.pumpAndSettle();

    final nav = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(nav.destinations, hasLength(3));
    expect(find.text('Pelatihan'), findsOneWidget);
    expect(find.text('Postingan'), findsOneWidget);
    expect(find.text('Chat CS'), findsOneWidget);
  });

  test('FeedPost & FeedComment memulihkan timestamp dari id lama agar tidak macet di Baru saja', () {
    final fourDaysAgoMs =
        DateTime.now().subtract(const Duration(days: 4, minutes: 5)).millisecondsSinceEpoch;
    final commentMs = fourDaysAgoMs + 60000;
    final post = FeedPost.fromJson({
      'id': 'post-$fourDaysAgoMs-a1b2',
      'authorId': 'u-admin',
      'authorName': 'Admin Demo',
      'content': 'Pengumuman',
      'createdAgo': 'Baru saja',
      'category': 'pengumuman',
      'comments': [
        {
          'id': 'c-$commentMs-c3d4',
          'authorId': 'u-1',
          'authorName': 'Andi',
          'text': 'Siap',
          'createdAgo': '4 hari lalu',
          'createdAtMs': commentMs,
        },
      ],
    });

    expect(post.createdAtMs, fourDaysAgoMs);
    expect(post.createdAgo, '4 hari lalu');
    expect(post.comments.single.createdAgo, '4 hari lalu');
    expect(post.copyWith(likedBy: const {'u-1'}).createdAgo, '4 hari lalu');
  });

  test('buildApplicantBundlePdf menghasilkan CV ATS valid (%PDF-)', () async {
    final pdf = await buildApplicantBundlePdf(
      profile: const ApplicantAtsProfile(
        name: 'Pelamar Contoh',
        email: 'pelamar@example.com',
        whatsapp: '6281200000001',
        city: 'Kota Contoh',
        education: 'S1 Informatika',
        university: 'Universitas Contoh',
        graduationYear: '2026',
        skills: 'Flutter, Dart',
        workPreference: 'Full Time, Magang / Intern · Kota Contoh',
        summary: 'Ringkasan pelamar contoh — siap berkembang 🚀',
        experiences: [
          (
            category: 'Magang',
            role: 'Divisi HRGA',
            organization: 'PT Contoh Mitra',
            period: 'Juli 2024 - Desember 2024',
            description: 'Mengelola data\nMembuat laporan mingguan',
          ),
          (
            category: 'Organisasi',
            role: 'Panitia Lokal',
            organization: 'Komunitas Kampus',
            period: 'Agustus 2023',
            description: 'Koordinasi acara',
          ),
        ],
        portfolioLinks: [(title: 'GitHub', url: 'https://github.com/example')],
        certificateTitles: ['Sertifikat Flutter Dasar'],
        jobTitle: 'Developer',
        company: 'PT Contoh Mitra',
        status: 'Ditinjau',
        appliedAt: '10 menit lalu',
      ),
    );
    expect(pdf.length, greaterThan(100));
    expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
  });

  testWidgets('PamasBrandMark menampilkan emblem animasi & slogan PAMAS Connect', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PamasBrandMark(),
              PamasBrandMark(onDark: true, compact: true),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(PamasLogoEmblem), findsNWidgets(2));
    expect(find.textContaining('PAMAS Connect'), findsNWidgets(2));
    expect(
      find.text('PERSATUAN ALUMNI DAN MAHASISWA ASPIRASI'),
      findsOneWidget,
    );
  });

  testWidgets('Tombol maskot Beranda membuka opsi Chat AI & Chat Admin', (
    tester,
  ) async {
    final store = PortalStore();
    addTearDown(store.dispose);

    await tester.pumpWidget(
      PortalScope(
        store: store,
        child: MaterialApp(home: Scaffold(body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showAssistantHubSheet(context),
            child: const Text('Buka Bantuan'),
          ),
        ))),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buka Bantuan'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hub-open-ai')), findsOneWidget);
    expect(find.byKey(const Key('hub-open-admin')), findsOneWidget);
    expect(find.text('Chat AI PAMAS'), findsOneWidget);
    expect(find.text('Chat Admin (Customer Service)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('hub-open-ai')));
    await tester.pumpAndSettle();
    expect(find.text('AI PAMAS Connect'), findsNWidgets(2));
    expect(find.text('IN BUILDING'), findsOneWidget);
    expect(find.text('Asisten AI Sedang Dibangun'), findsOneWidget);
    expect(find.byKey(const Key('ai-switch-admin')), findsOneWidget);
  });

  testWidgets('Sesi anggota yang dipulihkan saat web reload langsung masuk Beranda (tanpa terjebak LandingPage)', (
    tester,
  ) async {
    final store = PortalStore();
    addTearDown(store.dispose);

    await tester.pumpWidget(SambungApp(store: store, showLanding: true));
    await tester.pumpAndSettle();
    expect(find.byType(LandingPage), findsOneWidget);

    store.signIn(sampleUsers.firstWhere((u) => !u.canModerate));
    await tester.pumpAndSettle();
    expect(find.byType(LandingPage), findsNothing);
    expect(find.byType(PortalShell), findsOneWidget);
  });
}
