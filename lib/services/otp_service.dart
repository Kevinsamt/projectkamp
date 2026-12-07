import 'dart:math';

/// Kanal pengiriman kode OTP.
enum OtpChannel { whatsapp, email }

extension OtpChannelLabel on OtpChannel {
  String get label => switch (this) {
    OtpChannel.whatsapp => 'WhatsApp',
    OtpChannel.email => 'Gmail',
  };
}

/// Tujuan kode. Bot WhatsApp memakai satu kata kunci (PAMAS) untuk semua,
/// tapi hanya membalas kode bila server sudah mencatat permintaan untuk
/// nomor itu: [login] dibuka server saat kata sandi benar, sisanya dibuka
/// aplikasi lewat `/api/otp/request` sebelum halaman kode tampil. Satu
/// permintaan hanya memberi satu kode; kode baru lewat
/// [OtpService.resendCode] ("Kirim ulang kode").
enum OtpPurpose { login, register, reset, contact, delete }

enum OtpVerifyResult {
  success,
  invalid,
  expired,
  tooManyAttempts,

  /// Server OTP tidak bisa dihubungi.
  unavailable,
}

/// Tiket OTP yang sudah dikirim ke tujuan tertentu.
class OtpTicket {
  OtpTicket({
    required this.channel,
    required this.destination,
    required this.expiresAt,
    required this.resendAvailableAt,
    this.debugCode,
    this.botNumber,
    this.botKeyword,
    this.purpose = OtpPurpose.login,
    this.requestData = const {},
  });

  final OtpChannel channel;
  final String destination;
  final DateTime expiresAt;
  final DateTime resendAvailableAt;

  /// Hanya diisi oleh [MockOtpService] untuk mode demo. Implementasi produksi
  /// TIDAK boleh mengembalikan kode ke klien.
  final String? debugCode;

  /// Diisi untuk OTP lewat bot WhatsApp: pengguna mengirim [botKeyword] ke
  /// [botNumber], lalu bot membalas dengan kode.
  final String? botNumber;
  final String? botKeyword;

  /// Tujuan kode & data tambahan untuk membuka permintaan lagi saat kirim
  /// ulang (login: email/WA + kata sandi).
  final OtpPurpose purpose;
  final Map<String, String> requestData;

  bool get viaWhatsAppBot => botNumber != null;
}

/// Kontrak pengiriman & verifikasi OTP via WhatsApp atau Gmail.
///
/// Implementasi produksi wajib berjalan di backend: aplikasi hanya meminta
/// server mengirim kode (mis. lewat WhatsApp Business Cloud API / Fonnte untuk
/// WhatsApp, dan SMTP Gmail / Gmail API untuk email), lalu mengirim kode yang
/// diketik pengguna untuk diverifikasi di server.
abstract class OtpService {
  static const codeLength = 6;
  static const validity = Duration(minutes: 5);
  static const resendCooldown = Duration(seconds: 60);
  static const maxAttempts = 5;

  /// [requestData] = data untuk membuka ulang permintaan kode saat kirim
  /// ulang; untuk [OtpPurpose.login] berisi `contact` & `password`.
  Future<OtpTicket> sendCode(
    OtpChannel channel,
    String destination, {
    OtpPurpose purpose = OtpPurpose.login,
    Map<String, String> requestData = const {},
  });

  /// "Kirim ulang kode": buka permintaan baru untuk tiket yang sama.
  Future<OtpTicket> resendCode(OtpTicket ticket);

  Future<OtpVerifyResult> verifyCode(OtpTicket ticket, String code);
}

/// OTP tiruan untuk prototipe tanpa backend. Kode dibuat di perangkat dan
/// ditampilkan sebagai "kode demo" di layar verifikasi.
class MockOtpService implements OtpService {
  MockOtpService({Random? random, DateTime Function()? clock})
    : _random = random ?? Random.secure(),
      _clock = clock ?? DateTime.now;

  final Random _random;
  final DateTime Function() _clock;
  final Map<OtpTicket, _Pending> _pending = {};

  @override
  Future<OtpTicket> sendCode(
    OtpChannel channel,
    String destination, {
    OtpPurpose purpose = OtpPurpose.login,
    Map<String, String> requestData = const {},
  }) async {
    final now = _clock();
    final code = List.generate(
      OtpService.codeLength,
      (_) => _random.nextInt(10),
    ).join();
    final ticket = OtpTicket(
      channel: channel,
      destination: destination,
      expiresAt: now.add(OtpService.validity),
      resendAvailableAt: now.add(OtpService.resendCooldown),
      debugCode: code,
      purpose: purpose,
      requestData: requestData,
    );
    _pending.removeWhere((t, _) => t.destination == destination);
    _pending[ticket] = _Pending(code);
    return ticket;
  }

  @override
  Future<OtpTicket> resendCode(OtpTicket ticket) => sendCode(
    ticket.channel,
    ticket.destination,
    purpose: ticket.purpose,
    requestData: ticket.requestData,
  );

  @override
  Future<OtpVerifyResult> verifyCode(OtpTicket ticket, String code) async {
    final pending = _pending[ticket];
    if (pending == null) return OtpVerifyResult.expired;
    if (_clock().isAfter(ticket.expiresAt)) {
      _pending.remove(ticket);
      return OtpVerifyResult.expired;
    }
    if (pending.attempts >= OtpService.maxAttempts) {
      _pending.remove(ticket);
      return OtpVerifyResult.tooManyAttempts;
    }
    pending.attempts++;
    if (code.trim() != pending.code) return OtpVerifyResult.invalid;
    _pending.remove(ticket);
    return OtpVerifyResult.success;
  }
}

class _Pending {
  _Pending(this.code);

  final String code;
  int attempts = 0;
}
