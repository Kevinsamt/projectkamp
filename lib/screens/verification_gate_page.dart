import 'dart:async';

import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Layar satu-satunya untuk pendaftar yang belum di-ACC staff. Isi portal
/// (kabar, lowongan, pelatihan, dll.) baru terbuka setelah staff
/// memverifikasi akun. Bila staff menolak, pendaftar melihat data mana yang
/// kurang / salah, memperbaikinya, lalu mengajukan ulang.
class VerificationGatePage extends StatefulWidget {
  const VerificationGatePage({required this.onLogout, super.key});

  final VoidCallback onLogout;

  @override
  State<VerificationGatePage> createState() => _VerificationGatePageState();
}

class _VerificationGatePageState extends State<VerificationGatePage> {
  Timer? _poll;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    // Cadangan bila notifikasi langsung (SSE) terputus: cek status berkala.
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _check({bool manual = false}) async {
    if (_checking) return;
    setState(() => _checking = true);
    final store = PortalScope.read(context);
    await store.checkVerificationStatus();
    if (!mounted) return;
    setState(() => _checking = false);
    final me = store.currentUser;
    if (manual && me != null && me.status == AccountStatus.pending) {
      showPortalSnackBar(context, 'Belum ada perubahan. Staff masih meninjau.');
    }
  }

  Future<void> _openFix(PortalUser me) async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => FixRegistrationPage(user: me)),
    );
    if (sent == true && mounted) {
      showPortalSnackBar(
        context,
        'Perbaikan terkirim. Tunggu verifikasi ulang dari staff.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = PortalScope.of(context).currentUser;
    if (me == null) return const SizedBox.shrink();
    final rejected = me.status == AccountStatus.rejected;
    return Scaffold(
      key: const Key('verification-gate'),
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: PamasBrandMark()),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: rejected
                        ? _RejectedBody(user: me, onFix: () => _openFix(me))
                        : _PendingBody(user: me),
                  ),
                  const SizedBox(height: 16),
                  if (!rejected)
                    FilledButton.icon(
                      key: const Key('verification-check'),
                      onPressed: _checking ? null : () => _check(manual: true),
                      icon: _checking
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Cek status verifikasi'),
                    ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    key: const Key('verification-logout'),
                    onPressed: widget.onLogout,
                    icon: const Icon(Icons.logout_rounded, size: 18),
                    label: const Text('Keluar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PendingBody extends StatelessWidget {
  const _PendingBody({required this.user});

  final PortalUser user;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StatusBadge(
          icon: Icons.hourglass_top_rounded,
          label: 'Menunggu verifikasi',
          fg: AppColors.amber,
          bg: AppColors.amberSoft,
        ),
        const SizedBox(height: 14),
        Text(
          'Halo, ${user.name.split(' ').first}!',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Pendaftaranmu sudah kami terima dan sedang diperiksa staff PAMAS. '
          'Setelah akunmu di-ACC, semua fitur (kabar, lowongan, pelatihan, '
          'UMKM) langsung terbuka.',
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        _DataSummary(user: user),
      ],
    );
  }
}

class _RejectedBody extends StatelessWidget {
  const _RejectedBody({required this.user, required this.onFix});

