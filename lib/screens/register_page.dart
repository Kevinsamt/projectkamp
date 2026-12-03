import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Formulir pendaftaran setelah kontak terverifikasi OTP. Akun baru menunggu
/// verifikasi staff sebelum bisa posting, komentar, atau melamar.
/// Mengembalikan [PortalUser] yang terdaftar.
class RegisterPage extends StatefulWidget {
  const RegisterPage({required this.channel, required this.contact, super.key});

  /// Kontak yang sudah diverifikasi OTP (terkunci, tidak bisa diubah).
  final OtpChannel channel;
  final String contact;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  late final _email = TextEditingController(
    text: widget.channel == OtpChannel.email ? widget.contact : '',
  );
  late final _phone = TextEditingController(
    text: widget.channel == OtpChannel.whatsapp ? widget.contact : '',
  );
  final _university = TextEditingController();
  final _education = TextEditingController();
  final _skills = TextEditingController();
  final _preference = TextEditingController();
  String? _error;

  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _phone,
      _university,
      _education,
      _skills,
      _preference,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    final user = PortalScope.read(context).registerMember(
      name: _name.text,
      email: _email.text,
      whatsapp: _phone.text,
      university: _university.text,
      education: _education.text,
      skills: _skills.text,
      workPreference: _preference.text,
    );
    if (user == null) {
      setState(() => _error = 'Email atau nomor WhatsApp sudah terdaftar.');
      return;
    }
    Navigator.of(context).pop(user);
  }

  @override
  Widget build(BuildContext context) {
    final emailLocked = widget.channel == OtpChannel.email;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Daftar Anggota', style: headingStyle(18)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              'Kontak Anda sudah terverifikasi. Lengkapi data berikut; staff '
              'PAMAS akan memverifikasi akun sebelum Anda bisa posting atau '
              'melamar.',
              style: bodyMutedStyle(size: 13),
            ),
            const SizedBox(height: 16),
            _field(
              _name,
              'Nama lengkap',
              key: const Key('register-name'),
              required: true,
            ),
            _field(
              _email,
              'Email (Gmail)',
              enabled: !emailLocked,
              keyboard: TextInputType.emailAddress,
              validator: (v) =>
                  RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim())
                  ? null
                  : 'Email tidak valid',
            ),
            _field(
              _phone,
              'Nomor WhatsApp',
              key: const Key('register-phone'),
              enabled: emailLocked,
              keyboard: TextInputType.phone,
              validator: (v) {
                final n = normalizePhone(v ?? '').length;
                return n < 10 || n > 15 ? 'Nomor tidak valid' : null;
              },
            ),
            _field(_university, 'Universitas'),
            _field(_education, 'Pendidikan & jurusan', hint: 'S1 Manajemen'),
            _field(
              _skills,
              'Keahlian & pengalaman',
              hint: 'Microsoft Excel, administrasi',
            ),
            _field(
              _preference,
              'Lokasi & preferensi kerja',
              hint: 'Medan · Full-time',
            ),
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('register-submit'),
              onPressed: _submit,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
              child: const Text('Daftar'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    Key? key,
    String? hint,
    bool required = false,
    bool enabled = true,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: key,
        controller: controller,
        enabled: enabled,
        keyboardType: keyboard,
        textCapitalization: keyboard == null
            ? TextCapitalization.words
            : TextCapitalization.none,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
        validator:
            validator ??
            (required
                ? (v) => (v ?? '').trim().isEmpty ? '$label wajib diisi' : null
                : null),
      ),
    );
  }
}
