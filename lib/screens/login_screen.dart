import 'dart:math';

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
    final isCompact = !isDesktop && (viewport.width < 500 || viewport.height < 750);
    return Scaffold(
      backgroundColor: const Color(0xFFFDF5F6),
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFFFFAFA),
                  Color(0xFFFDF3F5),
                  Color(0xFFF6E0E4),
                ],
                stops: [0.0, 0.52, 1.0],
              ),
            ),
          ),
          // Soft full-bleed blush wash (tanpa garis potong).
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.55, -0.45),
                  radius: 1.05,
                  colors: [
                    const Color(0xFFD98795).withValues(alpha: 0.28),
                    const Color(0xFFF3CDD4).withValues(alpha: 0.14),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.55, 1.0],
                ),
              ),
            ),
          ),
          if (isDesktop) ...[
            Positioned(
              top: -36,
              left: -36,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.14,
                  child: const PamasLogoEmblem(size: 196),
                ),
              ),
            ),
            Positioned(
              bottom: -44,
              right: -44,
              child: IgnorePointer(
                child: Opacity(
                  opacity: 0.14,
                  child: const PamasLogoEmblem(size: 220),
                ),
              ),
            ),
          ],
          Positioned(
            top: 0,
            right: 0,
            width: viewport.width * (isDesktop ? 0.42 : (isCompact ? 0.72 : 0.58)),
            height: viewport.height * (isDesktop ? 0.46 : (isCompact ? 0.44 : 0.48)),
            child: CustomPaint(painter: _LoginHeaderBatikPainter()),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: isDesktop ? 210 : (isCompact ? 175 : 220),
            child: CustomPaint(painter: _LoginFooterBatikPainter()),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final inner = Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isDesktop ? 48 : (isCompact ? 22 : 36),
                      vertical: isDesktop ? 20 : (isCompact ? 12 : 20),
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isDesktop ? 1060 : 520,
                      ),
                      child: isDesktop
                          ? _buildDesktopLayout(context)
                          : _buildMobileLayout(context, isCompact),
                    ),
                  ),
                );
                // Tetap diam ("stay") saat muat di layar; scroll hanya aktif bila layar sangat sempit.
                final minComfortableHeight = isDesktop ? 560.0 : 620.0;
                if (constraints.maxHeight >= minComfortableHeight) {
                  return SizedBox.expand(child: inner);
                }
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight),
                    child: inner,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopLayout(BuildContext context) {
    final store = PortalScope.of(context);
    final canPop = Navigator.of(context).canPop();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PamasBrandMark(emblemSize: 52),
                  const SizedBox(height: 26),
                  Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          color: Color(0xFF960920),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Portal karier PAMAS',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF3F4654),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: headingStyle(
                              44,
                              color: const Color(0xFF141821),
                            ),
                            children: const [
                              TextSpan(text: 'Masuk ke\nportal PAMAS'),
                              TextSpan(
                                text: '.',
                                style: TextStyle(color: Color(0xFF960920)),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 18),
                      Container(
                        width: 132,
                        height: 132,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFF3DCE0)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x145A1020),
                              blurRadius: 18,
                              offset: Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Transform.translate(
                          offset: const Offset(0, -6),
                          child: Center(
                            child: MascotSprite(
                              action: _submittingPassword
                                  ? MascotAction.pleaseWait
                                  : MascotAction.selamatDatang,
                              size: 126,
                              cycleDuration: const Duration(
                                milliseconds: 1750,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 500),
                    child: Text(
                      'Masuk dengan email atau nomor WhatsApp dan kata sandi, '
                      'lalu verifikasi dengan kode OTP yang dikirim lewat WhatsApp.',
                      style: bodyMutedStyle(
                        size: 14.5,
                        color: const Color(0xFF525E70),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFF0E3E5)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0E5A1020),
                          blurRadius: 20,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _BrandStat(
                              '${store.publicJobCount} Lowongan',
                              'Mitra resmi terkurasi',
                            ),
                          ),
                          const VerticalDivider(
                            width: 28,
                            thickness: 1,
                            color: Color(0xFFF0E3E5),
                          ),
                          Expanded(
                            child: _BrandStat(
                              '${store.publicPostCount} Kabar',
                              'Berbagi info sesama anggota',
                            ),
                          ),
                          const VerticalDivider(
                            width: 28,
                            thickness: 1,
                            color: Color(0xFFF0E3E5),
                          ),
                          const Expanded(
                            child: _BrandStat(
                              'OTP WA',
                              'Verifikasi 2 langkah aman',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 48),
            SizedBox(
              width: 430,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.reason != null) ...[
                    _buildReasonBanner(widget.reason!),
                    const SizedBox(height: 14),
                  ],
                  Container(
                    padding: const EdgeInsets.fromLTRB(26, 24, 26, 22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFF0E3E5)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x145A1020),
                          blurRadius: 24,
                          offset: Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Masuk Anggota',
                                style: headingStyle(
                                  22,
                                  color: const Color(0xFF141821),
                                ),
                              ),
                            ),
                            if (canPop)
                              _CloseButton(
                                onTap: () => Navigator.of(context).pop(),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Masukkan email atau nomor WhatsApp dan kata sandi.',
                          style: bodyMutedStyle(
                            size: 13.5,
                            color: const Color(0xFF667085),
                          ),
                        ),
                        const SizedBox(height: 18),
                        _buildPasswordForm(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildRegisterLink(),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileLayout(BuildContext context, bool isCompact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildHeader(context),
        SizedBox(height: isCompact ? 14 : 44),
        if (widget.reason != null) ...[
          _buildReasonBanner(widget.reason!),
          const SizedBox(height: 18),
        ],
        Row(
          children: [
            Container(
              width: isCompact ? 7 : 8,
              height: isCompact ? 7 : 8,
              decoration: const BoxDecoration(
                color: Color(0xFF960920),
                shape: BoxShape.circle,
              ),
            ),
            SizedBox(width: isCompact ? 8 : 10),
            const Text(
              'Portal karier PAMAS',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF3F4654),
              ),
            ),
          ],
        ),
        SizedBox(height: isCompact ? 10 : 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: headingStyle(
                    isCompact ? 33 : 42,
                    color: const Color(0xFF141821),
                  ),
                  children: const [
                    TextSpan(text: 'Masuk ke\nportal PAMAS'),
                    TextSpan(
                      text: '.',
                      style: TextStyle(color: Color(0xFF960920)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: isCompact ? 88 : 106,
              height: isCompact ? 88 : 106,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: isCompact ? 78 : 94,
                    height: isCompact ? 70 : 84,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6D9DE),
                      borderRadius: BorderRadius.circular(42),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33E9B8C2),
                          blurRadius: 14,
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                  ),
                  MascotSprite(
                    action: _submittingPassword
                        ? MascotAction.pleaseWait
                        : MascotAction.selamatDatang,
                    size: isCompact ? 72 : 90,
                    cycleDuration: const Duration(milliseconds: 1650),
                  ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: isCompact ? 10 : 14),
        Text(
          'Masuk dengan email atau nomor WhatsApp dan kata '
          'sandi, lalu verifikasi dengan kode OTP yang dikirim '
          'lewat WhatsApp.',
          style: bodyMutedStyle(
            size: isCompact ? 13 : 15,
            color: const Color(0xFF667085),
          ),
        ),
        SizedBox(height: isCompact ? 14 : 28),
        Container(
          padding: EdgeInsets.fromLTRB(
            isCompact ? 18 : 24,
            isCompact ? 16 : 24,
            isCompact ? 18 : 24,
            isCompact ? 14 : 22,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFF0E3E5)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x145A1020),
                blurRadius: 24,
                offset: Offset(0, 10),
              ),
            ],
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
            style: TextStyle(color: Color(0xFF4B5563), fontSize: 15),
            children: [
              TextSpan(
                text: 'Daftar',
                style: TextStyle(
                  color: Color(0xFF960920),
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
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
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.82),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFF0DFE2)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x140F172A),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: IconButton(
              tooltip: 'Tutup',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(
                Icons.close_rounded,
                color: AppColors.brand,
                size: 21,
              ),
            ),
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
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: Color(0xFF960920),
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF667085),
          ),
        ),
      ],
    );
  }
}

