import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:sambung_app/services/otp_service.dart';

/// Alamat server OTP, diisi saat build:
/// `flutter build web --dart-define=PAMAS_API_BASE_URL=https://domain/api`.
/// Kosong = mode demo ([MockOtpService]).
const pamasApiBaseUrl = String.fromEnvironment('PAMAS_API_BASE_URL');

/// OTP WhatsApp sungguhan lewat bot (lihat `server/`).
///
/// Alurnya "terbalik": aplikasi tidak mengirim kode. Pengguna mengirim kata
/// kunci ke nomor bot dari nomor WhatsApp-nya — "PAMAS" untuk daftar, masuk,
/// ganti nomor, maupun kirim ulang (diatur di server) — bot membalas kode;
/// aplikasi memverifikasi `{phone, code}` ke server.
///
/// Kanal Gmail belum punya server email, jadi tetap memakai [emailFallback]
/// (mode demo) sampai SMTP disiapkan.
class WhatsAppBotOtpService implements OtpService {
  WhatsAppBotOtpService({
    required String baseUrl,
    http.Client? client,
    OtpService? emailFallback,
    DateTime Function()? clock,
  }) : _baseUrl = baseUrl.replaceAll(RegExp(r'/+$'), ''),
       _client = client ?? http.Client(),
       _emailFallback = emailFallback ?? MockOtpService(),
       _clock = clock ?? DateTime.now;

  final String _baseUrl;
  final http.Client _client;
  final OtpService _emailFallback;
  final DateTime Function() _clock;
  static const _timeout = Duration(seconds: 12);

  ({String number, String keyword, int ttlMinutes})? _config;
  String? _lastOtpProof;

  String? takeOtpProof() {
    final proof = _lastOtpProof;
    _lastOtpProof = null;
    return proof;
  }

  Future<({String number, String keyword, int ttlMinutes})>
  _loadConfig() async {
    final cached = _config;
    if (cached != null) return cached;
    final res = await _client
        .get(Uri.parse('$_baseUrl/otp/config'))
        .timeout(_timeout);
    if (res.statusCode != 200) {
      throw OtpUnavailableException('config HTTP ${res.statusCode}');
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final number = '${body['whatsappBotNumber'] ?? ''}';
    if (number.isEmpty) throw OtpUnavailableException('nomor bot kosong');
    return _config = (
      number: number,
      keyword: '${body['keyword'] ?? 'PAMAS'}',
      ttlMinutes: (body['ttlMinutes'] as num?)?.toInt() ?? 5,
    );
  }

  @override
  Future<OtpTicket> sendCode(
    OtpChannel channel,
    String destination, {
    OtpPurpose purpose = OtpPurpose.login,
  }) async {
    if (channel == OtpChannel.email) {
      return _emailFallback.sendCode(channel, destination, purpose: purpose);
    }
    final config = await _loadConfig();
    final now = _clock();
    return OtpTicket(
      channel: channel,
      destination: destination,
      expiresAt: now.add(Duration(minutes: config.ttlMinutes)),
      // Pengguna bisa meminta kode baru kapan saja dengan mengirim ulang
      // kata kunci; server yang membatasi frekuensinya.
      resendAvailableAt: now,
      botNumber: config.number,
      botKeyword: config.keyword,
    );
  }

  @override
  Future<OtpVerifyResult> verifyCode(OtpTicket ticket, String code) async {
    if (!ticket.viaWhatsAppBot) return _emailFallback.verifyCode(ticket, code);
    try {
      final res = await _client
          .post(
            Uri.parse('$_baseUrl/otp/verify'),
            headers: {'content-type': 'application/json'},
            body: jsonEncode({
              'phone': ticket.destination,
              'code': code.trim(),
            }),
          )
          .timeout(_timeout);
      if (res.statusCode == 200) {
        _lastOtpProof = res.headers['x-otp-proof'];
        return OtpVerifyResult.success;
      }
      final error = (jsonDecode(res.body) as Map<String, dynamic>)['error'];
      return switch (error) {
        'invalid' => OtpVerifyResult.invalid,
        'expired' => OtpVerifyResult.expired,
        'too_many_attempts' ||
        'rate_limited' => OtpVerifyResult.tooManyAttempts,
        _ => OtpVerifyResult.invalid,
      };
    } on Object {
      return OtpVerifyResult.unavailable;
    }
  }
}

class OtpUnavailableException implements Exception {
  OtpUnavailableException(this.message);

  final String message;

  @override
  String toString() => 'Server OTP tidak tersedia: $message';
}
