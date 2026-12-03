import 'package:flutter/material.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Anggota mengubah profilnya sendiri. Email/WA (dipakai untuk OTP), peran,
/// dan status akun hanya bisa diubah admin.
class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _formKey = GlobalKey<FormState>();
  late final _user = PortalScope.read(context).currentUser!;
  late final _name = TextEditingController(text: _user.name);
  late final _university = TextEditingController(text: _user.university);
  late final _education = TextEditingController(text: _user.education);
  late final _skills = TextEditingController(text: _user.skills);
  late final _preference = TextEditingController(text: _user.workPreference);
  late final _summary = TextEditingController(text: _user.summary);

  @override
  void dispose() {
    for (final c in [
      _name,
      _university,
      _education,
      _skills,
      _preference,
      _summary,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    PortalScope.read(context).updateMyProfile(
      _user.copyWith(
        name: _name.text.trim(),
        university: _university.text.trim(),
        education: _education.text.trim(),
        skills: _skills.text.trim(),
        workPreference: _preference.text.trim(),
        summary: _summary.text.trim(),
      ),
    );
    Navigator.of(context).pop();
    showPortalSnackBar(context, 'Profil disimpan.');
  }

  Widget _field(
    TextEditingController c,
    String label, {
    Key? key,
    String? hint,
    int maxLines = 1,
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: key,
        controller: c,
        maxLines: maxLines,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
        validator: required
            ? (v) => (v ?? '').trim().isEmpty ? '$label wajib diisi' : null
            : null,
      ),
    );
  }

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
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
          children: [
            _field(_name, 'Nama lengkap', required: true),
            _field(
              _university,
              'Universitas',
              key: const Key('profile-university'),
            ),
            _field(
              _education,
              'Pendidikan & jurusan',
              key: const Key('profile-education'),
              hint: 'S1 Manajemen',
            ),
            _field(
              _skills,
              'Keahlian & pengalaman (pisahkan dengan koma)',
              hint: 'Microsoft Excel, administrasi',
            ),
            _field(
              _preference,
              'Lokasi & preferensi kerja',
              hint: 'Medan · Full-time',
            ),
            _field(_summary, 'Ringkasan kualifikasi', maxLines: 3),
            Text(
              'Email & nomor WhatsApp dipakai untuk login OTP; hubungi admin '
              'bila perlu mengubahnya.',
              style: bodyMutedStyle(size: 12),
            ),
          ],
        ),
      ),
    );
  }
}
