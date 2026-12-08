import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Hasil parsing satu baris CSV anggota.
class ParsedMemberRow {
  const ParsedMemberRow({required this.line, this.user, this.error});

  final int line;
  final PortalUser? user;
  final String? error;
}

/// Parse CSV anggota dengan kolom: nama,email,whatsapp,universitas
/// (universitas opsional, kolom setelahnya diabaikan). Semua hasil impor
/// berperan Anggota (tidak pernah admin).
/// Baris header (diawali "nama") dan baris kosong dilewati.
List<ParsedMemberRow> parseMemberCsv(String input) {
  final rows = <ParsedMemberRow>[];
  final lines = input.split(RegExp(r'\r?\n'));
  for (var i = 0; i < lines.length; i++) {
    final raw = lines[i].trim();
    if (raw.isEmpty) continue;
    final cols = raw.split(RegExp(r'[;,]')).map((c) => c.trim()).toList();
    if (i == 0 && cols.first.toLowerCase() == 'nama') continue;
    final lineNo = i + 1;
    if (cols.length < 3) {
      rows.add(ParsedMemberRow(line: lineNo, error: 'Kolom kurang (min. 3)'));
      continue;
    }
    final name = cols[0];
    final email = cols[1];
    final phone = normalizePhone(cols[2]);
    if (name.isEmpty) {
      rows.add(ParsedMemberRow(line: lineNo, error: 'Nama kosong'));
      continue;
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      rows.add(ParsedMemberRow(line: lineNo, error: 'Email tidak valid'));
      continue;
    }
    if (phone.length < 10 || phone.length > 15) {
      rows.add(ParsedMemberRow(line: lineNo, error: 'Nomor WA tidak valid'));
      continue;
    }
    rows.add(
      ParsedMemberRow(
        line: lineNo,
        user: PortalUser(
          id: '',
          name: name,
          email: email,
          whatsapp: phone,
          role: UserRole.anggota,
          university: cols.length > 3 ? cols[3] : '',
        ),
      ),
    );
  }
  return rows;
}

/// Tambah anggota PAMAS satu per satu langsung oleh admin (aktif langsung
/// tanpa menunggu verifikasi, lengkap dengan pilihan role dan kata sandi).
class AdminUploadPage extends StatefulWidget {
  const AdminUploadPage({super.key});

  @override
  State<AdminUploadPage> createState() => _AdminUploadPageState();
}

class _AdminUploadPageState extends State<AdminUploadPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _universityController = TextEditingController();
  final _passwordController = TextEditingController();

  UserRole _role = UserRole.anggota;
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _submitError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _universityController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(
    String label, {
    String? hint,
    Widget? suffixIcon,
  }) => InputDecoration(
    labelText: label,
    hintText: hint,
    hintStyle: const TextStyle(color: AppColors.textMuted),
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  Future<void> _submit() async {
    setState(() => _submitError = null);
    if (!_formKey.currentState!.validate()) return;

    final store = PortalScope.read(context);
    setState(() => _submitting = true);
    final res = await store.createUserByAdmin(
      name: _nameController.text,
      email: _emailController.text,
      whatsapp: _phoneController.text,
      university: _universityController.text,
      role: _role,
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.user == null) {
      setState(() => _submitError = res.error ?? 'Gagal menambahkan anggota.');
      return;
    }
    showPortalSnackBar(
      context,
      '${res.user!.name} (${res.user!.role.label}) berhasil ditambahkan.',
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Tambah Anggota', style: headingStyle(18)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              'Tambahkan akun baru secara langsung. Akun yang dibuat admin '
              'langsung berstatus aktif dan bisa langsung masuk memakai '
              'email / nomor WhatsApp serta kata sandi.',
              style: bodyMutedStyle(size: 13),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('admin-add-name'),
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: _decoration('Nama lengkap *', hint: 'Budi Santoso'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Nama lengkap wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('admin-add-email'),
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: _decoration(
                'Email (Gmail) *',
                hint: 'nama@gmail.com',
              ),
              validator: (v) =>
                  RegExp(
                    r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                  ).hasMatch((v ?? '').trim())
                  ? null
                  : 'Email tidak valid',
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('admin-add-phone'),
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: _decoration('Nomor WhatsApp *', hint: '08xxxxxxxxxx'),
              validator: (v) {
                final len = normalizePhone(v ?? '').length;
                return len < 10 || len > 15
                    ? 'Nomor WhatsApp tidak valid'
                    : null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('admin-add-university'),
              controller: _universityController,
              textCapitalization: TextCapitalization.words,
              decoration: _decoration(
                'Universitas (opsional)',
                hint: 'Universitas Sumatera Utara',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<UserRole>(
              key: const Key('admin-add-role'),
              initialValue: _role,
              decoration: _decoration('Role akun *'),
              // Admin tidak bisa dibuat dari sini; admin diatur di .env server.
              items: [
                for (final role in UserRole.values)
                  if (role != UserRole.admin)
                    DropdownMenuItem(value: role, child: Text(role.label)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _role = value);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const Key('admin-add-password'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: _decoration(
                'Kata sandi *',
                hint: 'Minimal 8 karakter',
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? 'Lihat sandi'
                      : 'Sembunyikan sandi',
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
              validator: (v) =>
                  (v ?? '').length < 8 ? 'Kata sandi minimal 8 karakter' : null,
            ),
            if (_submitError != null) ...[
              const SizedBox(height: 12),
              Text(
                _submitError!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('admin-add-submit'),
              onPressed: _submitting ? null : _submit,
              icon: const Icon(Icons.person_add_rounded),
              label: Text(_submitting ? 'Menyimpan...' : 'Simpan Anggota'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
