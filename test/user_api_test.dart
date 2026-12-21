import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sambung_app/main.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/services/session_storage.dart';
import 'package:sambung_app/services/user_api_service.dart';
import 'package:sambung_app/state/portal_store.dart';

void main() {
  test(
    'PortalStore syncs admin login and role assignment to UserApiService',
    () async {
      final savedRoles = <String, String>{};
      final mockClient = MockClient((req) async {
        if (req.method == 'GET' && req.url.path == '/api/users') {
          return http.Response(
            jsonEncode({
              'users': [for (final u in sampleUsers) u.toJson()],
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/auth/login') {
          return http.Response(
            jsonEncode({
              'token': 'tok-admin',
              'user': sampleUsers.first.toJson(),
            }),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/auth/me') {
          return http.Response(
            jsonEncode({'user': sampleUsers.first.toJson()}),
            200,
          );
        }
        if (req.method == 'PATCH' && req.url.path == '/api/users/u-andi') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          savedRoles['u-andi'] = '${body['role']}';
          expect(req.headers['authorization'], 'Bearer tok-admin');
          return http.Response(jsonEncode({'user': body}), 200);
        }
        return http.Response('{"error":"not_found"}', 404);
      });

      final api = UserApiService(
        baseUrl: 'https://pamas.example/api',
        client: mockClient,
      );
      final store = PortalStore(otpService: MockOtpService(), userApi: api);
      addTearDown(store.dispose);

      final admin = await store.signInWithPassword(
        identifier: 'admin.pamas@gmail.com',
        password: 'pamas123',
      );
      expect(admin.user?.isAdmin, true);

      for (var i = 0; i < 100 && store.userById('u-andi') == null; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      expect(store.userById('u-andi'), isNotNull);

      store.setRole('u-andi', UserRole.staff);
      for (var i = 0; i < 100 && !savedRoles.containsKey('u-andi'); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }

      expect(store.userById('u-andi')?.role, UserRole.staff);
      expect(savedRoles['u-andi'], 'staff');
    },
  );

  test('signInWithPassword: password first, then OTP proof', () async {
    String? sentContact;
    String? sentProof;
    final mockClient = MockClient((req) async {
      if (req.method == 'GET' && req.url.path == '/api/users') {
        return http.Response('{"users":[]}', 200);
      }
      if (req.method == 'GET' && req.url.path == '/api/portal') {
        return http.Response(
          '{"jobs":[],"posts":[],"reports":[],"notifications":[],"savedJobIds":[],"applications":[]}',
          200,
        );
      }
      if (req.method == 'POST' && req.url.path == '/api/auth/login') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        sentContact = '${body['contact']}';
        sentProof = body['otpProof'] as String?;
        if (body['password'] != 'pamas123') {
          return http.Response('{"error":"invalid_credentials"}', 401);
        }
        if (body['otpProof'] == null) {
          return http.Response(
            '{"error":"otp_required","otpPhone":"6281234567890"}',
            401,
          );
        }
        return http.Response(
          jsonEncode({'token': 'tok-andi', 'user': sampleUsers[2].toJson()}),
          200,
        );
      }
      return http.Response('{"error":"not_found"}', 404);
    });

    final api = UserApiService(
      baseUrl: 'https://pamas.example/api',
      client: mockClient,
    );
    final store = PortalStore(otpService: MockOtpService(), userApi: api);
    addTearDown(store.dispose);

    final bad = await store.signInWithPassword(
      identifier: 'andi@example.com',
      password: 'wrong',
    );
    expect(bad.user, isNull);
    expect(bad.error, isNotNull);

    expect(bad.otpPhone, isNull);

    // Sandi benar → server meminta OTP ke nomor WhatsApp akun.
    final step1 = await store.signInWithPassword(
      identifier: 'andi@example.com',
      password: 'pamas123',
    );
    expect(step1.user, isNull);
    expect(step1.otpPhone, '6281234567890');
    expect(sentContact, 'andi@example.com');
    expect(sentProof, isNull);
    expect(store.currentUser, isNull);
  });

  test(
    'Sesi aplikasi: tetap masuk setelah dibuka ulang, sampai Keluar',
    () async {
      final valid = <String>{};
      final loggedOut = <String>[];
      final storage = MemorySessionStorage();
      final client = _sessionServer(validTokens: valid, loggedOut: loggedOut);

      var store = _sessionStore(client, storage);
      await store.sessionRestored;
      expect(store.currentUser, isNull);
      final login = await store.signInWithPassword(
        identifier: 'andi@example.com',
        password: 'pamas123',
        otpVerified: true,
      );
      expect(login.user?.id, 'u-andi');
      await _settle();
      expect(storage.session?.token, 'tok-1');
      expect(storage.session?.expiresAt, isNull); // aplikasi: tanpa batas
      store.dispose();

      // Aplikasi ditutup lalu dibuka lagi: langsung masuk.
      store = _sessionStore(client, storage);
      await store.sessionRestored;
      expect(store.currentUser?.id, 'u-andi');

      // Keluar: sesi dihapus di server dan di perangkat.
      store.signOut();
      await _settle();
      expect(loggedOut, ['tok-1']);
      expect(storage.session, isNull);
      store.dispose();

      store = _sessionStore(client, storage);
      addTearDown(store.dispose);
      await store.sessionRestored;
      expect(store.currentUser, isNull);
    },
  );

  test('Sesi web: habis setelah 24 jam, harus login ulang', () async {
    final valid = <String>{};
    final storage = MemorySessionStorage();
    var now = DateTime(2026, 12, 7, 9);
    final client = _sessionServer(
      validTokens: valid,
      loggedOut: [],
      expiresAtMs: now.add(const Duration(hours: 24)).millisecondsSinceEpoch,
    );

    var store = _sessionStore(client, storage, clock: () => now);
    await store.sessionRestored;
    await store.signInWithPassword(
      identifier: 'andi@example.com',
      password: 'pamas123',
      otpVerified: true,
    );
    await _settle();
    expect(
      storage.session?.expiresAt,
      DateTime(2026, 12, 7, 9).add(const Duration(hours: 24)),
    );
    store.dispose();

    // Dibuka lagi 23 jam kemudian: masih masuk.
    now = now.add(const Duration(hours: 23));
    store = _sessionStore(client, storage, clock: () => now);
    await store.sessionRestored;
    expect(store.currentUser?.id, 'u-andi');
    store.dispose();

    // Dibuka lagi setelah 24 jam: keluar & sesi di perangkat dihapus.
    now = now.add(const Duration(hours: 2));
    store = _sessionStore(client, storage, clock: () => now);
    addTearDown(store.dispose);
    await store.sessionRestored;
    expect(store.currentUser, isNull);
    expect(store.sessionExpired, isTrue);
    expect(storage.session, isNull);
  });

  test(
    'Sesi web: halaman yang tetap terbuka ikut keluar saat 24 jam habis',
    () async {
      final storage = MemorySessionStorage();
      final login = DateTime.now();
      final client = _sessionServer(
        validTokens: {},
        loggedOut: [],
        // Anggap login 24 jam kurang 50 ms yang lalu.
        expiresAtMs: login
            .add(const Duration(milliseconds: 50))
            .millisecondsSinceEpoch,
      );
      final store = _sessionStore(client, storage);
      addTearDown(store.dispose);
      await store.sessionRestored;
      await store.signInWithPassword(
        identifier: 'andi@example.com',
        password: 'pamas123',
        otpVerified: true,
      );
      expect(store.currentUser?.id, 'u-andi');
      await Future<void>.delayed(const Duration(milliseconds: 150));
      expect(store.currentUser, isNull);
      expect(store.sessionExpired, isTrue);
      expect(storage.session, isNull);
    },
  );

  test(
    'Sesi tersimpan yang ditolak server (diblokir / sudah keluar) dihapus',
    () async {
      final storage = MemorySessionStorage()
        ..session = StoredSession(
          token: 'tok-lama',
          user: const PortalUser(
            id: 'u-andi',
            name: 'Andi Pratama',
            email: 'andi@example.com',
            whatsapp: '6281234567890',
            role: UserRole.anggota,
          ),
        );
      final store = _sessionStore(
        _sessionServer(validTokens: {}, loggedOut: []),
        storage,
      );
      addTearDown(store.dispose);
      await store.sessionRestored;
      expect(store.currentUser, isNull);
      expect(storage.session, isNull);
    },
  );

  test(
    'createPost, addComment, dan deleteComment sinkron dengan ID server',
    () async {
      final deletedCalls = <String>[];
      final mockClient = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/api/auth/login') {
          return http.Response(
            jsonEncode({'token': 'tok-andi', 'user': sampleUsers[2].toJson()}),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/users') {
          return http.Response('{"users":[]}', 200);
        }
        if (req.method == 'GET' && req.url.path == '/api/portal') {
          return http.Response(
            '{"jobs":[],"posts":[],"reports":[],"notifications":[],"savedJobIds":[],"applications":[]}',
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/posts') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'post': {...body, 'id': 'srv-post-1', 'createdAgo': 'Baru saja'},
            }),
            201,
          );
        }
        if (req.method == 'POST' &&
            req.url.path == '/api/posts/srv-post-1/comments') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'post': {
                'id': 'srv-post-1',
                'authorId': 'u-andi',
                'authorName': 'Andi Pratama',
                'content': 'Halo server',
                'createdAgo': 'Baru saja',
                'category': 'berbagi',
                'likedBy': <String>[],
                'comments': [
                  {
                    'id': 'srv-c-1',
                    'authorId': 'u-andi',
                    'authorName': 'Andi Pratama',
                    'text': body['text'],
                    'createdAgo': 'Baru saja',
                  },
                ],
              },
            }),
            201,
          );
        }
        if (req.method == 'DELETE' &&
            req.url.path == '/api/posts/srv-post-1/comments/srv-c-1') {
          deletedCalls.add(req.url.path);
          return http.Response('{"post":{"id":"srv-post-1"}}', 200);
        }
        return http.Response('{"error":"not_found"}', 404);
      });

      final api = UserApiService(
        baseUrl: 'https://pamas.example/api',
        client: mockClient,
      );
      final store = PortalStore(otpService: MockOtpService(), userApi: api);
      addTearDown(store.dispose);

      await store.signInWithPassword(
        identifier: 'andi@example.com',
        password: 'pamas123',
        otpVerified: true,
      );
      await _settle();

      store.createPost('Halo server', PostCategory.berbagi);
      await _settle();
      expect(store.posts.first.id, 'srv-post-1');

      store.addComment('srv-post-1', 'Tes hapus komentar');
      await _settle();
      expect(store.posts.first.comments.single.id, 'srv-c-1');

      store.deleteComment('srv-post-1', 'srv-c-1');
      await _settle();
      expect(store.posts.first.comments, isEmpty);
      expect(deletedCalls, ['/api/posts/srv-post-1/comments/srv-c-1']);
    },
  );

  test('FeedPost JSON round-trips compressed inline photo bytes', () {
    final raw = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
    final original = FeedPost(
      id: 'p-photo',
      authorId: 'u-andi',
      authorName: 'Andi Pratama',
      content: '',
      createdAgo: 'Baru saja',
      category: PostCategory.berbagi,
      media: [PostMedia(type: PostMediaType.image, bytes: raw)],
    );
    final decoded = FeedPost.fromJson(original.toJson());
    expect(decoded.media, hasLength(1));
    expect(decoded.media.single.bytes, raw);
  });

  test('saveMyDocuments dan loadDocumentFile sinkron dengan API', () async {
    final mockClient = MockClient((req) async {
      if (req.method == 'POST' && req.url.path == '/api/auth/login') {
        return http.Response(
          jsonEncode({'token': 'tok-andi', 'user': sampleUsers[2].toJson()}),
          200,
        );
      }
      if (req.method == 'GET' && req.url.path == '/api/users') {
        return http.Response('{"users":[]}', 200);
      }
      if (req.method == 'GET' && req.url.path == '/api/portal') {
        return http.Response(
          '{"jobs":[],"posts":[],"reports":[],"notifications":[],"savedJobIds":[],"applications":[]}',
          200,
        );
      }
      if (req.method == 'PATCH' && req.url.path == '/api/me') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final rawDocs = (body['documents'] as List<dynamic>?) ?? const [];
        final stripped = [
          for (final d in rawDocs)
            if (d is Map<String, dynamic>)
              {...d, 'data': null, 'hasData': d['data'] != null},
        ];
        return http.Response(
          jsonEncode({
            'user': {...sampleUsers[2].toJson(), 'documents': stripped},
          }),
          200,
        );
      }
      if (req.method == 'GET' &&
          req.url.path == '/api/users/u-andi/documents/doc-1') {
        return http.Response(
          jsonEncode({
            'document': {
              'id': 'doc-1',
              'kind': 'cv',
              'title': 'CV Andi',
              'fileName': 'cv.pdf',
              'mimeType': 'application/pdf',
              'data': 'JVBERi0=',
              'hasData': true,
            },
          }),
          200,
        );
      }
      return http.Response('{"error":"not_found"}', 404);
    });

    final api = UserApiService(
      baseUrl: 'https://pamas.example/api',
      client: mockClient,
    );
    final store = PortalStore(otpService: MockOtpService(), userApi: api);
    addTearDown(store.dispose);

    await store.signInWithPassword(
      identifier: 'andi@example.com',
      password: 'pamas123',
      otpVerified: true,
    );
    await _settle();

    final err = await store.saveMyDocuments([
      const UserDocument(
        id: 'doc-1',
        kind: UserDocumentKind.cv,
        title: 'CV Andi',
        fileName: 'cv.pdf',
        mimeType: 'application/pdf',
        data: 'JVBERi0=',
        hasData: true,
      ),
    ]);
    expect(err, isNull);
    expect(store.currentUser!.documents.single.title, 'CV Andi');

    final loaded = await store.loadDocumentFile(
      'u-andi',
      const UserDocument(
        id: 'doc-1',
        kind: UserDocumentKind.cv,
        title: 'CV Andi',
        hasData: true,
      ),
    );
    expect(loaded?.data, 'JVBERi0=');
  });

  test(
    'PortalStore syncs trainings from /api/portal and admin CRUD requests',
    () async {
      final requests = <String>[];
      final adminJson = sampleUsers.first.toJson();
      final mockClient = MockClient((req) async {
        requests.add('${req.method} ${req.url.path}');
        if (req.method == 'GET' && req.url.path == '/api/users') {
          return http.Response(
            jsonEncode({
              'users': [adminJson],
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/auth/login') {
          return http.Response(
            jsonEncode({'token': 'tok-admin', 'user': adminJson}),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/portal') {
          return http.Response(
            jsonEncode({
              'jobs': const [],
              'trainings': [sampleTrainings.first.toJson()],
              'posts': const [],
              'reports': const [],
              'notifications': const [],
              'savedJobIds': const [],
              'applications': const [],
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/trainings') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'training': body}), 201);
        }
        if (req.method == 'PATCH' &&
            req.url.path.startsWith('/api/trainings/')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'training': body}), 200);
        }
        if (req.method == 'DELETE' &&
            req.url.path.startsWith('/api/trainings/')) {
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{"error":"not_found"}', 404);
      });

      final api = UserApiService(
        baseUrl: 'https://pamas.example/api',
        client: mockClient,
      );
      final store = PortalStore(otpService: MockOtpService(), userApi: api);
      addTearDown(store.dispose);

      await store.signInWithPassword(
        identifier: 'admin.pamas@gmail.com',
        password: 'pamas123',
        otpVerified: true,
      );
      await _settle();

      expect(store.trainings.length, 1);
      expect(store.trainings.first.id, sampleTrainings.first.id);

      final created = store.postTraining(
        const TrainingItem(
          id: '',
          category: 'Teknologi',
          title: 'Kelas UI/UX',
          bannerHeadline: 'Design well.',
          instructor: 'Dian',
          duration: '3 Modul',
          badgeLabel: 'Gratis',
          darkBanner: true,
          progress: 0,
          lessonsCount: 1,
          summary: 'Ringkasan',
          syllabus: ['1. Dasar'],
        ),
      );
      expect(created, isNotNull);
      await _settle();
      expect(requests, contains('POST /api/trainings'));

      store.updateTraining(
        TrainingItem(
          id: created!.id,
          category: created.category,
          title: 'Kelas UI/UX Pro',
          bannerHeadline: created.bannerHeadline,
          instructor: created.instructor,
          duration: created.duration,
          badgeLabel: 'Bersertifikat',
          darkBanner: created.darkBanner,
          progress: 0,
          lessonsCount: 1,
          summary: created.summary,
          syllabus: created.syllabus,
        ),
      );
      await _settle();
      expect(store.trainings.any((t) => t.title == 'Kelas UI/UX Pro'), isTrue);
      expect(requests, contains('PATCH /api/trainings/${created.id}'));

      store.deleteTraining(created.id);
      await _settle();
      expect(store.trainings.any((t) => t.id == created.id), isFalse);
      expect(requests, contains('DELETE /api/trainings/${created.id}'));
    },
  );

  test(
    'PortalStore handles training modules, task submission, and grading',
    () async {
      final store = PortalStore();
      addTearDown(store.dispose);

      // Admin/Staff membuat kelas dengan 2 modul (1 materi, 1 tugas).
      store.signIn(sampleUsers.first);
      final tr = store.postTraining(
        const TrainingItem(
          id: '',
          category: 'Coding',
          title: 'Belajar Coding',
          bannerHeadline: 'BELAJAR CODING',
          instructor: 'Kevin',
          duration: '2 Modul',
          badgeLabel: 'Gratis',
          darkBanner: true,
          progress: 0,
          lessonsCount: 2,
          summary: 'Kelas dasar coding.',
          syllabus: ['1. Dasar', '2. Proyek'],
          modules: [
            TrainingModule(
              id: 'm1',
              title: '1. Dasar',
              materialContent: 'Penjelasan dasar',
            ),
            TrainingModule(
              id: 'm2',
              title: '2. Proyek',
              hasTask: true,
              taskPrompt: 'Unggah proyek mini.',
            ),
          ],
        ),
      );
      expect(tr, isNotNull);

      // Anggota menyelesaikan modul 1 & mengirim submission modul 2.
      final andi = sampleUsers.firstWhere((u) => u.id == 'u-andi');
      store.signIn(andi);
      await store.toggleModuleCompleted(tr!.id, 'm1', completed: true);
      expect(store.progressForTraining(tr), 0.5);

      final subErr = await store.submitTrainingTask(
        trainingId: tr.id,
        moduleId: 'm2',
        note: 'Proyek sudah selesai',
        linkUrl: 'https://github.com/andi/proyek',
      );
      expect(subErr, isNull);
      final mySub = store.mySubmissionFor(tr.id, 'm2');
      expect(mySub, isNotNull);
      expect(mySub!.status, TrainingSubmissionStatus.submitted);

      // Staff menilai tugas menjadi Lulus (90).
      final staff = sampleUsers.firstWhere((u) => u.role == UserRole.staff);
      store.signIn(staff);
      final graded = await store.gradeTrainingSubmission(
        trainingId: tr.id,
        submissionId: mySub.id,
        status: TrainingSubmissionStatus.passed,
        score: 90,
        feedback: 'Mantap!',
      );
      expect(graded, isTrue);
      expect(store.submissionsForTraining(tr.id).single.score, 90);
      expect(
        store.submissionsForTraining(tr.id).single.status,
        TrainingSubmissionStatus.passed,
      );
    },
  );

  test(
    'PortalStore syncs MoU companies CRUD and updates related jobs',
    () async {
      final requests = <String>[];
      final adminJson = sampleUsers.first.toJson();
      final mockClient = MockClient((req) async {
        requests.add('${req.method} ${req.url.path}');
        if (req.method == 'GET' && req.url.path == '/api/users') {
          return http.Response(
            jsonEncode({
              'users': [adminJson],
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/auth/login') {
          return http.Response(
            jsonEncode({'token': 'tok-admin', 'user': adminJson}),
            200,
          );
        }
        if (req.method == 'GET' && req.url.path == '/api/portal') {
          return http.Response(
            jsonEncode({
              'jobs': const [],
              'companies': [sampleCompanies.first.toJson()],
              'trainings': const [],
              'posts': const [],
              'reports': const [],
              'notifications': const [],
              'savedJobIds': const [],
              'applications': const [],
            }),
            200,
          );
        }
        if (req.method == 'POST' && req.url.path == '/api/companies') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'company': body}), 201);
        }
        if (req.method == 'PATCH' &&
            req.url.path.startsWith('/api/companies/')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(jsonEncode({'company': body}), 200);
        }
        if (req.method == 'DELETE' &&
            req.url.path.startsWith('/api/companies/')) {
          return http.Response('{"ok":true}', 200);
        }
        return http.Response('{"error":"not_found"}', 404);
      });

      final api = UserApiService(
        baseUrl: 'https://pamas.example/api',
        client: mockClient,
      );
      final store = PortalStore(otpService: MockOtpService(), userApi: api);
      addTearDown(store.dispose);

      await store.signInWithPassword(
        identifier: 'admin.pamas@gmail.com',
        password: 'pamas123',
        otpVerified: true,
      );
      await _settle();

      expect(store.companies.length, 1);
      expect(store.companyById(sampleCompanies.first.id), isNotNull);

      final created = store.postCompany(
        const CompanyInfo(
          id: '',
          name: 'PT Karya Mitra',
          industry: 'Teknologi',
          location: 'Medan',
          address: 'Jl. Merdeka 1',
          employeeCount: '50-100',
          foundedYear: '2020',
          website: 'karya.id',
          about: 'Mitra baru',
          alumniCount: 5,
          isOfficialPartner: true,
          badgeLabel: 'Mitra Resmi MoU',
          mouNumber: 'MoU-01/2026',
          logoText: 'KM',
          logoSubtext: 'KARYA',
          logoColor: Color(0xFFC62828),
        ),
      );
      expect(created, isNotNull);
      await _settle();
      expect(requests, contains('POST /api/companies'));

      store.postJob(
        JobDraft(
          title: 'Developer',
          company: CompanyChoice.partner(created!),
          location: 'Medan',
          workType: 'Full-time',
          workMode: 'Hybrid',
          description: 'Kerja',
          requirements: const [],
          benefits: const [],
        ),
      );

      store.updateCompany(
        CompanyInfo(
          id: created.id,
          name: 'PT Karya Sejahtera',
          industry: created.industry,
          location: created.location,
          address: created.address,
          employeeCount: created.employeeCount,
          foundedYear: created.foundedYear,
          website: created.website,
          about: created.about,
          alumniCount: created.alumniCount,
          isOfficialPartner: created.isOfficialPartner,
          badgeLabel: created.badgeLabel,
          mouNumber: created.mouNumber,
          logoText: created.logoText,
          logoSubtext: created.logoSubtext,
          logoColor: created.logoColor,
          logoImage: 'data:image/jpeg;base64,AAAA',
        ),
      );
      await _settle();
      expect(store.jobs.first.company, 'PT Karya Sejahtera');
      expect(store.jobs.first.logoImage, 'data:image/jpeg;base64,AAAA');
      expect(requests, contains('PATCH /api/companies/${created.id}'));

      store.deleteCompany(created.id);
      await _settle();
      expect(store.companyById(created.id), isNull);
      expect(requests, contains('DELETE /api/companies/${created.id}'));
    },
  );

  test(
    'Daftar akun baru langsung memuat isi portal (bukan sisa mode tamu)',
    () async {
      final store = PortalStore(
        otpService: MockOtpService(),
        userApi: UserApiService(
          baseUrl: 'https://pamas.example/api',
          client: _memberOnlyPortalServer(),
        ),
        sessionStorage: MemorySessionStorage(),
      );
      addTearDown(store.dispose);
      await store.sessionRestored;
      await _settle();
      // Tamu: isi kosong, hanya jumlah untuk halaman informasi.
      expect(store.posts, isEmpty);
      expect(store.publicPostCount, 1);

      final user = await store.registerMemberWithServer(
        const PortalUser(
          id: '',
          name: 'Budi Baru',
          email: 'budi.baru@gmail.com',
          whatsapp: '081355566677',
          role: UserRole.anggota,
          university: 'Universitas Sumatera Utara',
        ),
        channel: OtpChannel.whatsapp,
        password: 'sandibaru123',
      );
      expect(user, isNotNull);
      store.signIn(user!);
      // Selama data sesi diunduh, aplikasi menampilkan layar memuat.
      expect(store.isLoadingSessionData, isTrue);
      await _settle();
      expect(store.isLoadingSessionData, isFalse);
      expect(store.posts, hasLength(1));
    },
  );

  testWidgets('Setelah login, layar memuat tampil sampai isi portal tiba', (
    tester,
  ) async {
    final andi = sampleUsers.firstWhere((u) => u.id == 'u-andi');
    final client = MockClient((req) async {
      final signedIn = (req.headers['authorization'] ?? '').startsWith(
        'Bearer ',
      );
      switch (req.url.path) {
        case '/api/auth/me':
          return http.Response(jsonEncode({'user': andi.toJson()}), 200);
        case '/api/users':
          return http.Response('{"users":[]}', 200);
        case '/api/portal':
          // Server lambat: isi baru tiba setelah 2 detik.
          await Future<void>.delayed(const Duration(seconds: 2));
          return http.Response(
            jsonEncode({
              'posts': signedIn ? [samplePosts.first.toJson()] : [],
              'jobs': [],
            }),
            200,
          );
      }
      return http.Response('{"error":"not_found"}', 404);
    });
    final storage = MemorySessionStorage()
      ..session = StoredSession(token: 'tok-andi', user: andi);
    final store = PortalStore(
      otpService: MockOtpService(),
      userApi: UserApiService(
        baseUrl: 'https://pamas.example/api',
        client: client,
      ),
      sessionStorage: storage,
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    await tester.pump();
    await tester.pump();

    expect(store.currentUser?.id, 'u-andi');
    expect(find.text('Memuat data PAMAS…'), findsOneWidget);
    expect(find.text('Kabar Pasukan'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(find.text('Memuat data PAMAS…'), findsNothing);
    expect(store.posts, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    store.dispose();
  });
}

/// Server palsu yang meniru aturan baru: isi portal hanya untuk sesi login,
/// tamu cukup menerima jumlahnya.
MockClient _memberOnlyPortalServer() {
  final budi = {
    'id': 'u-budi',
    'name': 'Budi Baru',
    'email': 'budi.baru@gmail.com',
    'whatsapp': '6281355566677',
    'role': 'anggota',
    'status': 'pending',
  };
  return MockClient((req) async {
    final signedIn = (req.headers['authorization'] ?? '').startsWith('Bearer ');
    switch (req.url.path) {
      case '/api/auth/register':
        return http.Response(
          jsonEncode({'token': 'tok-budi', 'user': budi}),
          201,
        );
      case '/api/users':
        return http.Response('{"users":[]}', 200);
      case '/api/portal':
        return http.Response(
          jsonEncode({
            'posts': signedIn ? [samplePosts.first.toJson()] : [],
            'jobs': [],
            'stats': {'jobs': 0, 'posts': 1},
          }),
          200,
        );
    }
    return http.Response('{"error":"not_found"}', 404);
  });
}

/// Server palsu untuk sesi: login selalu berhasil (bukti OTP dianggap sah),
/// `/auth/me` hanya menerima token di [validTokens].
MockClient _sessionServer({
  required Set<String> validTokens,
  required List<String> loggedOut,
  int? expiresAtMs,
}) {
  final andi = {
    'id': 'u-andi',
    'name': 'Andi Pratama',
    'email': 'andi@example.com',
    'whatsapp': '6281234567890',
    'role': 'anggota',
    'status': 'active',
  };
  return MockClient((req) async {
    final auth = req.headers['authorization'] ?? '';
    final token = auth.startsWith('Bearer ') ? auth.substring(7) : '';
    switch (req.url.path) {
      case '/api/auth/login':
        validTokens.add('tok-1');
        return http.Response(
          jsonEncode({
            'token': 'tok-1',
            'expiresAt': expiresAtMs,
            'user': andi,
          }),
          200,
        );
      case '/api/auth/me':
        return validTokens.contains(token)
            ? http.Response(jsonEncode({'user': andi}), 200)
            : http.Response('{"error":"unauthorized"}', 401);
      case '/api/auth/logout':
        loggedOut.add(token);
        validTokens.remove(token);
        return http.Response('{"ok":true}', 200);
      case '/api/users':
        return http.Response('{"users":[]}', 200);
      case '/api/portal':
        return http.Response(
          '{"jobs":[],"posts":[],"reports":[],"notifications":[],"savedJobIds":[],"applications":[]}',
          200,
        );
    }
    return http.Response('{"error":"not_found"}', 404);
  });
}

PortalStore _sessionStore(
  MockClient client,
  SessionStorage storage, {
  DateTime Function()? clock,
}) => PortalStore(
  otpService: MockOtpService(),
  userApi: UserApiService(baseUrl: 'https://pamas.example/api', client: client),
  sessionStorage: storage,
  clock: clock,
);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));
