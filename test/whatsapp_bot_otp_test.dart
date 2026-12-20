import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sambung_app/main.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/services/whatsapp_bot_otp_service.dart';
import 'package:sambung_app/state/portal_store.dart';

/// Server OTP palsu: kode yang benar untuk semua nomor adalah 123456.
MockClient fakeServer({List<http.Request>? log, bool down = false}) {
  return MockClient((request) async {
    log?.add(request);
    if (down) throw http.ClientException('offline');
    if (request.url.path.endsWith('/otp/config')) {
      return http.Response(
        jsonEncode({
          'whatsappBotNumber': '6281200000009',
          'keyword': 'PAMAS',
          'ttlMinutes': 5,
        }),
        200,
      );
    }
    if (request.url.path.endsWith('/otp/request')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return body['phone'] == '6281298765432' && body['purpose'] == 'register'
          ? http.Response(jsonEncode({'error': 'contact_taken'}), 409)
          : http.Response(jsonEncode({'requested': true}), 200);
    }
    if (request.url.path.endsWith('/otp/verify')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      return body['code'] == '123456'
          ? http.Response(jsonEncode({'verified': true}), 200)
          : http.Response(
              jsonEncode({'verified': false, 'error': 'invalid'}),
              400,
            );
    }
    return http.Response('{"error":"not_found"}', 404);
  });
}