class _LoginHeaderBatikPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final dark = Paint()..color = const Color(0xFF8E0B20);
    final midRibbon = Paint()..color = const Color(0xFFB54153);
    final softWave = Paint()
      ..color = const Color(0xFFE7B6BF).withValues(alpha: 0.55);
    final batikLine = Paint()
      ..color = const Color(0xFFFBF0F2).withValues(alpha: 0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final batikFill = Paint()
      ..color = const Color(0xFFFDF3F5).withValues(alpha: 0.22);
    final dotPaint = Paint()
      ..color = const Color(0xFFFDF3F5).withValues(alpha: 0.72);

    final backWave = Path()
      ..moveTo(w * 0.14, 0)
      ..cubicTo(w * 0.42, h * 0.20, w * 0.70, h * 0.45, w, h * 0.76)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(backWave, softWave);

    final midPath = Path()
      ..moveTo(w * 0.36, 0)
      ..cubicTo(w * 0.56, h * 0.14, w * 0.80, h * 0.24, w, h * 0.36)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(midPath, midRibbon);

    final topCrimson = Path()
      ..moveTo(w * 0.48, 0)
      ..cubicTo(w * 0.68, h * 0.12, w * 0.86, h * 0.16, w, h * 0.24)
      ..lineTo(w, 0)
      ..close();
    canvas.drawPath(topCrimson, dark);

    _drawBatikBlossom(
      canvas,
      Offset(w * 0.78, h * 0.28),
      w * 0.13,
      batikLine,
      batikFill,
      dotPaint,
    );
    _drawBatikBlossom(
      canvas,
      Offset(w * 0.90, h * 0.55),
      w * 0.11,
      batikLine,
      batikFill,
      dotPaint,
    );
    _drawBatikLeaf(
      canvas,
      Offset(w * 0.56, h * 0.15),
      w * 0.15,
      -0.45,
      batikLine,
      batikFill,
    );
    _drawBatikLeaf(
      canvas,
      Offset(w * 0.65, h * 0.44),
      w * 0.16,
      0.55,
      batikLine,
      batikFill,
    );

    for (var i = 0; i < 9; i++) {
      final t = i / 8.0;
      canvas.drawCircle(
        Offset(w * (0.46 + t * 0.46), h * (0.05 + sin(t * pi) * 0.14)),
        i.isEven ? 2.1 : 1.4,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _LoginFooterBatikPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final pale = Paint()
      ..color = const Color(0xFFF3CFD6).withValues(alpha: 0.7);
    final rose = Paint()
      ..color = const Color(0xFFE3A8B5).withValues(alpha: 0.65);
    final crimson = Paint()..color = const Color(0xFF960B22);
    final deepCrimson = Paint()..color = const Color(0xFF7B071A);
    final batikLine = Paint()
      ..color = const Color(0xFFF8DCE2).withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final batikFill = Paint()
      ..color = const Color(0xFFFCEBEF).withValues(alpha: 0.18);
    final dotPaint = Paint()
      ..color = const Color(0xFFFCEBEF).withValues(alpha: 0.8);

    final paleWave = Path()
      ..moveTo(0, h * 0.16)
      ..cubicTo(w * 0.24, h * 0.04, w * 0.44, h * 0.56, w * 0.68, h * 0.60)
      ..cubicTo(w * 0.84, h * 0.62, w * 0.93, h * 0.44, w, h * 0.36)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(paleWave, pale);

    final roseWave = Path()
      ..moveTo(0, h * 0.36)
      ..cubicTo(w * 0.20, h * 0.22, w * 0.36, h * 0.72, w * 0.62, h * 0.76)
      ..cubicTo(w * 0.80, h * 0.78, w * 0.92, h * 0.62, w, h * 0.54)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(roseWave, rose);

    final redCorner = Path()
      ..moveTo(0, h * 0.42)
      ..cubicTo(w * 0.18, h * 0.46, w * 0.30, h * 0.76, w * 0.48, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(redCorner, crimson);

    final deepCorner = Path()
      ..moveTo(0, h * 0.64)
      ..cubicTo(w * 0.12, h * 0.68, w * 0.22, h * 0.84, w * 0.32, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(deepCorner, deepCrimson);

    _drawBatikBlossom(
      canvas,
      Offset(w * 0.11, h * 0.78),
      h * 0.26,
      batikLine,
      batikFill,
      dotPaint,
    );
    _drawBatikLeaf(
      canvas,
      Offset(w * 0.24, h * 0.84),
      h * 0.28,
      -0.35,
      batikLine,
      batikFill,
    );
    _drawBatikLeaf(
      canvas,
      Offset(w * 0.05, h * 0.54),
      h * 0.22,
      0.7,
      batikLine,
      batikFill,
    );

    for (var i = 0; i < 8; i++) {
      final t = i / 7.0;
      canvas.drawCircle(
        Offset(w * (0.04 + t * 0.34), h * (0.52 + t * 0.42)),
        i.isEven ? 2.2 : 1.5,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

void _drawBatikBlossom(
  Canvas canvas,
  Offset center,
  double radius,
  Paint stroke,
  Paint fill,
  Paint dot,
) {
  const petals = 6;
  for (var i = 0; i < petals; i++) {
    final angle = (2 * pi * i) / petals;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    final petal = Path()
      ..moveTo(0, 0)
      ..cubicTo(
        -radius * 0.38,
        -radius * 0.45,
        -radius * 0.28,
        -radius * 0.95,
        0,
        -radius,
      )
      ..cubicTo(
        radius * 0.28,
        -radius * 0.95,
        radius * 0.38,
        -radius * 0.45,
        0,
        0,
      );
    canvas.drawPath(petal, fill);
    canvas.drawPath(petal, stroke);
    canvas.drawLine(
      Offset(0, -radius * 0.25),
      Offset(0, -radius * 0.72),
      stroke,
    );
    canvas.restore();
  }
  canvas.drawCircle(center, radius * 0.16, stroke);
  canvas.drawCircle(center, radius * 0.06, dot);
}

void _drawBatikLeaf(
  Canvas canvas,
  Offset origin,
  double length,
  double angle,
  Paint stroke,
  Paint fill,
) {
  canvas.save();
  canvas.translate(origin.dx, origin.dy);
  canvas.rotate(angle);
  final leaf = Path()
    ..moveTo(0, 0)
    ..cubicTo(
      -length * 0.36,
      -length * 0.32,
      -length * 0.30,
      -length * 0.78,
      0,
      -length,
    )
    ..cubicTo(
      length * 0.30,
      -length * 0.78,
      length * 0.36,
      -length * 0.32,
      0,
      0,
    );
  canvas.drawPath(leaf, fill);
  canvas.drawPath(leaf, stroke);
  canvas.drawLine(Offset.zero, Offset(0, -length * 0.88), stroke);
  for (final y in [0.35, 0.58]) {
    canvas.drawLine(
      Offset(0, -length * y),
      Offset(-length * 0.16, -length * (y + 0.12)),
      stroke,
    );
    canvas.drawLine(
      Offset(0, -length * y),
      Offset(length * 0.16, -length * (y + 0.12)),
      stroke,
    );
  }
  canvas.restore();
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
