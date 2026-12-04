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

/// Masuk / daftar anggota PAMAS menggunakan Email atau nomor WhatsApp + kata
/// sandi, atau verifikasi cepat via kode OTP WhatsApp / Gmail.
class LoginScreen extends StatefulWidget {
  const LoginScreen({this.reason, super.key});

  /// Alasan login diminta, mis. "Masuk dulu untuk mengirim lamaran".
  final String? reason;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _passwordFormKey = GlobalKey<FormState>();
  final _otpFormKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  final _addressController = TextEditingController();

  bool _useOtpMode = false;
  bool _useWhatsApp = false;
  bool _obscurePassword = true;
  bool _submittingPassword = false;
  bool _sendingOtp = false;
  String? _passwordError;
  String? _accountError;

  OtpChannel get _channel =>
      _useWhatsApp ? OtpChannel.whatsapp : OtpChannel.email;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _switchAuthMode({required bool useOtp}) {
    if (useOtp == _useOtpMode) return;
    setState(() {
      _useOtpMode = useOtp;
      _passwordError = null;
      _accountError = null;
    });
  }

  /// Ganti Gmail ↔ WhatsApp pada mode OTP: kosongkan isian & pesan error sebelumnya.
  void _switchChannel({required bool whatsapp}) {
    if (whatsapp == _useWhatsApp) return;
    _otpFormKey.currentState?.reset();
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

  /// Daftar akun baru dari awal (formulir lengkap, OTP di langkah akhir).
  Future<void> _openRegister() async {
    final store = PortalScope.read(context);
    final registered = await Navigator.of(
      context,
    ).push<PortalUser>(MaterialPageRoute(builder: (_) => const RegisterPage()));
    if (registered != null && mounted) _completeLogin(store, registered);
  }

  Future<void> _submitPasswordLogin() async {
    setState(() => _passwordError = null);
    if (!_passwordFormKey.currentState!.validate()) return;
    final store = PortalScope.read(context);
    setState(() => _submittingPassword = true);
    final result = await store.signInWithPassword(
      identifier: _identifierController.text,
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _submittingPassword = false);
    if (result.user != null) {
      _completeLogin(store, result.user!);
      return;
    }
    setState(
      () => _passwordError =
          result.error ?? 'Email / nomor WhatsApp atau kata sandi salah.',
    );
  }

  Future<void> _sendCode() async {
    setState(() => _accountError = null);
    if (!_otpFormKey.currentState!.validate()) return;

    final store = PortalScope.read(context);
    final contact = _addressController.text.trim();
    final existing = store.findUserByContact(_channel, contact);
    if (existing != null && !existing.isActive) {
      setState(() => _accountError = 'Akun diblokir. Hubungi admin PAMAS.');
      return;
    }

    setState(() => _sendingOtp = true);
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
    setState(() => _sendingOtp = false);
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
    if (store.userApi != null) {
      final serverUser = await store.signInWithServer(
        channel: _channel,
        contact: destination,
      );
      if (!mounted) return;
      if (serverUser != null) {
        _completeLogin(store, serverUser);
        return;
      }
    } else if (existing != null) {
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

  InputDecoration _inputDecoration({
    required String hint,
    IconData? prefixIcon,
    Widget? suffixIcon,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AppColors.textMuted),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 20, color: AppColors.textSecondary),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: AppColors.background,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  bool _isValidIdentifier(String input) {
    final trimmed = input.trim();
    if (trimmed.contains('@')) {
      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed);
    }
    final digits = trimmed.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 9 && digits.length <= 15;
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
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(context),
                      const SizedBox(height: 28),
                      if (widget.reason != null) ...[
                        _buildReasonBanner(widget.reason!),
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
                          style: headingStyle(32),
                          children: const [
                            TextSpan(text: 'Masuk ke\nportal PAMAS'),
                            TextSpan(
                              text: '.',
                              style: TextStyle(color: AppColors.brand),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Gunakan email atau nomor WhatsApp beserta kata sandi, '
                        'atau masuk lewat kode verifikasi OTP.',
                        style: bodyMutedStyle(size: 13.5),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: AppColors.tagBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                children: [
                                  _LoginMethodTab(
                                    key: const Key('login-mode-password'),
                                    label: 'Kata Sandi',
                                    selected: !_useOtpMode,
                                    onTap: () => _switchAuthMode(useOtp: false),
                                  ),
                                  _LoginMethodTab(
                                    key: const Key('login-mode-otp'),
                                    label: 'Kode OTP',
                                    selected: _useOtpMode,
                                    onTap: () => _switchAuthMode(useOtp: true),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (!_useOtpMode)
                              _buildPasswordForm()
                            else
                              _buildOtpForm(),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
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
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Column(
                          children: [
                            Text(
                              'Akun uji (sandi: pamas123)',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'andi@example.com · nadia.staff@gmail.com (staff) · '
                              'admin.pamas@gmail.com (admin)',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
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
                    style: TextStyle(fontWeight: FontWeight.w800),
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
            icon: const Icon(Icons.close_rounded, color: AppColors.brand),
          ),
      ],
    );
  }

  Widget _buildReasonBanner(String reason) {
    return Container(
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
              reason,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.brand,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordForm() {
    return Form(
      key: _passwordFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Email atau nomor WhatsApp',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            key: const Key('login-identifier'),
            controller: _identifierController,
            keyboardType: TextInputType.emailAddress,
            decoration: _inputDecoration(
              hint: 'nama@gmail.com atau 08xxxxxxxxxx',
              prefixIcon: Icons.person_outline_rounded,
            ),
            validator: (value) {
              if (!_isValidIdentifier(value ?? '')) {
                return 'Masukkan email atau nomor WhatsApp yang valid';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          const Text(
            'Kata sandi',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          TextFormField(
            key: const Key('login-password'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: _inputDecoration(
              hint: 'Masukkan kata sandi',
              prefixIcon: Icons.lock_outline_rounded,
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Lihat sandi' : 'Sembunyikan sandi',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            validator: (value) =>
                (value ?? '').isEmpty ? 'Kata sandi wajib diisi' : null,
            onFieldSubmitted: (_) {
              if (!_submittingPassword) _submitPasswordLogin();
            },
          ),
          if (_passwordError != null) ...[
            const SizedBox(height: 10),
            Text(
              _passwordError!,
              style: const TextStyle(
                color: AppColors.danger,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              key: const Key('login-submit'),
              onPressed: _submittingPassword ? null : _submitPasswordLogin,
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
              child: Text(_submittingPassword ? 'Memeriksa...' : 'Masuk'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpForm() {
    return Form(
      key: _otpFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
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
            key: const Key('login-otp-contact'),
            controller: _addressController,
            keyboardType: _useWhatsApp
                ? TextInputType.phone
                : TextInputType.emailAddress,
            decoration: _inputDecoration(
              hint: _useWhatsApp ? '08xxxxxxxxxx' : 'nama@gmail.com',
              prefixIcon: _useWhatsApp
                  ? Icons.chat_bubble_outline_rounded
                  : Icons.mail_outline_rounded,
            ).copyWith(errorText: _accountError, errorMaxLines: 2),
            validator: (value) {
              final input = value?.trim() ?? '';
              if (_useWhatsApp) {
                final digits = input.replaceAll(RegExp(r'\D'), '');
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
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: _sendingOtp ? null : _sendCode,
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
                _sendingOtp
                    ? 'Mengirim...'
                    : 'Kirim kode via ${_channel.label}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginMethodTab extends StatelessWidget {
  const _LoginMethodTab({
    required this.label,
    required this.selected,
    required this.onTap,
    super.key,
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
