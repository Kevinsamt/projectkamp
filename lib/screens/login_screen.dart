import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/otp_verification_page.dart';
import 'package:sambung_app/screens/register_page.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Pastikan pengguna sudah login. Tamu akan dibawa ke [LoginScreen];
/// mengembalikan `true` bila setelahnya sudah masuk sebagai anggota (bukan
/// staff/admin — mereka langsung dialihkan ke panel pengelola).
Future<bool> ensureSignedIn(BuildContext context, {String? reason}) async {
  final store = PortalScope.read(context);
  if (store.currentUser != null) return true;
  await openLoginScreen(context, reason: reason);
  final user = store.currentUser;
  return user != null && !user.canModerate;
}

/// Seperti [ensureSignedIn], tapi juga mensyaratkan akun aktif: pendaftar
/// yang belum diverifikasi dan akun yang dibatasi tidak bisa posting,
/// berkomentar, atau melamar.
Future<bool> ensureCanParticipate(
  BuildContext context, {
  required String reason,
}) async {
  final ok = await ensureSignedIn(context, reason: reason);
  if (!ok || !context.mounted) return false;
  final user = PortalScope.read(context).currentUser!;
  if (user.canParticipate) return true;
  showPortalSnackBar(
    context,
    user.status == AccountStatus.pending
        ? 'Akunmu masih menunggu verifikasi staff PAMAS.'
        : 'Akunmu sedang dibatasi admin. Hubungi admin PAMAS.',
  );
  return false;
}

Future<void> openLoginScreen(BuildContext context, {String? reason}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => LoginScreen(reason: reason),
    ),
  );
}

/// Masuk / daftar anggota PAMAS dengan kode OTP WhatsApp atau Gmail. Kontak
/// yang belum terdaftar diarahkan ke formulir pendaftaran setelah OTP.
/// Dibuka sebagai halaman di atas Beranda dan menutup sendiri setelah masuk.
class LoginScreen extends StatefulWidget {
  const LoginScreen({this.reason, super.key});

  /// Alasan login diminta, mis. "Masuk dulu untuk mengirim lamaran".
  final String? reason;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _addressController = TextEditingController();
  bool _useWhatsApp = false;
  bool _sending = false;
  String? _accountError;

  OtpChannel get _channel =>
      _useWhatsApp ? OtpChannel.whatsapp : OtpChannel.email;

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  /// Ganti Gmail ↔ WhatsApp: kosongkan isian & pesan error kanal sebelumnya.
  void _switchChannel({required bool whatsapp}) {
    if (whatsapp == _useWhatsApp) return;
    _formKey.currentState?.reset();
    _addressController.clear();
    setState(() {
      _useWhatsApp = whatsapp;
      _accountError = null;
    });
  }

  void _completeLogin(PortalStore store, PortalUser user) {
    showPortalSnackBar(
      context,
      user.canModerate
          ? 'Masuk sebagai ${user.role.label}. Selamat bekerja, ${user.name}!'
          : user.status == AccountStatus.pending
          ? 'Pendaftaran berhasil. Akunmu menunggu verifikasi staff.'
          : 'Login berhasil. Selamat datang kembali, ${user.name.split(' ').first}!',
    );
    store.signIn(user);
    final navigator = Navigator.of(context);
    if (user.canModerate) {
      // Staff/admin langsung ke panel, tutup semua halaman publik.
      navigator.popUntil((route) => route.isFirst);
    } else {
      navigator.pop();
    }
  }

  /// Demo: akun Google diwakili akun alumni contoh. Panel admin tetap
  /// mewajibkan OTP WhatsApp/Gmail.
  void _loginWithGoogle() {
    final store = PortalScope.read(context);
    final user = store.findUserByContact(OtpChannel.email, 'andi@example.com');
    if (user != null) _completeLogin(store, user);
  }

  /// Daftar akun baru dari awal (formulir lengkap, OTP di langkah akhir).
  Future<void> _openRegister() async {
    final store = PortalScope.read(context);
    final registered = await Navigator.of(
      context,
    ).push<PortalUser>(MaterialPageRoute(builder: (_) => const RegisterPage()));
    if (registered != null && mounted) _completeLogin(store, registered);
  }

