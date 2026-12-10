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

/// Anggota mengubah data profilnya sendiri (data diri, pendidikan, karier).
/// Email/WA login diubah di Pengaturan akun; peran & status oleh admin.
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
  late final _preference = TextEditingController(text: _user.workPreference);
  late final _summary = TextEditingController(text: _user.summary);
  late Gender? _gender = _user.gender;
  late DateTime? _birthDate = _user.birthDate;
  late String _avatarData = _user.avatarData;
  bool _pickingPhoto = false;
  late String? _level = educationLevels.contains(_user.educationLevel)
      ? _user.educationLevel
      : null;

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
      _preference,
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

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    PortalScope.read(context).updateMyProfile(
      _user.copyWith(
        name: _name.text.trim(),
        gender: _gender,
        birthPlace: _birthPlace.text.trim(),
        birthDate: _birthDate,
        city: _city.text.trim(),
        avatarData: _avatarData,
        university: _university.text.trim(),
        educationLevel: _level ?? '',
        major: _major.text.trim(),
        graduationYear: _gradYear.text.trim(),
        experience: _experience.text.trim(),
        skills: _skills.text.trim(),
        workPreference: _preference.text.trim(),
        summary: _summary.text.trim(),
      ),
    );
    Navigator.of(context).pop();
    showPortalSnackBar(context, 'Profil disimpan.');
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    filled: true,
    fillColor: AppColors.surface,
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
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: key,
        controller: c,
        maxLines: maxLines,
        keyboardType: keyboard,
        textCapitalization: TextCapitalization.sentences,
        decoration: _decoration(label, hint: hint),
        validator:
            validator ??
            (required
                ? (v) => (v ?? '').trim().isEmpty ? '$label wajib diisi' : null
                : null),
      ),
    );
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 8, 2, 10),
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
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
            const SizedBox(height: 8),
            _section('Data diri'),
            _field(_name, 'Nama lengkap', required: true),
            Wrap(
              spacing: 8,
              children: [
                for (final g in Gender.values)
                  ChoiceChip(
                    label: Text(g.label),
                    selected: _gender == g,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: _gender == g
                          ? Colors.white
                          : AppColors.textPrimary,
                    ),
                    onSelected: (_) => setState(() => _gender = g),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _field(_birthPlace, 'Tempat lahir'),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                onTap: _pickBirthDate,
                child: InputDecorator(
                  decoration: _decoration('Tanggal lahir'),
                  child: Text(
                    _birthDate == null
                        ? 'Pilih tanggal'
                        : formatDate(_birthDate!),
                  ),
                ),
              ),
            ),
            _field(_city, 'Domisili (kota/kabupaten)'),
            _section('Pendidikan'),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                initialValue: _level,
                decoration: _decoration('Pendidikan terakhir'),
                items: [
                  for (final l in educationLevels)
                    DropdownMenuItem(value: l, child: Text(l)),
                ],
                onChanged: (v) => setState(() => _level = v),
              ),
            ),
            _field(
              _university,
              'Universitas / sekolah',
              key: const Key('profile-university'),
            ),
            _field(_major, 'Jurusan', key: const Key('profile-major')),
            _field(
              _gradYear,
              'Tahun lulus (kosongkan bila belum lulus)',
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
            _section('Karier'),
            _field(
              _skills,
              'Keahlian (pisahkan dengan koma)',
              hint: 'Microsoft Excel, administrasi',
            ),
            _field(_experience, 'Pengalaman kerja / organisasi', maxLines: 3),
            _field(
              _preference,
              'Preferensi lokasi & jenis kerja',
              hint: 'Medan · Full-time',
            ),
            _field(_summary, 'Ringkasan diri', maxLines: 3),
            Text(
              'Email & nomor WhatsApp login bisa diubah di Pengaturan akun.',
              style: bodyMutedStyle(size: 12),
            ),
          ],
        ),
      ),
    );
  }
}
