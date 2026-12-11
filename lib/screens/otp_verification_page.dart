import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/services/whatsapp_bot_otp_service.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:url_launcher/url_launcher.dart';

/// Minta tiket OTP; bila server OTP tidak bisa dihubungi, tampilkan pesan
/// dan kembalikan `null`.
Future<OtpTicket?> requestOtpTicket(
  BuildContext context,
  OtpService service,
  OtpChannel channel,
  String destination, {
  OtpPurpose purpose = OtpPurpose.login,
  Map<String, String> requestData = const {},
}) async {
  try {
    return await service.sendCode(
      channel,
      destination,
      purpose: purpose,
      requestData: requestData,
    );
  } on OtpRequestException catch (e) {
    if (context.mounted) showPortalSnackBar(context, e.message);
    return null;
  } on Object {
    if (context.mounted) {
      showPortalSnackBar(
        context,
        'Server OTP tidak bisa dihubungi. Coba lagi beberapa saat lagi.',
      );
    }
    return null;
  }
}

/// Layar input 6 digit kode OTP yang dikirim lewat WhatsApp atau Gmail.
/// Mengembalikan `true` lewat [Navigator.pop] bila verifikasi berhasil.
class OtpVerificationPage extends StatefulWidget {
  const OtpVerificationPage({
    required this.otpService,
    required this.initialTicket,
    super.key,
  });

  final OtpService otpService;
  final OtpTicket initialTicket;

  @override
  State<OtpVerificationPage> createState() => _OtpVerificationPageState();
}

class _OtpVerificationPageState extends State<OtpVerificationPage> {
  final _codeController = TextEditingController();
  late OtpTicket _ticket;
  Timer? _timer;
  String? _error;
  bool _verifying = false;

  /// Lewat bot, kode baru diminta dengan mengirim ulang kata kunci. Server
  /// hanya memberi 1 kode / 30 detik, jadi tombolnya ikut dijeda.
  int _botResendLeft = 0;
  static const _botResendCooldownSeconds = 30;

  @override
  void initState() {
    super.initState();
    _ticket = widget.initialTicket;
    _startCountdown();
  }

