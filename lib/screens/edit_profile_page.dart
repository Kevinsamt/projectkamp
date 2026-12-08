import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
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
  late final bool _identityLocked =
      _user.role == UserRole.anggota && _user.isVerified;
  late Gender? _gender = _user.gender;
  late DateTime? _birthDate = _user.birthDate;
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
    bool readOnly = false,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        key: key,
        controller: c,
        enabled: !readOnly,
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
            _section('Data diri'),
            _field(
              _name,
              'Nama lengkap',
              required: true,
              readOnly: _identityLocked,
            ),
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
                    onSelected: _identityLocked
                        ? null
                        : (_) => setState(() => _gender = g),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _field(_birthPlace, 'Tempat lahir', readOnly: _identityLocked),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                onTap: _identityLocked ? null : _pickBirthDate,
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
            _field(
              _city,
              'Domisili (kota/kabupaten)',
              readOnly: _identityLocked,
            ),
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
                onChanged: _identityLocked
                    ? null
                    : (v) => setState(() => _level = v),
              ),
            ),
            _field(
              _university,
              'Universitas / sekolah',
              key: const Key('profile-university'),
              readOnly: _identityLocked,
            ),
            _field(
              _major,
              'Jurusan',
              key: const Key('profile-major'),
              readOnly: _identityLocked,
            ),
            _field(
              _gradYear,
              'Tahun lulus (kosongkan bila belum lulus)',
              keyboard: TextInputType.number,
              readOnly: _identityLocked,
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
            if (_identityLocked)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  'Identitas dan pendidikan dikunci karena akun sudah diverifikasi Staff. Hubungi Staff jika perlu koreksi.',
                  style: bodyMutedStyle(size: 12),
                ),
              ),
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
