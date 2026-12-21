import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/otp_verification_page.dart';
import 'package:sambung_app/screens/register_page.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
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

/// Satu pintu masuk anggota PAMAS: email atau nomor WhatsApp + kata sandi,
/// lalu verifikasi kode OTP yang dikirim ke nomor WhatsApp akun.
class LoginScreen extends StatefulWidget {
  const LoginScreen({this.reason, super.key});

  /// Alasan login diminta, mis. "Masuk dulu untuk mengirim lamaran".
  final String? reason;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _passwordFormKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _submittingPassword = false;
  String? _passwordError;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _completeLogin(
    PortalStore store,
    PortalUser user, {
    bool registered = false,
  }) {
    showPortalSnackBar(
      context,
      user.canModerate
          ? 'Masuk sebagai ${user.role.label}. Selamat bekerja, ${user.name}!'
          : registered
          ? 'Pendaftaran berhasil. Tunggu verifikasi dari staff PAMAS.'
          : user.status == AccountStatus.pending
          ? 'Akunmu masih menunggu verifikasi staff PAMAS.'
          : user.status == AccountStatus.rejected
          ? 'Pendaftaranmu perlu diperbaiki. Lihat catatan staff.'
          : 'Login berhasil. Selamat datang kembali, ${user.name.split(' ').first}!',
    );
    store.signIn(user);
    final navigator = Navigator.of(context);
    if (user.canModerate) {
      // Staff/admin langsung ke panel, tutup semua halaman publik.
      navigator.popUntil((route) => route.isFirst);
    } else if (navigator.canPop()) {
      // Di HP, layar login adalah halaman akar: tidak di-pop, aplikasi
      // otomatis berganti ke portal begitu sesi terisi.
      navigator.pop();
    }
  }

  /// Daftar akun baru dari awal (formulir lengkap, OTP di langkah akhir).
  Future<void> _openRegister() async {
    final store = PortalScope.read(context);
    final registered = await Navigator.of(
      context,
    ).push<PortalUser>(MaterialPageRoute(builder: (_) => const RegisterPage()));
    if (registered != null && mounted) {
      _completeLogin(store, registered, registered: true);
    }
  }

