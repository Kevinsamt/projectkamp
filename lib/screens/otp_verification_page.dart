import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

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
    final left = _ticket.resendAvailableAt.difference(DateTime.now());
    return left.isNegative ? 0 : left.inSeconds + 1;
  }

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
        setState(() => _error = 'Kode kedaluwarsa. Silakan kirim ulang kode.');
      case OtpVerifyResult.tooManyAttempts:
        setState(
          () => _error = 'Terlalu banyak percobaan. Silakan kirim ulang kode.',
        );
    }
  }

  Future<void> _resend() async {
    final ticket = await widget.otpService.sendCode(
      _ticket.channel,
      _ticket.destination,
    );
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
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isWhatsApp ? AppColors.emeraldSoft : AppColors.blueSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                isWhatsApp ? Icons.chat_rounded : Icons.mail_rounded,
                color: isWhatsApp ? AppColors.emerald : AppColors.blue,
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text('Masukkan kode verifikasi', style: headingStyle(24)),
          const SizedBox(height: 8),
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
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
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
                borderRadius: BorderRadius.circular(12),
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
                  borderRadius: BorderRadius.circular(14),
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
            child: TextButton(
              onPressed: resendSeconds > 0 ? null : _resend,
              child: Text(
                resendSeconds > 0
                    ? 'Kirim ulang kode dalam ${resendSeconds}s'
                    : 'Kirim ulang kode',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
