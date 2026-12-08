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
    Map<String, String> requestData = const {},
  }) async {
    if (channel == OtpChannel.email) {
      return _emailFallback.sendCode(channel, destination, purpose: purpose);
    }
    final config = await _loadConfig();
    // Permintaan login sudah dibuka server saat kata sandi benar.
    if (purpose != OtpPurpose.login) {
      await _openRequest(destination, purpose, requestData);
    }
    return _ticket(config, channel, destination, purpose, requestData);
  }

  OtpTicket _ticket(
    ({String number, String keyword, int ttlMinutes}) config,
    OtpChannel channel,
    String destination,
    OtpPurpose purpose,
    Map<String, String> requestData,
  ) {
    final now = _clock();
    return OtpTicket(
      channel: channel,
      destination: destination,
      expiresAt: now.add(Duration(minutes: config.ttlMinutes)),
      // Satu permintaan = satu kode; kode baru lewat "Kirim ulang kode".
      resendAvailableAt: now,
      botNumber: config.number,
      botKeyword: config.keyword,
      purpose: purpose,
      requestData: requestData,
    );
  }

  @override
  Future<OtpTicket> resendCode(OtpTicket ticket) async {
    if (!ticket.viaWhatsAppBot) return _emailFallback.resendCode(ticket);
    final config = await _loadConfig();
    await _openRequest(ticket.destination, ticket.purpose, ticket.requestData);
    return _ticket(
      config,
      ticket.channel,
      ticket.destination,
      ticket.purpose,
      ticket.requestData,
    );
  }

  /// Minta server mencatat permintaan kode untuk [phone], supaya bot mau
  /// membalas "PAMAS" dari nomor itu (satu kode per permintaan).
  Future<void> _openRequest(
    String phone,
    OtpPurpose purpose,
    Map<String, String> requestData,
  ) async {
    final token = requestData['token'];
    final payload = Map<String, String>.from(requestData)..remove('token');
    final res = await _client
        .post(
          Uri.parse('$_baseUrl/otp/request'),
          headers: {
            'content-type': 'application/json',
            if (token != null && token.isNotEmpty)
              'authorization': 'Bearer $token',
          },
          body: jsonEncode({...payload, 'phone': phone, 'purpose': purpose.name}),
        )
        .timeout(_timeout);
    if (res.statusCode == 200) return;
    Object? error;
    try {
      error = (jsonDecode(res.body) as Map<String, dynamic>)['error'];
    } on Object {
      error = null;
    }
    throw OtpRequestException(switch (error) {
      'contact_taken' => 'Nomor WhatsApp sudah terdaftar. Silakan masuk.',
      'user_not_found' => 'Nomor WhatsApp belum terdaftar.',
      'invalid_credentials' => 'Email / nomor WhatsApp atau kata sandi salah.',
      'banned' => 'Akun diblokir. Hubungi admin PAMAS.',
      'rate_limited' => 'Terlalu banyak percobaan. Coba lagi nanti.',
      _ => 'Server OTP tidak bisa dihubungi. Coba lagi beberapa saat lagi.',
    });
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

/// Server menolak membuka permintaan kode; [message] siap ditampilkan.
class OtpRequestException implements Exception {
  OtpRequestException(this.message);

  final String message;

  @override
  String toString() => message;
}

class OtpUnavailableException implements Exception {
  OtpUnavailableException(this.message);

  final String message;

  @override
  String toString() => 'Server OTP tidak tersedia: $message';
}
