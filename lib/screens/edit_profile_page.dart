import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/doc_picker.dart';
import 'package:sambung_app/services/photo_compress_web.dart'
    if (dart.library.io) 'package:sambung_app/services/photo_compress_io.dart'
    as photo;
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Profil anggota. Nama, data diri, email, pendidikan & gelar terkunci
/// (hanya staff/admin yang mengubahnya); anggota cukup mengganti foto dan
/// data karier untuk CV, serta mengajukan gelar baru untuk diverifikasi.
/// Nomor WA & kata sandi diganti di Pengaturan akun.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final _user = PortalScope.read(context).currentUser!;
  late final _name = TextEditingController(text: _user.name);
  late final _birthPlace = TextEditingController(text: _user.birthPlace);
  late final _city = TextEditingController(text: _user.city);
  late final _university = TextEditingController(text: _user.university);
  late final _major = TextEditingController(text: _user.major);
  late final _gradYear = TextEditingController(text: _user.graduationYear);
  late final _experience = TextEditingController(text: _user.experience);
  late final _skills = TextEditingController(text: _user.skills);
  late final _preferenceNote = TextEditingController(
    text: _extractPreferenceNote(_user.workPreference),
  );
  late final _summary = TextEditingController(text: _user.summary);
  late final List<ExperienceItem> _experiences = List.of(_user.experiences);
  late final Set<String> _selectedPrefs = _extractPreferenceChips(
    _user.workPreference,
  );
  late Gender? _gender = _user.gender;
  late DateTime? _birthDate = _user.birthDate;
  late String _avatarData = _user.avatarData;
  bool _pickingPhoto = false;
  late String? _level = educationLevels.contains(_user.educationLevel)
      ? _user.educationLevel
      : null;
  late StudyStatus? _studyStatus = _user.effectiveStudyStatus;

  static final _workPrefNorm = <String, String>{
    for (final opt in workPreferenceOptions)
      opt.toLowerCase().replaceAll(RegExp(r'[\s/-]+'), ''): opt,
    'intern': 'Magang / Intern',
    'internship': 'Magang / Intern',
    'magang': 'Magang / Intern',
    'fulltime': 'Full Time',
    'parttime': 'Part Time',
    'onsite': 'On-site',
  };

  static Set<String> _extractPreferenceChips(String raw) {
    final result = <String>{};
    for (final part in raw.split(RegExp(r'[,·|/]+'))) {
      final norm = part.trim().toLowerCase().replaceAll(RegExp(r'[\s/-]+'), '');
      final matched = _workPrefNorm[norm];
      if (matched != null) result.add(matched);
    }
    return result;
  }

  static String _extractPreferenceNote(String raw) {
    final extras = <String>[];
    for (final part in raw.split(RegExp(r'[,·|/]+'))) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) continue;
      final norm = trimmed.toLowerCase().replaceAll(RegExp(r'[\s/-]+'), '');
      if (!_workPrefNorm.containsKey(norm)) {
        extras.add(trimmed);
      }
    }
    return extras.join(', ');
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _birthPlace,
      _city,
      _university,
      _major,
      _gradYear,
      _experience,
      _skills,
      _preferenceNote,
      _summary,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    try {
      final picked = await pickDocumentFile();
      if (picked == null) return;
      final isImage =
          picked.mimeType.startsWith('image/') ||
          RegExp(r'\.(jpe?g|png|webp|gif|bmp)$', caseSensitive: false)
              .hasMatch(picked.name);
      if (!isImage) {
        if (mounted) {
          showPortalSnackBar(context, 'Pilih berkas gambar (JPG/PNG).');
        }
        return;
      }
      // Kompres & perkecil jadi foto profil kecil (hemat ukuran).
      final optimized = await photo.compressPhoto(
        picked.bytes,
        maxDimension: 320,
        quality: 72,
      );
      if (!mounted) return;
      setState(() => _avatarData = base64Encode(optimized));
    } catch (_) {
      if (mounted) showPortalSnackBar(context, 'Gagal memuat foto.');
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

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

  Future<void> _openExperienceEditor({int? editIndex}) async {
    final existing = editIndex != null ? _experiences[editIndex] : null;
    var category = existing != null &&
            experienceCategories.contains(existing.category)
        ? existing.category
        : experienceCategories.first;
    final roleCtrl = TextEditingController(text: existing?.role ?? '');
    final orgCtrl = TextEditingController(text: existing?.organization ?? '');
    final periodCtrl = TextEditingController(text: existing?.period ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');

    final saved = await showDialog<ExperienceItem>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: AppColors.surface,
          title: Text(
            existing == null ? 'Tambah pengalaman' : 'Ubah pengalaman',
            style: headingStyle(17),
          ),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 420,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Jenis pengalaman',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final c in experienceCategories)
                        ChoiceChip(
                          label: Text(c),
                          selected: category == c,
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            color: category == c
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                          onSelected: (_) => setDialogState(() => category = c),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: roleCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: _decoration(
                      'Posisi / peran',
                      hint: 'Contoh: Staff Admin, Magang HRGA, Panitia Lokal',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: orgCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: _decoration(
                      'Perusahaan / organisasi',
                      hint: 'Contoh: PT Mitra Karya / Himpunan Mahasiswa',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: periodCtrl,
                    decoration: _decoration(
                      'Periode',
                      hint: 'Contoh: Juli 2024 - Desember 2024',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: descCtrl,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _decoration(
                      'Uraian tugas / pencapaian (tiap baris = 1 poin CV)',
                      hint:
                          'Mengelola arsip & administrasi\nMenyusun laporan mingguan',
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                final role = roleCtrl.text.trim();
                final org = orgCtrl.text.trim();
                final desc = descCtrl.text.trim();
                if (role.isEmpty && org.isEmpty && desc.isEmpty) {
                  Navigator.of(ctx).pop();
                  return;
                }
                Navigator.of(ctx).pop(
                  ExperienceItem(
                    category: category,
                    role: role,
                    organization: org,
                    period: periodCtrl.text.trim(),
                    description: desc,
                  ),
                );
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    roleCtrl.dispose();
    orgCtrl.dispose();
    periodCtrl.dispose();
    descCtrl.dispose();

    if (saved == null || !mounted) return;
    setState(() {
      if (editIndex != null) {
        _experiences[editIndex] = saved;
      } else {
        _experiences.add(saved);
      }
    });
  }

  String _composeWorkPreference() {
    final orderedChips = [
      for (final opt in workPreferenceOptions)
        if (_selectedPrefs.contains(opt)) opt,
    ];
    final note = _preferenceNote.text.trim();
    if (orderedChips.isEmpty) return note;
    if (note.isEmpty) return orderedChips.join(', ');
    return '${orderedChips.join(', ')} · $note';
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final expSummary = _experiences.isNotEmpty
        ? _experiences
              .map((e) => e.summaryLabel)
              .where((s) => s.isNotEmpty)
              .join('; ')
        : _experience.text.trim();
    final locked = _user.isIdentityLocked;
    bool keepLocked(bool filled) => locked || (!_user.canModerate && filled);
    final lockName = keepLocked(_user.name.trim().isNotEmpty);
    final lockGender = keepLocked(_user.gender != null);
    final lockBirthPlace = keepLocked(_user.birthPlace.trim().isNotEmpty);
    final lockBirthDate = keepLocked(_user.birthDate != null);
    final lockCity = keepLocked(_user.city.trim().isNotEmpty);
    final lockLevel = keepLocked(_user.educationLevel.trim().isNotEmpty);
    final lockUniversity = keepLocked(_user.university.trim().isNotEmpty);
    final lockMajor = keepLocked(_user.major.trim().isNotEmpty);
    final lockStudyStatus = keepLocked(_user.studyStatus != null);
    final lockGradYear = keepLocked(_user.graduationYear.trim().isNotEmpty);
    PortalScope.read(context).updateMyProfile(
      _user.copyWith(
        name: lockName ? _user.name : _name.text.trim(),
        gender: lockGender ? _user.gender : _gender,
        birthPlace: lockBirthPlace ? _user.birthPlace : _birthPlace.text.trim(),
        birthDate: lockBirthDate ? _user.birthDate : _birthDate,
        city: lockCity ? _user.city : _city.text.trim(),
        avatarData: _avatarData,
        university: lockUniversity ? _user.university : _university.text.trim(),
        educationLevel: lockLevel ? _user.educationLevel : (_level ?? ''),
        major: lockMajor ? _user.major : _major.text.trim(),
        studyStatus: lockStudyStatus ? _user.studyStatus : _studyStatus,
        graduationYear: lockGradYear ? _user.graduationYear : _gradYear.text.trim(),
        experience: expSummary,
        experiences: List.unmodifiable(_experiences),
        skills: _skills.text.trim(),
        workPreference: _composeWorkPreference(),
        summary: _summary.text.trim(),
      ),
    );
    Navigator.of(context).pop();
    showPortalSnackBar(context, 'Profil disimpan.');
  }

  InputDecoration _decoration(
    String label, {
    String? hint,
    bool locked = false,
  }) => InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: locked ? AppColors.surfaceMuted : AppColors.surface,
    suffixIcon: locked
        ? const Icon(
            Icons.lock_outline_rounded,
            size: 18,
            color: AppColors.textMuted,
          )
        : null,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.control),
    ),
  );

  Widget _field(
    TextEditingController c,
    String label, {
    Key? key,
    String? hint,
    int maxLines = 1,
    bool required = false,
    bool locked = false,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: key,
        controller: c,
        enabled: !locked,
        readOnly: locked,
        maxLines: maxLines,
        keyboardType: keyboard,
        textCapitalization: TextCapitalization.sentences,
        decoration: _decoration(label, hint: hint, locked: locked),
        validator: locked
            ? null
            : (validator ??
                  (required
                      ? (v) =>
                            (v ?? '').trim().isEmpty ? '$label wajib diisi' : null
                      : null)),
      ),
    );
  }

  Widget _section(String title, {bool locked = false}) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
    child: Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppColors.textSecondary,
          ),
        ),
        if (locked) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.tagBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 12,
                  color: AppColors.textSecondary,
                ),
                SizedBox(width: 4),
                Text(
                  'Terkunci',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final locked = _user.isIdentityLocked;
    bool lockIf(bool alreadyFilled) =>
        locked || (!_user.canModerate && alreadyFilled);
    final lockName = lockIf(_user.name.trim().isNotEmpty);
    final lockGender = lockIf(_user.gender != null);
    final lockBirthPlace = lockIf(_user.birthPlace.trim().isNotEmpty);
    final lockBirthDate = lockIf(_user.birthDate != null);
    final lockCity = lockIf(_user.city.trim().isNotEmpty);
    final lockLevel = lockIf(_user.educationLevel.trim().isNotEmpty);
    final lockUniversity = lockIf(_user.university.trim().isNotEmpty);
    final lockMajor = lockIf(_user.major.trim().isNotEmpty);
    final lockStudyStatus = lockIf(_user.studyStatus != null);
    final lockGradYear = lockIf(_user.graduationYear.trim().isNotEmpty);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Edit profil', style: headingStyle(18)),
        actions: [
          TextButton(
            key: const Key('profile-save'),
            onPressed: _save,
            child: const Text('Simpan'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Center(
              child: Column(
                children: [
                  Stack(
                    children: [
                      UserAvatar(
                        name: _name.text.isEmpty ? _user.name : _name.text,
                        avatarData: _avatarData,
                        size: 96,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Material(
                          color: AppColors.brand,
                          shape: const CircleBorder(),
                          child: InkWell(
                            key: const Key('profile-pick-photo'),
                            customBorder: const CircleBorder(),
                            onTap: _pickingPhoto ? null : _pickPhoto,
                            child: const Padding(
                              padding: EdgeInsets.all(7),
                              child: Icon(
                                Icons.camera_alt_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _pickingPhoto ? null : _pickPhoto,
                    child: Text(_pickingPhoto ? 'Memuat...' : 'Ganti foto'),
                  ),
                  if (_avatarData.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() => _avatarData = ''),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      child: const Text('Hapus foto'),
                    ),
                ],
              ),
            ),
            if (locked) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('identity-locked-banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.emeraldSoft,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(
                    color: AppColors.emerald.withValues(alpha: 0.28),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 18,
                      color: AppColors.emerald,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Nama, data diri, email, pendidikan, dan gelar terkunci '
                        'dan hanya bisa diubah admin PAMAS. Foto profil dan data '
                        'karier tetap bisa kamu ubah. Gelar baru bisa diajukan '
                        'untuk diverifikasi admin.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (!_user.canModerate) ...[
              const SizedBox(height: 8),
              Container(
                key: const Key('profile-incomplete-banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.amberSoft,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(
                    color: AppColors.amber.withValues(alpha: 0.3),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.edit_note_rounded,
                      size: 18,
                      color: AppColors.amber,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Profil data diri & pendidikanmu belum lengkap. Kolom yang '
                        'masih kosong tetap terbuka agar bisa kamu lengkapi; '
                        'setelah lengkap, data identitas akan terkunci otomatis.',
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            _section('Data diri', locked: locked),
            _field(
              _name,
              'Nama lengkap',
              key: const Key('profile-name'),
              required: true,
              locked: lockName,
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final g in Gender.values)
                  ChoiceChip(
                    key: Key('profile-gender-${g.name}'),
                    label: Text(g.label),
                    selected: _gender == g,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: _gender == g
                          ? Colors.white
                          : lockGender
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                    ),
                    onSelected: lockGender
                        ? null
                        : (_) => setState(() => _gender = g),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _field(
              _birthPlace,
              'Tempat lahir',
              key: const Key('profile-birth-place'),
              locked: lockBirthPlace,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                key: const Key('profile-birth-date'),
                onTap: lockBirthDate ? null : _pickBirthDate,
                child: InputDecorator(
                  decoration: _decoration('Tanggal lahir', locked: lockBirthDate),
                  child: Text(
                    _birthDate == null
                        ? 'Pilih tanggal'
                        : formatDate(_birthDate!),
                    style: TextStyle(
                      color: lockBirthDate
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            _field(
              _city,
              'Domisili (kota/kabupaten)',
              key: const Key('profile-city'),
              locked: lockCity,
            ),
            _section('Pendidikan', locked: locked),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Status pendidikan', style: bodyMutedStyle(size: 12)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final s in StudyStatus.values)
                        ChoiceChip(
                          key: Key('profile-study-${s.name}'),
                          label: Text(s.label),
                          selected: _studyStatus == s,
                          showCheckmark: false,
                          labelStyle: TextStyle(
                            color: _studyStatus == s
                                ? Colors.white
                                : lockStudyStatus
                                ? AppColors.textMuted
                                : AppColors.textPrimary,
                          ),
                          onSelected: lockStudyStatus
                              ? null
                              : (_) => setState(() => _studyStatus = s),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                key: const Key('profile-education-level'),
                initialValue: _level,
                decoration: _decoration(
                  _studyStatus == StudyStatus.sedangKuliah
                      ? 'Jenjang ditempuh'
                      : 'Pendidikan terakhir',
                  locked: lockLevel,
                ),
                items: [
                  for (final l in educationLevels)
                    DropdownMenuItem(value: l, child: Text(l)),
                ],
                onChanged: lockLevel ? null : (v) => setState(() => _level = v),
              ),
            ),
            _field(
              _university,
              'Universitas / sekolah',
              key: const Key('profile-university'),
              locked: lockUniversity,
            ),
            _field(
              _major,
              'Jurusan',
              key: const Key('profile-major'),
              locked: lockMajor,
            ),
            _field(
              _gradYear,
              _studyStatus == StudyStatus.sedangKuliah
                  ? 'Perkiraan tahun lulus (opsional)'
                  : 'Tahun lulus',
              key: const Key('profile-grad-year'),
              hint: _studyStatus == StudyStatus.sedangKuliah
                  ? 'Kosongkan bila sedang kuliah'
                  : 'Mis. 2024',
              locked: lockGradYear,
              keyboard: TextInputType.number,
              validator: (v) {
                final text = (v ?? '').trim();
                if (text.isEmpty) return null;
                final year = int.tryParse(text);
                return year == null ||
                        year < 1970 ||
                        year > DateTime.now().year + 7
                    ? 'Tahun tidak valid'
                    : null;
              },
            ),
            _section('Gelar akademik', locked: locked),
            _DegreesSection(user: PortalScope.of(context).currentUser ?? _user),
            const SizedBox(height: 8),
            _section('Karier'),
            _field(
              _skills,
              'Keahlian (pisahkan dengan koma)',
              key: const Key('profile-skills'),
              hint: 'Microsoft Excel, administrasi, Flutter',
            ),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pengalaman kerja / magang / organisasi',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton.icon(
                  key: const Key('profile-add-experience'),
                  onPressed: () => _openExperienceEditor(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah'),
                ),
              ],
            ),
            if (_experiences.isEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OutlinedButton.icon(
                  onPressed: () => _openExperienceEditor(),
                  icon: const Icon(Icons.work_outline_rounded, size: 17),
                  label: const Text('Tambah pengalaman untuk CV ATS'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                    side: const BorderSide(color: AppColors.border),
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              )
            else
              Column(
                children: [
                  for (var i = 0; i < _experiences.length; i++)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.brandSoft,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        _experiences[i].category,
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.brand,
                                        ),
                                      ),
                                    ),
                                    if (_experiences[i].period.isNotEmpty)
                                      Text(
                                        _experiences[i].period,
                                        style: bodyMutedStyle(size: 11.5),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    _experiences[i].role,
                                    _experiences[i].organization,
                                  ].where((s) => s.isNotEmpty).join(' - '),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                if (_experiences[i].description.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    _experiences[i].description,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: bodyMutedStyle(size: 12),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Ubah',
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                _openExperienceEditor(editIndex: i),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                          ),
                          IconButton(
                            tooltip: 'Hapus',
                            visualDensity: VisualDensity.compact,
                            onPressed: () =>
                                setState(() => _experiences.removeAt(i)),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            if (_experiences.isEmpty && _experience.text.trim().isNotEmpty)
              _field(_experience, 'Catatan pengalaman lama', maxLines: 2),
            const SizedBox(height: 4),
            const Text(
              'Preferensi jenis kerja (bisa pilih lebih dari satu)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final opt in workPreferenceOptions)
                  FilterChip(
                    label: Text(opt),
                    selected: _selectedPrefs.contains(opt),
                    selectedColor: AppColors.brand,
                    checkmarkColor: Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      color: _selectedPrefs.contains(opt)
                          ? Colors.white
                          : AppColors.textPrimary,
                    ),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        _selectedPrefs.add(opt);
                      } else {
                        _selectedPrefs.remove(opt);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _field(
              _preferenceNote,
              'Preferensi lokasi kerja (opsional)',
              hint: 'Contoh: Medan, Jakarta',
            ),
            _field(
              _summary,
              'Ringkasan diri (tampil di bagian Profil CV ATS)',
              maxLines: 3,
            ),
            Text(
              locked
                  ? 'Nomor WhatsApp & kata sandi bisa diubah di Pengaturan akun.'
                  : 'Email, nomor WhatsApp & kata sandi bisa diubah di '
                        'Pengaturan akun.',
              style: bodyMutedStyle(size: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// Gelar yang sudah sah (terkunci) + pengajuan gelar baru yang menunggu
/// verifikasi admin/staff, mis. sudah S.Kom. lalu mengajukan S.E.
class _DegreesSection extends StatelessWidget {
  const _DegreesSection({required this.user});

  final PortalUser user;

  Future<void> _request(BuildContext context) async {
    final degree = await showDialog<String>(
      context: context,
      builder: (_) => const _DegreeRequestDialog(),
    );
    if (degree == null || !context.mounted) return;
    final error = PortalScope.read(context).requestDegree(degree);
    showPortalSnackBar(
      context,
      error ?? 'Gelar $degree diajukan. Menunggu verifikasi admin PAMAS.',
    );
  }

  Widget _chip(String label, {required bool pending, VoidCallback? onCancel}) {
    return Container(
      padding: EdgeInsets.fromLTRB(10, 5, onCancel == null ? 10 : 4, 5),
      decoration: BoxDecoration(
        color: pending ? AppColors.surfaceMuted : AppColors.brandSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: pending ? AppColors.border : Colors.transparent,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            pending ? Icons.hourglass_top_rounded : Icons.verified_rounded,
            size: 14,
            color: pending ? AppColors.textMuted : AppColors.brand,
          ),
          const SizedBox(width: 5),
          Text(
            pending ? '$label · menunggu verifikasi' : label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: pending ? AppColors.textSecondary : AppColors.brand,
            ),
          ),
          if (onCancel != null)
            InkWell(
              customBorder: const CircleBorder(),
              onTap: onCancel,
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(
                  Icons.close_rounded,
                  size: 15,
                  color: AppColors.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.read(context);
    return Column(
      key: const Key('profile-degrees'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (user.degrees.isEmpty && user.pendingDegrees.isEmpty)
          Text('Belum ada gelar tercatat.', style: bodyMutedStyle(size: 12.5))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final d in user.degrees) _chip(d, pending: false),
              for (final d in user.pendingDegrees)
                _chip(
                  d,
                  pending: true,
                  onCancel: () => store.cancelDegreeRequest(d),
                ),
            ],
          ),
        const SizedBox(height: 6),
        TextButton.icon(
          key: const Key('profile-request-degree'),
          onPressed: () => _request(context),
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Ajukan gelar baru'),
        ),
      ],
    );
  }
}

class _DegreeRequestDialog extends StatefulWidget {
  const _DegreeRequestDialog();

  @override
  State<_DegreeRequestDialog> createState() => _DegreeRequestDialogState();
}

class _DegreeRequestDialogState extends State<_DegreeRequestDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = normalizeDegree(_controller.text);
    if (value.isEmpty) return;
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text('Ajukan gelar baru', style: headingStyle(17)),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('degree-request-input'),
              controller: _controller,
              autofocus: true,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: 'Gelar',
                hintText: 'Contoh: S.E., M.M., S.Pd.',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
              ),
              onSubmitted: (_) => _submit(),
            ),
            Text(
              'Gelar baru tampil di profil setelah diverifikasi admin PAMAS. '
              'Siapkan ijazah bila admin meminta bukti.',
              style: bodyMutedStyle(size: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('degree-request-submit'),
          onPressed: _submit,
          child: const Text('Ajukan'),
        ),
      ],
    );
  }
}