void main() {
  test(
    'WhatsApp ticket carries bot instructions; verify hits server',
    () async {
      final log = <http.Request>[];
      final service = WhatsAppBotOtpService(
        baseUrl: 'https://pamas.example/api/',
        client: fakeServer(log: log),
      );
      final ticket = await service.sendCode(
        OtpChannel.whatsapp,
        '6281234567890',
      );
      expect(ticket.viaWhatsAppBot, isTrue);
      expect(ticket.botNumber, '6281200000009');
      expect(ticket.botKeyword, 'PAMAS');
      final reg = await service.sendCode(
        OtpChannel.whatsapp,
        '6281234567890',
        purpose: OtpPurpose.register,
      );
      expect(reg.botKeyword, 'PAMAS'); // satu kata untuk semua
      // Selain login, aplikasi membuka permintaan kode dulu agar bot mau
      // membalas; permintaan login dibuka server saat kata sandi benar.
      expect(
        log
            .where((r) => r.url.path.endsWith('/otp/request'))
            .map((r) => jsonDecode(r.body)),
        [
          {'phone': '6281234567890', 'purpose': 'register'},
        ],
      );
      expect(
        () => service.sendCode(
          OtpChannel.whatsapp,
          '6281298765432',
          purpose: OtpPurpose.register,
        ),
        throwsA(
          isA<OtpRequestException>().having(
            (e) => e.message,
            'message',
            'Nomor WhatsApp sudah terdaftar. Silakan masuk.',
          ),
        ),
      );
      expect(ticket.debugCode, isNull); // kode tidak pernah dikirim ke aplikasi

      expect(
        await service.verifyCode(ticket, '000000'),
        OtpVerifyResult.invalid,
      );
      expect(
        await service.verifyCode(ticket, '123456'),
        OtpVerifyResult.success,
      );
      expect(log.last.url.toString(), 'https://pamas.example/api/otp/verify');
      expect(jsonDecode(log.last.body), {
        'phone': '6281234567890',
        'code': '123456',
      });
    },
  );

  test('Relative base URL "/api" (same-origin hosting) works', () async {
    final log = <http.Request>[];
    final service = WhatsAppBotOtpService(
      baseUrl: '/api',
      client: fakeServer(log: log),
    );
    final ticket = await service.sendCode(OtpChannel.whatsapp, '628123');
    expect(log.single.url.toString(), '/api/otp/config');
    expect(ticket.botNumber, '6281200000009');
  });

  test('Server down: sendCode throws, verify reports unavailable', () async {
    final service = WhatsAppBotOtpService(
      baseUrl: 'https://pamas.example/api',
      client: fakeServer(down: true),
    );
    expect(
      () => service.sendCode(OtpChannel.whatsapp, '6281234567890'),
      throwsA(isA<http.ClientException>()),
    );
    final ticket = OtpTicket(
      channel: OtpChannel.whatsapp,
      destination: '6281234567890',
      expiresAt: DateTime.now(),
      resendAvailableAt: DateTime.now(),
      botNumber: '6281200000009',
      botKeyword: 'PAMAS',
    );
    expect(
      await service.verifyCode(ticket, '123456'),
      OtpVerifyResult.unavailable,
    );
  });

  test('Gmail still uses the demo fallback until SMTP exists', () async {
    final service = WhatsAppBotOtpService(
      baseUrl: 'https://pamas.example/api',
      client: fakeServer(),
    );
    final ticket = await service.sendCode(OtpChannel.email, 'a@gmail.com');
    expect(ticket.viaWhatsAppBot, isFalse);
    expect(ticket.debugCode, isNotNull);
  });

  testWidgets('Login with real WhatsApp bot OTP flow', (tester) async {
    tester.view.physicalSize = const Size(420, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = PortalStore(
      otpService: WhatsAppBotOtpService(
        baseUrl: 'https://pamas.example/api',
        client: fakeServer(),
      ),
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));

    // HP: langsung masuk ke Beranda; buka layar login lewat Profil -> Masuk / Daftar.
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk / Daftar'));
    await tester.pumpAndSettle();
    // Satu pintu: sandi dulu, lalu OTP ke nomor WhatsApp akun.
    await tester.enterText(
      find.byKey(const Key('login-identifier')),
      'andi@example.com',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'pamas123');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('otp-open-whatsapp')), findsOneWidget);
    expect(find.textContaining('+6281200000009'), findsOneWidget);
    expect(find.byKey(const Key('otp-demo-code')), findsNothing);

    await tester.enterText(find.byKey(const Key('otp-input')), '999999');
    await tester.pumpAndSettle();
    expect(
      find.text('Kode salah. Periksa kembali pesan Anda.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const Key('otp-input')), '123456');
    await tester.pumpAndSettle();
    expect(store.currentUser?.id, 'u-andi');
  });

  testWidgets('Login OTP asks to send PAMAS and can resend', (tester) async {
    tester.view.physicalSize = const Size(420, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final log = <http.Request>[];
    final store = PortalStore(
      otpService: WhatsAppBotOtpService(
        baseUrl: '/api',
        client: fakeServer(log: log),
      ),
    );
    addTearDown(store.dispose);
    await tester.pumpWidget(SambungApp(store: store));
    // HP: langsung masuk ke Beranda; buka layar login lewat Profil -> Masuk / Daftar.
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Masuk / Daftar'));
    await tester.pumpAndSettle();
    // Satu pintu: sandi dulu, lalu OTP ke nomor WhatsApp akun.
    await tester.enterText(
      find.byKey(const Key('login-identifier')),
      'andi@example.com',
    );
    await tester.enterText(find.byKey(const Key('login-password')), 'pamas123');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Buka WhatsApp & kirim PAMAS'), findsOneWidget);
    expect(find.textContaining('DAFTAR'), findsNothing);

    // Kode belum ada di server → pesan jelas + tombol kirim ulang.
    await tester.enterText(find.byKey(const Key('otp-input')), '999999');
    await tester.pumpAndSettle();
    // Permintaan login dibuka server saat kata sandi benar, bukan aplikasi.
    expect(log.where((r) => r.url.path.endsWith('/otp/request')), isEmpty);
    await tester.tap(find.byKey(const Key('otp-resend')));
    await tester.pump();
    // Kirim ulang membuka satu permintaan baru (kata sandi dicek ulang).
    final resend = log.lastWhere((r) => r.url.path.endsWith('/otp/request'));
    expect(jsonDecode(resend.body), {
      'contact': 'andi@example.com',
      'password': 'pamas123',
      'phone': '6281234567890',
      'purpose': 'login',
    });
    expect(find.text('Kirim ulang kode dalam 30s'), findsOneWidget);
    expect(find.text('999999'), findsNothing); // kolom kode dikosongkan
    await tester.pump(const Duration(seconds: 31));
    expect(find.text('Kirim ulang kode'), findsOneWidget);
  });
}