  Future<void> _openResetPassword() async {
    final raw = _identifierController.text.trim();
    final updatedPhone = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            ResetPasswordPage(initialPhone: raw.contains('@') ? '' : raw),
      ),
    );
    if (updatedPhone != null && updatedPhone.isNotEmpty && mounted) {
      _identifierController.text = updatedPhone;
      _passwordController.clear();
      setState(() => _passwordError = null);
    }
  }

  /// Langkah 1: periksa kata sandi. Langkah 2: verifikasi OTP ke nomor
  /// WhatsApp akun, lalu masuk.
  Future<void> _submitPasswordLogin() async {
    setState(() => _passwordError = null);
    if (!_passwordFormKey.currentState!.validate()) return;
    final store = PortalScope.read(context);
    setState(() => _submittingPassword = true);
    var result = await store.signInWithPassword(
      identifier: _identifierController.text,
      password: _passwordController.text,
    );
    if (!mounted) return;

    final otpPhone = result.otpPhone;
    if (otpPhone != null) {
      final ticket = await requestOtpTicket(
        context,
        store.otpService,
        OtpChannel.whatsapp,
        otpPhone,
        // Untuk "Kirim ulang kode": server membuka permintaan baru hanya
        // bila kata sandi masih benar.
        requestData: {
          'contact': _identifierController.text.trim(),
          'password': _passwordController.text,
        },
      );
      if (!mounted) return;
      if (ticket == null) {
        setState(() => _submittingPassword = false);
        return;
      }
      final verified = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => OtpVerificationPage(
            otpService: store.otpService,
            initialTicket: ticket,
          ),
        ),
      );
      if (!mounted) return;
      if (verified != true) {
        setState(() => _submittingPassword = false);
        return;
      }
      result = await store.signInWithPassword(
        identifier: _identifierController.text,
        password: _passwordController.text,
        otpVerified: true,
      );
      if (!mounted) return;
    }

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

  InputDecoration _inputDecoration({
    required String hint,
    IconData? prefixIcon,
    Widget? suffixIcon,
  }) {
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 500 || size.height < 750;
    final radius = BorderRadius.circular(12);
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: const Color(0xFF94949B),
        fontSize: compact ? 13.5 : 15,
      ),
      prefixIcon: prefixIcon == null
          ? null
          : Icon(
              prefixIcon,
              size: compact ? 20 : 21,
              color: const Color(0xFF4B5563),
            ),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFFF4F4F6),
      contentPadding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 16,
        vertical: compact ? 14 : 15,
      ),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: Color(0xFFE4E4E7)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: Color(0xFFE4E4E7)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: Color(0xFF960920), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
      ),
    );
  }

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
    final viewport = MediaQuery.sizeOf(context);
    final isDesktop = viewport.width >= 900;
    if (isDesktop) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 5, child: _buildDesktopBrandPanel(context)),
            Expanded(flex: 6, child: _buildDesktopFormPanel(context)),
          ],
        ),
      );
    }

    final isCompact = viewport.width < 500 || viewport.height < 750;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              isCompact ? 20 : 32,
              isCompact ? 12 : 24,
              isCompact ? 20 : 32,
              isCompact ? 16 : 28,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight - (isCompact ? 28 : 52),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: _buildMobileLayout(context, isCompact),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopBrandPanel(BuildContext context) {
    final store = PortalScope.of(context);
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.brandDark,
        border: Border(
          top: BorderSide(color: AppColors.brand, width: 4),
          right: BorderSide(color: Color(0xFF5E000C)),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(44, 34, 44, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PamasBrandMark(onDark: true, emblemSize: 52),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 168,
                height: 168,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Transform.translate(
                  offset: const Offset(0, -10),
                  child: Center(
                    child: MascotSprite(
                      action: _submittingPassword
                          ? MascotAction.pleaseWait
                          : MascotAction.selamatDatang,
                      size: 166,
                      cycleDuration: const Duration(milliseconds: 1750),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: const PamasLogoEmblem(size: 64, onDark: true),
              ),
            ],
          ),
          const SizedBox(height: 30),
          Text(
            'Portal resmi alumni\ndan mahasiswa PAMAS.',
            style: headingStyle(36, color: Colors.white),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: const Text(
              'Akses lowongan resmi dari perusahaan mitra, kabar terbaru sesama '
              'anggota, dan pelatihan karier dalam satu pintu terverifikasi.',
              style: TextStyle(
                fontSize: 15,
                height: 1.55,
                color: Color(0xFFFFD8DE),
              ),
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.only(top: 18),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
              ),
            ),
            child: Wrap(
              spacing: 28,
              runSpacing: 12,
              children: [
                _BrandStat('${store.publicJobCount}', 'Lowongan aktif'),
                _BrandStat('${store.publicPostCount}', 'Kabar Pasukan'),
                const _BrandStat('OTP WA', 'Verifikasi 2 langkah'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopFormPanel(BuildContext context) {
    final canPop = Navigator.of(context).canPop();
    return SafeArea(
      child: Stack(
        children: [
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.reason != null) ...[
                      _buildReasonBanner(widget.reason!),
                      const SizedBox(height: 16),
                    ],
                    Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x0A0F172A),
                            blurRadius: 20,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Masuk Anggota',
                            style: headingStyle(24, color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Masukkan email atau nomor WhatsApp dan kata sandi akun PAMAS.',
                            style: bodyMutedStyle(size: 13.5),
                          ),
                          const SizedBox(height: 24),
                          _buildPasswordForm(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildRegisterLink(),
                  ],
                ),
              ),
            ),
          ),
          if (canPop)
            Positioned(
              top: 16,
              right: 20,
              child: _CloseButton(onTap: () => Navigator.of(context).pop()),
            ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout(BuildContext context, bool isCompact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(context),
        SizedBox(height: isCompact ? 14 : 26),
        if (widget.reason != null) ...[
          _buildReasonBanner(widget.reason!),
          const SizedBox(height: 14),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      style: headingStyle(
                        isCompact ? 28 : 34,
                        color: AppColors.textPrimary,
                      ),
                      children: const [
                        TextSpan(text: 'Masuk ke\nportal PAMAS'),
                        TextSpan(
                          text: '.',
                          style: TextStyle(color: AppColors.brand),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Email/WhatsApp, kata sandi, lalu OTP WhatsApp.',
                    style: bodyMutedStyle(size: isCompact ? 12.5 : 14),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              width: isCompact ? 80 : 96,
              height: isCompact ? 80 : 96,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: Transform.translate(
                offset: Offset(0, isCompact ? -5 : -6),
                child: Center(
                  child: MascotSprite(
                    action: _submittingPassword
                        ? MascotAction.pleaseWait
                        : MascotAction.selamatDatang,
                    size: isCompact ? 78 : 94,
                    cycleDuration: const Duration(milliseconds: 1650),
                  ),
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: isCompact ? 14 : 22),
        Container(
          padding: EdgeInsets.fromLTRB(
            isCompact ? 18 : 24,
            isCompact ? 18 : 24,
            isCompact ? 18 : 24,
            isCompact ? 14 : 22,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: _buildPasswordForm(),
        ),
        const SizedBox(height: 10),
        _buildRegisterLink(),
      ],
    );
  }

  Widget _buildRegisterLink() {
    return Center(
      child: TextButton(
        key: const Key('open-register'),
        onPressed: _openRegister,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          foregroundColor: AppColors.textSecondary,
        ),
        child: const Text.rich(
          TextSpan(
            text: 'Belum punya akun? ',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 14.5),
            children: [
              TextSpan(
                text: 'Daftar',
                style: TextStyle(
                  color: AppColors.brand,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: PamasBrandMark()),
        const SizedBox(width: 8),
        if (Navigator.of(context).canPop())
          _CloseButton(onTap: () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _buildReasonBanner(String reason) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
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
    final size = MediaQuery.sizeOf(context);
    final compact = size.width < 500 || size.height < 750;
    return Form(
      key: _passwordFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Email atau nomor WhatsApp',
            style: TextStyle(
              fontSize: compact ? 14 : 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF424242),
            ),
          ),
          SizedBox(height: compact ? 6 : 8),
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
          SizedBox(height: compact ? 15 : 20),
          Text(
            'Kata sandi',
            style: TextStyle(
              fontSize: compact ? 14 : 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF424242),
            ),
          ),
          SizedBox(height: compact ? 6 : 8),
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
                  size: compact ? 20 : 22,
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
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: const Key('login-forgot-password'),
              onPressed: _openResetPassword,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: AppColors.brand,
              ),
              child: Text(
                'Lupa password?',
                style: TextStyle(
                  fontSize: compact ? 13 : 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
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
          SizedBox(height: compact ? 14 : 18),
          SizedBox(
            width: double.infinity,
            height: compact ? 50 : 56,
            child: FilledButton(
              key: const Key('login-submit'),
              onPressed: _submittingPassword ? null : _submitPasswordLogin,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF960920),
                foregroundColor: Colors.white,
                elevation: 2,
                shadowColor: const Color(0x55960920),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                textStyle: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: Text(_submittingPassword ? 'Memproses...' : 'Masuk'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border),
      ),
      child: IconButton(
        tooltip: 'Tutup',
        onPressed: onTap,
        icon: const Icon(
          Icons.close_rounded,
          color: AppColors.textPrimary,
          size: 20,
        ),
      ),
    );
  }
}

class _BrandStat extends StatelessWidget {
  const _BrandStat(this.value, this.label);

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFFFFD8DE),
          ),
        ),
      ],
    );
  }
}

/// Atur ulang kata sandi memakai verifikasi OTP WhatsApp ("PAMAS").
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({this.initialPhone = '', super.key});

  final String initialPhone;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _formKey = GlobalKey<FormState>();
  late final _phoneController = TextEditingController(
    text: widget.initialPhone,
  );
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _otpVerified = false;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _verifyOtpFirst() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    final store = PortalScope.read(context);
    final phone = normalizePhone(_phoneController.text.trim());
    setState(() => _submitting = true);

    final ticket = await requestOtpTicket(
      context,
      store.otpService,
      OtpChannel.whatsapp,
      phone,
      purpose: OtpPurpose.reset,
    );
    if (!mounted) return;
    if (ticket == null) {
      setState(() => _submitting = false);
      return;
    }

    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OtpVerificationPage(
          otpService: store.otpService,
          initialTicket: ticket,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (verified == true) _otpVerified = true;
    });
  }

  Future<void> _submitNewPassword() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    final store = PortalScope.read(context);
    final phone = normalizePhone(_phoneController.text.trim());
    setState(() => _submitting = true);

    final result = await store.resetPasswordWithOtp(
      phone: phone,
      newPassword: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!result.ok) {
      setState(() {
        _error = result.error ?? 'Gagal menyetel ulang sandi.';
        if (_error!.contains('OTP')) _otpVerified = false;
      });
      return;
    }
    showPortalSnackBar(
      context,
      'Kata sandi berhasil diperbarui. Silakan masuk.',
    );
    Navigator.of(context).pop(phone);
  }

  InputDecoration _decoration(
    String label, {
    String? hint,
    Widget? suffixIcon,
  }) => InputDecoration(
    labelText: label,
    hintText: hint,
    suffixIcon: suffixIcon,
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
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Reset Kata Sandi', style: headingStyle(18)),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              children: [
                Text(
                  _otpVerified
                      ? 'Nomor WhatsApp sudah terverifikasi. Sekarang buat kata sandi baru untuk akunmu.'
                      : 'Masukkan nomor WhatsApp yang terdaftar di akunmu, lalu '
                            'verifikasi OTP dengan mengirim "PAMAS" ke bot.',
                  style: bodyMutedStyle(size: 13.5),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  key: const Key('reset-phone'),
                  controller: _phoneController,
                  enabled: !_otpVerified,
                  keyboardType: TextInputType.phone,
                  decoration: _decoration(
                    'Nomor WhatsApp terdaftar *',
                    hint: '08xxxxxxxxxx',
                  ),
                  validator: (v) {
                    final digits = normalizePhone((v ?? '').trim());
                    return digits.length < 10 || digits.length > 15
                        ? 'Masukkan nomor WhatsApp yang valid'
                        : null;
                  },
                ),
                if (_otpVerified) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_rounded,
                        size: 17,
                        color: AppColors.emerald,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Nomor terverifikasi via OTP WhatsApp',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.emerald,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('reset-password'),
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    decoration: _decoration(
                      'Kata sandi baru *',
                      hint: 'Minimal 8 karakter',
                      suffixIcon: IconButton(
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (v) => (v ?? '').length < 8
                        ? 'Kata sandi minimal 8 karakter'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('reset-confirm-password'),
                    controller: _confirmController,
                    obscureText: _obscurePassword,
                    decoration: _decoration('Ulangi kata sandi baru *'),
                    validator: (v) => v != _passwordController.text
                        ? 'Konfirmasi kata sandi tidak sama'
                        : null,
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    key: Key(
                      _otpVerified ? 'reset-submit' : 'reset-verify-otp',
                    ),
                    onPressed: _submitting
                        ? null
                        : (_otpVerified ? _submitNewPassword : _verifyOtpFirst),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.brand,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                    ),
                    child: Text(
                      _submitting
                          ? 'Memproses...'
                          : (_otpVerified
                                ? 'Simpan Kata Sandi'
                                : 'Verifikasi OTP WhatsApp'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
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
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: 680,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 24 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 24 : 16,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: headingStyle(24)),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(28),
                decoration: portalCardDecoration(elevated: true),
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
          ),
        ),
      ],
    );
  }
}