  final PortalUser user;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _StatusBadge(
          icon: Icons.error_outline_rounded,
          label: 'Pendaftaran ditolak',
          fg: AppColors.danger,
          bg: AppColors.dangerSoft,
        ),
        const SizedBox(height: 14),
        const Text(
          'Ada data yang perlu diperbaiki',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Staff PAMAS belum bisa memverifikasi akunmu. Perbaiki data di '
          'bawah ini, lalu ajukan ulang.',
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
        if (user.reviewIssues.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text(
            'Data yang kurang / salah:',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          for (final key in user.reviewIssues)
            Padding(
              key: Key('review-issue-$key'),
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      registrationIssueLabels[key] ?? key,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        if (user.reviewNote.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            key: const Key('review-note'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.dangerSoft,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Catatan staff',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.danger,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user.reviewNote,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            key: const Key('verification-fix'),
            onPressed: onFix,
            icon: const Icon(Icons.edit_note_rounded, size: 20),
            label: const Text('Perbaiki data & ajukan ulang'),
          ),
        ),
      ],
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.icon,
    required this.label,
    required this.fg,
    required this.bg,
  });

  final IconData icon;
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ringkasan data pendaftaran agar pendaftar bisa memeriksa kembali.
class _DataSummary extends StatelessWidget {
  const _DataSummary({required this.user});

  final PortalUser user;

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String)>[
      ('Nama', user.name),
      ('Email', user.email),
      ('WhatsApp', user.whatsapp.isEmpty ? '' : '+${user.whatsapp}'),
      ('Kampus', user.university),
      (
        'Pendidikan',
        [
          user.educationLevel,
          user.major,
        ].where((s) => s.isNotEmpty).join(' · '),
      ),
    ];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Column(
        children: [
          for (final (label, value) in rows)
            if (value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 92,
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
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

/// Form perbaikan data pendaftaran. Kolom yang ditandai staff disorot merah.
class FixRegistrationPage extends StatefulWidget {
  const FixRegistrationPage({required this.user, super.key});

  final PortalUser user;

  @override
  State<FixRegistrationPage> createState() => _FixRegistrationPageState();
}

class _FixRegistrationPageState extends State<FixRegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late final _birthPlace = TextEditingController(text: widget.user.birthPlace);
  late final _nik = TextEditingController(text: widget.user.nik);
  late final _city = TextEditingController(text: widget.user.city);
  late final _university = TextEditingController(text: widget.user.university);
  late final _major = TextEditingController(text: widget.user.major);
  late final _gradYear = TextEditingController(
    text: widget.user.graduationYear,
  );
  late final _degrees = TextEditingController(
    text: widget.user.degrees.join(', '),
  );
  late Gender? _gender = widget.user.gender;
  late DateTime? _birthDate = widget.user.birthDate;
  late String? _level = educationLevels.contains(widget.user.educationLevel)
      ? widget.user.educationLevel
      : null;
  bool _sending = false;

  @override
  void dispose() {
    for (final c in [
      _name,
      _birthPlace,
      _nik,
      _city,
      _university,
      _major,
      _gradYear,
      _degrees,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool _flagged(String key) => widget.user.reviewIssues.contains(key);

  InputDecoration _decoration(String label, String key, {String? hint}) {
    final flagged = _flagged(key);
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: flagged ? 'Ditandai staff: periksa & perbaiki' : null,
      helperStyle: const TextStyle(
        color: AppColors.danger,
        fontWeight: FontWeight.w600,
      ),
      filled: true,
      fillColor: flagged ? AppColors.dangerSoft : AppColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
        borderSide: BorderSide(
          color: flagged ? AppColors.danger : AppColors.border,
        ),
      ),
    );
  }

  String? _required(String? v, String label) =>
      (v ?? '').trim().isEmpty ? '$label wajib diisi' : null;

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? DateTime(now.year - 22),
      firstDate: DateTime(now.year - 70),
      lastDate: DateTime(now.year - 15, now.month, now.day),
      helpText: 'Tanggal lahir',
    );
    if (picked != null) setState(() => _birthDate = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _sending = true);
    final store = PortalScope.read(context);
    final fixed = widget.user.copyWith(
      name: _name.text.trim(),
      gender: _gender,
      birthPlace: _birthPlace.text.trim(),
      birthDate: _birthDate,
      nik: _nik.text.trim(),
      city: _city.text.trim(),
      university: _university.text.trim(),
      educationLevel: _level ?? '',
      major: _major.text.trim(),
      graduationYear: _gradYear.text.trim(),
      degrees: parseDegrees(
        _degrees.text.split(',').map((s) => s.trim()).toList(),
      ),
    );
    final error = await store.resubmitRegistration(fixed);
    if (!mounted) return;
    setState(() => _sending = false);
    if (error != null) {
      showPortalSnackBar(context, error);
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Perbaiki data pendaftaran')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('fix-name'),
                      controller: _name,
                      decoration: _decoration('Nama lengkap', 'name'),
                      validator: (v) => _required(v, 'Nama'),
                    ),
                    gap,
                    DropdownButtonFormField<Gender>(
                      initialValue: _gender,
                      decoration: _decoration('Jenis kelamin', 'gender'),
                      items: [
                        for (final g in Gender.values)
                          DropdownMenuItem(value: g, child: Text(g.label)),
                      ],
                      onChanged: (g) => setState(() => _gender = g),
                    ),
                    gap,
                    TextFormField(
                      controller: _birthPlace,
                      decoration: _decoration('Tempat lahir', 'birth'),
                    ),
                    gap,
                    InkWell(
                      onTap: _pickBirthDate,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      child: InputDecorator(
                        decoration: _decoration('Tanggal lahir', 'birth'),
                        child: Text(
                          _birthDate == null
                              ? 'Pilih tanggal'
                              : formatDate(_birthDate!),
                        ),
                      ),
                    ),
                    gap,
                    TextFormField(
                      key: const Key('fix-nik'),
                      controller: _nik,
                      keyboardType: TextInputType.number,
                      maxLength: 16,
                      decoration: _decoration('NIK (KTP)', 'nik'),
                      validator: (v) {
                        final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
                        if (digits.isEmpty) return null;
                        return digits.length == 16
                            ? null
                            : 'NIK harus 16 digit angka';
                      },
                    ),
                    gap,
                    TextFormField(
                      controller: _city,
                      decoration: _decoration('Kota domisili', 'city'),
                    ),
                    gap,
                    TextFormField(
                      key: const Key('fix-university'),
                      controller: _university,
                      decoration: _decoration('Kampus', 'university'),
                    ),
                    gap,
                    DropdownButtonFormField<String>(
                      initialValue: _level,
                      decoration: _decoration(
                        'Jenjang pendidikan',
                        'educationLevel',
                      ),
                      items: [
                        for (final l in educationLevels)
                          DropdownMenuItem(value: l, child: Text(l)),
                      ],
                      onChanged: (l) => setState(() => _level = l),
                    ),
                    gap,
                    TextFormField(
                      controller: _major,
                      decoration: _decoration('Jurusan', 'major'),
                    ),
                    gap,
                    TextFormField(
                      controller: _gradYear,
                      keyboardType: TextInputType.number,
                      decoration: _decoration('Tahun lulus', 'graduationYear'),
                    ),
                    gap,
                    TextFormField(
                      controller: _degrees,
                      decoration: _decoration(
                        'Gelar akademik',
                        'degrees',
                        hint: 'mis. S.Kom., S.E.',
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Email dan nomor WhatsApp tidak bisa diubah di sini. '
                      'Hubungi admin PAMAS bila keduanya salah.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 20),
                    FilledButton(
                      key: const Key('fix-submit'),
                      onPressed: _sending ? null : _submit,
                      child: _sending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Kirim perbaikan'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
