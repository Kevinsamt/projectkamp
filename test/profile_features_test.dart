import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/profile_edit_page.dart';
import 'package:sambung_app/state/portal_store.dart';

void main() {
  group('profile verification lock', () {
    test('verified members cannot change identity or education', () {
      final store = PortalStore()..signIn(sampleUsers[2]);
      addTearDown(store.dispose);
      final user = store.currentUser!;

      store.updateMyProfile(
        user.copyWith(
          name: 'Changed through legacy form',
          nim: '54321',
          gender: Gender.perempuan,
          birthPlace: 'Other city',
          city: 'Other residence',
          university: 'Other university',
          graduationYear: '2030',
        ),
      );
      store.updateCurrentUserProfile(
        name: 'Changed Name',
        nim: '12345',
        graduationOrigin: 'Other campus',
        bio: 'Updated bio',
        skills: const ['Dart'],
        workExperiences: const [],
        socialLinks: const SocialLinks(linkedin: 'linkedin.com/test'),
      );

      expect(store.currentUser!.name, user.name);
      expect(store.currentUser!.nim, user.nim);
      expect(store.currentUser!.gender, user.gender);
      expect(store.currentUser!.birthPlace, user.birthPlace);
      expect(store.currentUser!.city, user.city);
      expect(store.currentUser!.graduationOrigin, user.graduationOrigin);
      expect(store.currentUser!.university, user.university);
      expect(store.currentUser!.graduationYear, user.graduationYear);
      expect(store.currentUser!.bio, 'Updated bio');
      expect(store.currentUser!.skills, 'Dart');
    });

    testWidgets(
      'verified identity fields are disabled but bio remains editable',
      (tester) async {
        final store = PortalStore()..signIn(sampleUsers[2]);
        addTearDown(store.dispose);

        await tester.pumpWidget(
          PortalScope(
            store: store,
            child: const MaterialApp(home: ProfileEditPage()),
          ),
        );

        expect(
          tester
              .widget<TextFormField>(
                find.byKey(const Key('profile-name-input')),
              )
              .enabled,
          isFalse,
        );
        expect(
          tester
              .widget<TextFormField>(find.byKey(const Key('profile-nim-input')))
              .enabled,
          isFalse,
        );
        expect(
          tester
              .widget<TextFormField>(
                find.byKey(const Key('profile-graduation-input')),
              )
              .enabled,
          isFalse,
        );
        expect(
          tester
              .widget<TextFormField>(find.byKey(const Key('profile-bio-input')))
              .enabled,
          isTrue,
        );
      },
    );

    test('pending members can update identity and education', () {
      final store = PortalStore()..signIn(sampleUsers[4]);
      addTearDown(store.dispose);

      store.updateCurrentUserProfile(
        name: 'Updated Pending Member',
        nim: '98765',
        graduationOrigin: 'Universitas Baru',
        bio: 'Bio',
        skills: const [],
        workExperiences: const [],
        socialLinks: const SocialLinks(),
      );

      expect(store.currentUser!.name, 'Updated Pending Member');
      expect(store.currentUser!.nim, '98765');
      expect(store.currentUser!.graduationOrigin, 'Universitas Baru');
    });

    test('verification lock remains after an account is restricted', () {
      final store = PortalStore()..signIn(sampleUsers[0]);
      addTearDown(store.dispose);

      store.setAccountStatus('u-andi', AccountStatus.restricted);
      store.signIn(store.userById('u-andi')!);
      store.updateCurrentUserProfile(
        name: 'Attempted Change',
        nim: '12345',
        graduationOrigin: 'Other campus',
        bio: '',
        skills: const [],
        workExperiences: const [],
        socialLinks: const SocialLinks(),
      );

      expect(store.currentUser!.isVerified, isTrue);
      expect(store.currentUser!.name, sampleUsers[2].name);
      expect(store.currentUser!.status, AccountStatus.restricted);
    });
  });

  test('documents, saved jobs, theme, and support channels stay distinct', () {
    final store = PortalStore()..signIn(sampleUsers[2]);
    addTearDown(store.dispose);
    final bytes = Uint8List.fromList([1, 2, 3]);

    store.upsertProfileDocument(
      type: DocumentType.cv,
      fileName: 'cv.pdf',
      title: '',
      bytes: bytes,
      sizeBytes: bytes.length,
    );
    store.sendSupportMessage(channel: SupportChannel.staff, text: 'Dokumen?');
    store.sendSupportMessage(channel: SupportChannel.admin, text: 'Akun?');
    store.setThemeMode(ThemeMode.dark);

    expect(store.currentUser!.documents.single.fileName, 'cv.pdf');
    expect(store.supportMessagesFor(SupportChannel.staff), hasLength(1));
    expect(store.supportMessagesFor(SupportChannel.admin), hasLength(1));
    expect(
      store.supportMessagesFor(SupportChannel.staff).single.text,
      'Dokumen?',
    );
    expect(store.isDarkMode, isTrue);
    expect(store.savedJobs, hasLength(1));
  });
}