  Future<void> _sendCode() async {
    setState(() => _accountError = null);
    if (!_formKey.currentState!.validate()) return;

    final store = PortalScope.read(context);
    final contact = _addressController.text.trim();
    final existing = store.findUserByContact(_channel, contact);
    if (existing != null && !existing.isActive) {
      setState(() => _accountError = 'Akun diblokir. Hubungi admin PAMAS.');
      return;
    }

    setState(() => _sending = true);
    final destination = _useWhatsApp ? normalizePhone(contact) : contact;
    final ticket = await requestOtpTicket(
      context,
      store.otpService,
      _channel,
      destination,
      // Nomor belum terdaftar → setelah OTP lanjut ke formulir daftar.
      purpose: existing == null ? OtpPurpose.register : OtpPurpose.login,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (ticket == null) return;

    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OtpVerificationPage(
          otpService: store.otpService,
          initialTicket: ticket,
        ),
      ),
    );
    if (verified != true || !mounted) return;
    if (existing != null) {
      _completeLogin(store, existing);
      return;
    }
    // Kontak baru → lengkapi pendaftaran.
    final registered = await Navigator.of(context).push<PortalUser>(
      MaterialPageRoute(
        builder: (_) => RegisterPage(
          verifiedChannel: _channel,
          verifiedContact: destination,
        ),
      ),
    );
    if (registered != null && mounted) _completeLogin(store, registered);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - 52,
              ),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.brand,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.school_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            RichText(
                              text: const TextSpan(
                                style: TextStyle(
                                  fontSize: 18,
                                  letterSpacing: -0.4,
                                  color: AppColors.brand,
                                ),
                                children: [
                                  TextSpan(
                                    text: 'pasukan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  TextSpan(
                                    text: 'alumni',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Text(
                              'CAREER CONNECT',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        if (Navigator.of(context).canPop())
                          IconButton(
                            tooltip: 'Tutup',
                            onPressed: () => Navigator.of(context).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppColors.brand,
                            ),
                          ),
                      ],
                    ),
                    const Spacer(),
                    const SizedBox(height: 28),
                    if (widget.reason != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.brandSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.brandBorder),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.lock_outline_rounded,
                              size: 18,
                              color: AppColors.accent,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.reason!,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.brand,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            color: AppColors.brand,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'PORTAL KARIER ALUMNI',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    RichText(
                      text: TextSpan(
                        style: headingStyle(34),
                        children: const [
                          TextSpan(text: 'Langkah baru,\nmasa depan baru'),
                          TextSpan(
                            text: '.',
                            style: TextStyle(color: AppColors.brand),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Masuk untuk mengakses lowongan dari mitra perusahaan, referral alumni, dan kelas kompetensi.',
                      style: bodyMutedStyle(size: 14),
                    ),
                    const SizedBox(height: 26),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: _loginWithGoogle,
                        icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                        label: const Text('Lanjut dengan Google'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.brand,
                          backgroundColor: AppColors.surface,
                          side: const BorderSide(
                            color: AppColors.border,
                            width: 1.4,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Row(
                        children: [
                          Expanded(child: Divider(color: AppColors.border)),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              'atau pakai kode OTP',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          Expanded(child: Divider(color: AppColors.border)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.tagBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          _LoginMethodTab(
                            label: 'Gmail',
                            selected: !_useWhatsApp,
                            onTap: () => _switchChannel(whatsapp: false),
                          ),
                          _LoginMethodTab(
                            label: 'WhatsApp',
                            selected: _useWhatsApp,
                            onTap: () => _switchChannel(whatsapp: true),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _useWhatsApp ? 'Nomor WhatsApp' : 'Alamat email',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _addressController,
                            keyboardType: _useWhatsApp
                                ? TextInputType.phone
                                : TextInputType.emailAddress,
                            decoration: InputDecoration(
                              hintText: _useWhatsApp
                                  ? '08xxxxxxxxxx'
                                  : 'nama@gmail.com',
                              hintStyle: const TextStyle(
                                color: AppColors.textMuted,
                              ),
                              errorText: _accountError,
                              errorMaxLines: 2,
                              filled: true,
                              fillColor: AppColors.surface,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 15,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                            ),
                            validator: (value) {
                              final input = value?.trim() ?? '';
                              if (_useWhatsApp) {
                                final digits = input.replaceAll(
                                  RegExp(r'\D'),
                                  '',
                                );
                                if (digits.length < 9 || digits.length > 15) {
                                  return 'Masukkan nomor WhatsApp yang valid';
                                }
                              } else if (!RegExp(
                                r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                              ).hasMatch(input)) {
                                return 'Masukkan alamat email yang valid';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: FilledButton(
                        onPressed: _sending ? null : _sendCode,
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
                        child: Text(
                          _sending
                              ? 'Mengirim...'
                              : 'Kirim kode via ${_channel.label}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        key: const Key('open-register'),
                        onPressed: _openRegister,
                        child: const Text.rich(
                          TextSpan(
                            text: 'Belum punya akun? ',
                            style: TextStyle(color: AppColors.textSecondary),
                            children: [
                              TextSpan(
                                text: 'Daftar',
                                style: TextStyle(
                                  color: AppColors.brand,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Center(
                      child: Text(
                        'Demo: andi@example.com · '
                        'nadia.staff@gmail.com (staff) · '
                        'admin.pamas@gmail.com (admin)',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginMethodTab extends StatelessWidget {
  const _LoginMethodTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: SizedBox(
        height: 40,
        child: TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            foregroundColor: selected
                ? AppColors.brand
                : AppColors.textSecondary,
            backgroundColor: selected ? AppColors.surface : Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
            textStyle: TextStyle(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
          child: Text(label),
        ),
      ),
    );
  }
}

/// Pengganti tab yang butuh login (Lamaran, Profil) saat pengguna masih tamu.
class GuestPrompt extends StatelessWidget {
  const GuestPrompt({
    required this.title,
    required this.message,
    required this.icon,
    super.key,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Text(title, style: headingStyle(24)),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Icon(icon, size: 40, color: AppColors.textMuted),
              const SizedBox(height: 12),
              Text('Anda belum masuk', style: headingStyle(17)),
              const SizedBox(height: 6),
              Text(
                message,
                textAlign: TextAlign.center,
                style: bodyMutedStyle(size: 13),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: () => openLoginScreen(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brand,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Masuk / Daftar',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
