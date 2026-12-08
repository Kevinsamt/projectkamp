import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Halaman lengkap untuk mengubah foto profil, identitas (NIM, tamatan),
/// tentang saya, keahlian, pengalaman kerja, dan media sosial.
class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  final _formKey = GlobalKey<FormState>();
  late final MediaService _mediaService =
      debugMediaServiceOverride ?? MediaService();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _nimCtrl;
  late final TextEditingController _graduationCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _skillInputCtrl;
  late final TextEditingController _linkedinCtrl;
  late final TextEditingController _instagramCtrl;
  late final TextEditingController _githubCtrl;
  late final TextEditingController _websiteCtrl;

  Uint8List? _avatarBytes;
  bool _avatarCleared = false;
  late List<String> _skills;
  late List<WorkExperience> _experiences;
  late bool _identityLocked;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final user = PortalScope.read(context).currentUser;
    _identityLocked = user?.isVerified ?? false;
    _avatarBytes = user?.avatarBytes;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _nimCtrl = TextEditingController(text: user?.nim ?? '');
    _graduationCtrl = TextEditingController(text: user?.graduationOrigin ?? '');
    _bioCtrl = TextEditingController(text: user?.bio ?? '');
    _skillInputCtrl = TextEditingController();
    _linkedinCtrl = TextEditingController(
      text: user?.socialLinks.linkedin ?? '',
    );
    _instagramCtrl = TextEditingController(
      text: user?.socialLinks.instagram ?? '',
    );
    _githubCtrl = TextEditingController(text: user?.socialLinks.github ?? '');
    _websiteCtrl = TextEditingController(text: user?.socialLinks.website ?? '');
    _skills = (user?.skills ?? '')
        .split(',')
        .map((skill) => skill.trim())
        .where((skill) => skill.isNotEmpty)
        .toList();
    _experiences = List<WorkExperience>.from(user?.workExperiences ?? const []);
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _nimCtrl,
      _graduationCtrl,
      _bioCtrl,
      _skillInputCtrl,
      _linkedinCtrl,
      _instagramCtrl,
      _githubCtrl,
      _websiteCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final picked = await _mediaService.pickSingleImage(source: source);
      if (picked == null || !mounted) return;
      setState(() {
        _avatarBytes = picked.bytes;
        _avatarCleared = false;
      });
    } catch (_) {
      if (mounted) {
        showPortalSnackBar(context, 'Gagal mengambil foto profil.');
      }
    }
  }

  void _addSkill() {
    final skill = _skillInputCtrl.text.trim();
    if (skill.isEmpty) return;
    if (!_skills.any((s) => s.toLowerCase() == skill.toLowerCase())) {
      setState(() => _skills.add(skill));
    }
    _skillInputCtrl.clear();
  }

  Future<void> _openExperienceForm({
    WorkExperience? existing,
    int? index,
  }) async {
    final result = await showModalBottomSheet<WorkExperience>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.of(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _WorkExperienceSheet(existing: existing),
    );
    if (result == null) return;
    setState(() {
      if (index != null) {
        _experiences[index] = result;
      } else {
        _experiences.add(result);
      }
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final store = PortalScope.read(context);
    if (_avatarCleared) {
      store.updateCurrentUserAvatar(null);
    } else if (_avatarBytes != null) {
      store.updateCurrentUserAvatar(_avatarBytes);
    }
    store.updateCurrentUserProfile(
      name: _nameCtrl.text.trim(),
      nim: _nimCtrl.text.trim(),
      graduationOrigin: _graduationCtrl.text.trim(),
      bio: _bioCtrl.text.trim(),
      skills: _skills,
      workExperiences: _experiences,
      socialLinks: SocialLinks(
        linkedin: _linkedinCtrl.text.trim(),
        instagram: _instagramCtrl.text.trim(),
        github: _githubCtrl.text.trim(),
        website: _websiteCtrl.text.trim(),
      ),
    );
    showPortalSnackBar(context, 'Profil berhasil diperbarui.');
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final name = _nameCtrl.text.trim().isEmpty ? 'Anggota' : _nameCtrl.text;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Edit Profil', style: palette.headingStyle(18)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: palette.divider),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
          children: [
            // Foto Profil
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: palette.border),
              ),
              child: Row(
                children: [
                  InitialsAvatar(
                    name: name,
                    avatarBytes: _avatarCleared ? null : _avatarBytes,
                    size: 64,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Foto Profil', style: palette.headingStyle(15)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            OutlinedButton.icon(
                              key: const Key('pick-profile-photo-gallery'),
                              onPressed: () => _pickAvatar(ImageSource.gallery),
                              icon: const Icon(
                                Icons.photo_library_outlined,
                                size: 16,
                              ),
                              label: const Text('Galeri'),
                            ),
                            OutlinedButton.icon(
                              key: const Key('pick-profile-photo-camera'),
                              onPressed: () => _pickAvatar(ImageSource.camera),
                              icon: const Icon(
                                Icons.photo_camera_outlined,
                                size: 16,
                              ),
                              label: const Text('Kamera'),
                            ),
                            if (_avatarBytes != null && !_avatarCleared)
                              TextButton(
                                onPressed: () => setState(() {
                                  _avatarBytes = null;
                                  _avatarCleared = true;
                                }),
                                style: TextButton.styleFrom(
                                  foregroundColor: const Color(0xFFDC2626),
                                ),
                                child: const Text('Hapus'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Identitas & Tamatan
            _SectionCard(
              title: 'Identitas & Pendidikan',
              trailing: _identityLocked
                  ? const Icon(Icons.lock_rounded, size: 18)
                  : null,
              child: Column(
                children: [
                  TextFormField(
                    key: const Key('profile-name-input'),
                    controller: _nameCtrl,
                    enabled: !_identityLocked,
                    decoration: _inputDecoration(
                      palette,
                      label: 'Nama Lengkap',
                      hint: 'Contoh: Andi Pratama',
                    ),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Nama wajib diisi' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('profile-nim-input'),
                    controller: _nimCtrl,
                    enabled: !_identityLocked,
                    decoration: _inputDecoration(
                      palette,
                      label: 'NIM (Nomor Induk Mahasiswa)',
                      hint: 'Contoh: 201401042',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('profile-graduation-input'),
                    controller: _graduationCtrl,
                    enabled: !_identityLocked,
                    decoration: _inputDecoration(
                      palette,
                      label: 'Tamatan Mana (Kampus / Sekolah & Tahun)',
                      hint: 'Contoh: Universitas Sumatera Utara · S1 TI (2024)',
                    ),
                  ),
                ],
              ),
            ),
            if (_identityLocked) ...[
              const SizedBox(height: 8),
              Text(
                'Identitas dan pendidikan dikunci karena akun sudah diverifikasi Staff. Hubungi Staff jika perlu koreksi.',
                style: palette.bodyMutedStyle(size: 12),
              ),
            ],
            const SizedBox(height: 16),

            // Tentang Saya
            _SectionCard(
              title: 'Tentang Saya',
              child: TextFormField(
                key: const Key('profile-bio-input'),
                controller: _bioCtrl,
                minLines: 3,
                maxLines: 6,
                decoration: _inputDecoration(
                  palette,
                  label: 'Ringkasan Tentang Saya',
                  hint:
                      'Ceritakan latar belakang, minat karier, dan tujuan Anda.',
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Keahlian
            _SectionCard(
              title: 'Keahlian',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('profile-skill-input'),
                          controller: _skillInputCtrl,
                          onSubmitted: (_) => _addSkill(),
                          decoration: _inputDecoration(
                            palette,
                            label: 'Tambah Keahlian',
                            hint: 'Contoh: Flutter, Excel, SQL',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        key: const Key('profile-skill-add'),
                        onPressed: _addSkill,
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.primaryAction,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 50),
                        ),
                        child: const Text('Tambah'),
                      ),
                    ],
                  ),
                  if (_skills.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _skills.length; i++)
                          InputChip(
                            label: Text(_skills[i]),
                            backgroundColor: palette.tagBg,
                            labelStyle: TextStyle(
                              color: palette.tagText,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            onDeleted: () =>
                                setState(() => _skills.removeAt(i)),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Pengalaman Kerja
            _SectionCard(
              title: 'Pengalaman Kerja',
              trailing: TextButton.icon(
                key: const Key('add-experience-button'),
                onPressed: () => _openExperienceForm(),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah'),
              ),
              child: _experiences.isEmpty
                  ? Text(
                      'Belum ada pengalaman kerja. Tekan Tambah untuk mengisi.',
                      style: palette.bodyMutedStyle(size: 12.5),
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < _experiences.length; i++) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: palette.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: palette.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _experiences[i].role,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: palette.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${_experiences[i].company} · ${_experiences[i].period}',
                                        style: palette.bodyMutedStyle(size: 12),
                                      ),
                                      if (_experiences[i]
                                          .description
                                          .isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          _experiences[i].description,
                                          style: palette.bodyMutedStyle(
                                            size: 12,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Edit',
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 18,
                                  ),
                                  onPressed: () => _openExperienceForm(
                                    existing: _experiences[i],
                                    index: i,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Hapus',
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: Color(0xFFDC2626),
                                  ),
                                  onPressed: () =>
                                      setState(() => _experiences.removeAt(i)),
                                ),
                              ],
                            ),
                          ),
                          if (i < _experiences.length - 1)
                            const SizedBox(height: 10),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 16),

            // Media Sosial
            _SectionCard(
              title: 'Media Sosial',
              child: Column(
                children: [
                  TextFormField(
                    key: const Key('profile-linkedin-input'),
                    controller: _linkedinCtrl,
                    decoration: _inputDecoration(
                      palette,
                      label: 'LinkedIn',
                      hint: 'linkedin.com/in/username',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('profile-instagram-input'),
                    controller: _instagramCtrl,
                    decoration: _inputDecoration(
                      palette,
                      label: 'Instagram',
                      hint: '@username',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('profile-github-input'),
                    controller: _githubCtrl,
                    decoration: _inputDecoration(
                      palette,
                      label: 'GitHub / Portofolio',
                      hint: 'github.com/username',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const Key('profile-website-input'),
                    controller: _websiteCtrl,
                    decoration: _inputDecoration(
                      palette,
                      label: 'Website / Lainnya',
                      hint: 'https://...',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            FilledButton(
              key: const Key('profile-save-button'),
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: palette.primaryAction,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Simpan Perubahan',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(
    AppPalette palette, {
    required String label,
    required String hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: TextStyle(color: palette.textMuted, fontSize: 13),
      filled: true,
      fillColor: palette.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.border),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.trailing});

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(title, style: palette.headingStyle(15.5))),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _WorkExperienceSheet extends StatefulWidget {
  const _WorkExperienceSheet({this.existing});

  final WorkExperience? existing;

  @override
  State<_WorkExperienceSheet> createState() => _WorkExperienceSheetState();
}

class _WorkExperienceSheetState extends State<_WorkExperienceSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _role = TextEditingController(text: widget.existing?.role ?? '');
  late final _company = TextEditingController(
    text: widget.existing?.company ?? '',
  );
  late final _period = TextEditingController(
    text: widget.existing?.period ?? '',
  );
  late final _desc = TextEditingController(
    text: widget.existing?.description ?? '',
  );

  @override
  void dispose() {
    for (final c in [_role, _company, _period, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.existing == null
                    ? 'Tambah Pengalaman Kerja'
                    : 'Edit Pengalaman Kerja',
                style: palette.headingStyle(18),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('exp-role-input'),
                controller: _role,
                decoration: const InputDecoration(
                  labelText: 'Jabatan / Posisi',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Jabatan wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('exp-company-input'),
                controller: _company,
                decoration: const InputDecoration(
                  labelText: 'Nama Perusahaan / Instansi',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Perusahaan wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('exp-period-input'),
                controller: _period,
                decoration: const InputDecoration(
                  labelText: 'Periode (contoh: 2023 - 2025)',
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Periode wajib diisi' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('exp-desc-input'),
                controller: _desc,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi Singkat (opsional)',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('exp-save-button'),
                onPressed: () {
                  if (!_formKey.currentState!.validate()) return;
                  Navigator.pop(
                    context,
                    WorkExperience(
                      id:
                          widget.existing?.id ??
                          'exp-${DateTime.now().microsecondsSinceEpoch}',
                      role: _role.text.trim(),
                      company: _company.text.trim(),
                      period: _period.text.trim(),
                      description: _desc.text.trim(),
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: palette.primaryAction,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Simpan Pengalaman'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