  /// Hitung mundur tombol "kirim ulang"; berhenti sendiri saat mencapai 0.
  void _startCountdown() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_botResendLeft > 0) _botResendLeft--;
      if (_resendSeconds == 0) timer.cancel();
      setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  int get _resendSeconds {
    if (_ticket.viaWhatsAppBot) return _botResendLeft;
    final left = _ticket.resendAvailableAt.difference(DateTime.now());
    return left.isNegative ? 0 : left.inSeconds + 1;
  }

  /// Masa berlaku kode dalam menit (dari tiket awal).
  late final int _validMinutes = widget.initialTicket.expiresAt
      .difference(widget.initialTicket.resendAvailableAt)
      .inMinutes;

  String get _maskedDestination {
    final d = _ticket.destination;
    if (_ticket.channel == OtpChannel.email) {
      final at = d.indexOf('@');
      if (at <= 2) return d;
      return '${d.substring(0, 2)}${'•' * (at - 2)}${d.substring(at)}';
    }
    if (d.length <= 6) return d;
    return '${d.substring(0, 4)}${'•' * (d.length - 7)}${d.substring(d.length - 3)}';
  }

  Future<void> _verify() async {
    final code = _codeController.text.trim();
    if (code.length != OtpService.codeLength) {
      setState(() => _error = 'Masukkan ${OtpService.codeLength} digit kode');
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    final result = await widget.otpService.verifyCode(_ticket, code);
    if (!mounted) return;
    setState(() => _verifying = false);
    switch (result) {
      case OtpVerifyResult.success:
        Navigator.of(context).pop(true);
      case OtpVerifyResult.invalid:
        setState(() => _error = 'Kode salah. Periksa kembali pesan Anda.');
      case OtpVerifyResult.expired:
        setState(
          () => _error = _ticket.viaWhatsAppBot
              ? 'Kode tidak berlaku atau kedaluwarsa. Tekan "Kirim ulang '
                    'kode" lalu masukkan kode terbaru dari bot.'
              : 'Kode kedaluwarsa. Silakan kirim ulang kode.',
        );
      case OtpVerifyResult.tooManyAttempts:
        setState(
          () => _error = 'Terlalu banyak percobaan. Silakan kirim ulang kode.',
        );
      case OtpVerifyResult.unavailable:
        setState(
          () => _error = 'Server OTP tidak bisa dihubungi. Periksa koneksi.',
        );
    }
  }

  /// Buka WhatsApp dengan pesan kata kunci sudah terisi untuk nomor bot.
  Future<void> _openWhatsApp() async {
    setState(() => _botResendLeft = _botResendCooldownSeconds);
    _startCountdown();
    final uri = Uri.https('wa.me', '/${_ticket.botNumber}', {
      'text': _ticket.botKeyword ?? 'PAMAS',
    });
    bool ok;
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      ok = false;
    }
    if (!ok && mounted) {
      showPortalSnackBar(
        context,
        'Tidak bisa membuka WhatsApp. Kirim "${_ticket.botKeyword}" ke '
        '+${_ticket.botNumber} secara manual.',
      );
    }
  }

  Future<void> _resend() async {
    if (_ticket.viaWhatsAppBot) {
      // Satu permintaan = satu kode: buka permintaan baru di server dulu,
      // baru PAMAS berikutnya dibalas kode baru.
      OtpTicket ticket;
      try {
        ticket = await widget.otpService.resendCode(_ticket);
      } on OtpRequestException catch (e) {
        if (mounted) showPortalSnackBar(context, e.message);
        return;
      } on Object {
        if (mounted) {
          showPortalSnackBar(
            context,
            'Server OTP tidak bisa dihubungi. Coba lagi beberapa saat lagi.',
          );
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _ticket = ticket;
        _error = null;
        _codeController.clear();
      });
      return _openWhatsApp();
    }
    final ticket = await widget.otpService.resendCode(_ticket);
    if (!mounted) return;
    setState(() {
      _ticket = ticket;
      _error = null;
      _codeController.clear();
    });
    _startCountdown();
    showPortalSnackBar(
      context,
      'Kode baru dikirim lewat ${_ticket.channel.label}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWhatsApp = _ticket.channel == OtpChannel.whatsapp;
    final resendSeconds = _resendSeconds;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        title: Text('Verifikasi OTP', style: headingStyle(18)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isWhatsApp
                        ? AppColors.emeraldSoft
                        : AppColors.blueSoft,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Icon(
                    isWhatsApp ? Icons.chat_rounded : Icons.mail_rounded,
                    color: isWhatsApp ? AppColors.emerald : AppColors.blue,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandSoft,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.brandBorder),
                    ),
                    child: Row(
                      children: [
                        const MascotSprite(
                          action: MascotAction.pleaseWait,
                          size: 44,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _verifying
                                ? 'Memeriksa kode...'
                                : 'Menunggu kode OTP...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brand,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Masukkan kode verifikasi', style: headingStyle(24)),
          const SizedBox(height: 8),
          if (_ticket.viaWhatsAppBot) ...[
            Text(
              'Kirim pesan "${_ticket.botKeyword}" ke WhatsApp PAMAS '
              '(+${_ticket.botNumber}) dari nomor $_maskedDestination. '
              'Bot akan membalas kode ${OtpService.codeLength} digit yang '
              'berlaku $_validMinutes menit.',
              style: bodyMutedStyle(size: 14),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                key: const Key('otp-open-whatsapp'),
                onPressed: _openWhatsApp,
                icon: const Icon(Icons.chat_rounded, color: AppColors.emerald),
                label: Text('Buka WhatsApp & kirim ${_ticket.botKeyword}'),
              ),
            ),
          ] else
            Text(
              'Kode ${OtpService.codeLength} digit telah dikirim lewat '
              '${_ticket.channel.label} ke $_maskedDestination. '
              'Kode berlaku ${OtpService.validity.inMinutes} menit.',
              style: bodyMutedStyle(size: 14),
            ),
          const SizedBox(height: 22),
          TextField(
            key: const Key('otp-input'),
            controller: _codeController,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: OtpService.codeLength,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (value) {
              if (_error != null) setState(() => _error = null);
              if (value.length == OtpService.codeLength) _verify();
            },
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: 12,
              color: AppColors.brand,
            ),
            decoration: InputDecoration(
              counterText: '',
              hintText: '••••••',
              hintStyle: const TextStyle(
                color: AppColors.textMuted,
                letterSpacing: 12,
              ),
              errorText: _error,
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          if (_ticket.debugCode != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.amberSoft,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.science_outlined,
                    size: 18,
                    color: AppColors.amber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mode demo (belum terhubung gateway '
                      '${_ticket.channel.label}): kode Anda '
                      '${_ticket.debugCode}',
                      key: const Key('otp-demo-code'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: FilledButton(
              onPressed: _verifying ? null : _verify,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                textStyle: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(_verifying ? 'Memverifikasi...' : 'Verifikasi'),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Column(
              children: [
                if (_ticket.viaWhatsAppBot)
                  Text(
                    'Belum dapat kode atau sudah kedaluwarsa?',
                    style: bodyMutedStyle(size: 13),
                  ),
                TextButton.icon(
                  key: const Key('otp-resend'),
                  onPressed: resendSeconds > 0 ? null : _resend,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(
                    resendSeconds > 0
                        ? 'Kirim ulang kode dalam ${resendSeconds}s'
                        : 'Kirim ulang kode',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
