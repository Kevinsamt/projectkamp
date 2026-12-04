import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/otp_service.dart';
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

      store.setRole('u-andi', UserRole.staff);
      await Future<void>.delayed(Duration.zero);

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
}
