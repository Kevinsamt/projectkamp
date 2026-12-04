import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/services/user_api_service.dart';
import 'package:sambung_app/state/portal_store.dart';

void main() {
  test('PortalStore syncs admin login and role assignment to UserApiService', () async {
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

    final admin = await store.signInWithServer(
      channel: OtpChannel.email,
      contact: 'admin.pamas@gmail.com',
    );
    expect(admin?.isAdmin, true);

    store.setRole('u-andi', UserRole.staff);
    await Future<void>.delayed(Duration.zero);

    expect(store.userById('u-andi')?.role, UserRole.staff);
    expect(savedRoles['u-andi'], 'staff');
  });

  test('PortalStore.signInWithPassword sends password credentials', () async {
    String? sentMode;
    String? sentContact;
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
        sentMode = '${body['mode']}';
        sentContact = '${body['contact']}';
        if (body['password'] == 'pamas123') {
          return http.Response(
            jsonEncode({
              'token': 'tok-andi',
              'user': sampleUsers[2].toJson(),
            }),
            200,
          );
        }
        return http.Response('{"error":"invalid_credentials"}', 401);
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

    final ok = await store.signInWithPassword(
      identifier: 'andi@example.com',
      password: 'pamas123',
    );
    expect(ok.user?.id, 'u-andi');
    expect(sentMode, 'password');
    expect(sentContact, 'andi@example.com');
  });
}
