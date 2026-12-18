import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/otp_verification_page.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Pendaftaran anggota PAMAS, 5 langkah: data diri → kontak → pendidikan →
/// karier → konfirmasi. Kontak diverifikasi dengan OTP sebelum akun dibuat;
/// akun baru menunggu verifikasi staff. Mengembalikan [PortalUser].
///
/// Bila dibuka dari halaman masuk setelah OTP kontak yang belum terdaftar,
/// [verifiedChannel] & [verifiedContact] terisi dan tidak perlu OTP lagi.
class RegisterPage extends StatefulWidget {
  const RegisterPage({this.verifiedChannel, this.verifiedContact, super.key});

  final OtpChannel? verifiedChannel;
  final String? verifiedContact;

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  static const _stepCount = 5;
  final _formKeys = List.generate(_stepCount, (_) => GlobalKey<FormState>());
  int _step = 0;

  // Data diri
  final _name = TextEditingController();
  final _birthPlace = TextEditingController();
  final _city = TextEditingController();
  final _nik = TextEditingController();
  Gender? _gender;
  DateTime? _birthDate;
  String? _genderError;
  String? _birthDateError;

  // Kontak
  late final _email = TextEditingController(
    text: widget.verifiedChannel == OtpChannel.email
        ? widget.verifiedContact
        : '',
  );
  late final _phone = TextEditingController(
    text: widget.verifiedChannel == OtpChannel.whatsapp
        ? widget.verifiedContact
        : '',
  );
  final _password = TextEditingController();
  bool _obscurePassword = true;
  String? _contactError;

  // Pendidikan
  StudyStatus _studyStatus = StudyStatus.sudahTamat;
  String? _level;
  final _university = TextEditingController();
  final _major = TextEditingController();
  final _gradYear = TextEditingController();
  final _degrees = TextEditingController();

  // Karier
  final _experience = TextEditingController();
  final _skills = TextEditingController();
  final _preference = TextEditingController();
  final _summary = TextEditingController();

  // Konfirmasi
  bool _agreed = false;
  String? _agreeError;

  /// Pendaftaran hanya lewat OTP WhatsApp (server menolak kanal lain).
  static const _otpChannel = OtpChannel.whatsapp;
  bool _submitting = false;

  bool get _alreadyVerified => widget.verifiedChannel != null;

  @override
  void dispose() {
    for (final c in [
      _name,
      _birthPlace,
      _city,
      _nik,
      _email,
      _phone,
      _password,
      _university,
      _major,
      _gradYear,
      _degrees,
      _experience,
      _skills,
      _preference,
      _summary,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ---------------------------------------------------------- Validasi

  bool _validateStep(int step) {
    final formOk = _formKeys[step].currentState?.validate() ?? true;
    var extraOk = true;
    setState(() {
      if (step == 0) {
        _genderError = _gender == null ? 'Pilih jenis kelamin' : null;
        _birthDateError = _birthDate == null ? 'Tanggal lahir wajib' : null;
        extraOk = _gender != null && _birthDate != null;
      }
      if (step == 1) {
        final store = PortalScope.read(context);
        final emailTaken = store.isContactTaken(OtpChannel.email, _email.text);
        final phoneTaken = store.isContactTaken(
          OtpChannel.whatsapp,
          _phone.text,
        );
        _contactError = emailTaken
            ? 'Email sudah terdaftar. Silakan masuk.'
            : phoneTaken
            ? 'Nomor WhatsApp sudah terdaftar. Silakan masuk.'
            : null;
        extraOk = _contactError == null;
      }
      if (step == 4) {
        _agreeError = _agreed ? null : 'Centang persetujuan untuk mendaftar';
        extraOk = _agreed;
      }
    });
    return formOk && extraOk;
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
    if (picked != null) {
      setState(() {
        _birthDate = picked;
        _birthDateError = null;
      });
    }
  }

  // ------------------------------------------------------------- Kirim

  PortalUser _draft() => PortalUser(
    id: '',
    name: _name.text,
    email: _email.text,
    whatsapp: _phone.text,
    role: UserRole.anggota,
    gender: _gender,
    birthPlace: _birthPlace.text,
    birthDate: _birthDate,
    city: _city.text,
    nik: _nik.text.replaceAll(RegExp(r'\D'), ''),
    university: _university.text,
    educationLevel: _level ?? '',
    major: _major.text,
    studyStatus: _studyStatus,
    graduationYear: _gradYear.text,
    degrees: splitDegrees(_degrees.text),
    experience: _experience.text,
    skills: _skills.text,
    workPreference: _preference.text,
    summary: _summary.text,
  );

  Future<void> _submit() async {
    if (!_validateStep(4)) return;
    final store = PortalScope.read(context);
    final navigator = Navigator.of(context);

    if (!_alreadyVerified) {
      setState(() => _submitting = true);
      final destination = normalizePhone(_phone.text);
      final ticket = await requestOtpTicket(
        context,
        store.otpService,
        _otpChannel,
        destination,
        purpose: OtpPurpose.register,
      );
      if (!mounted) return;
      setState(() => _submitting = false);
      if (ticket == null) return;
      final verified = await navigator.push<bool>(
        MaterialPageRoute(
          builder: (_) => OtpVerificationPage(
            otpService: store.otpService,
            initialTicket: ticket,
          ),
        ),
      );
      if (verified != true || !mounted) return;
    }

    final user = store.userApi != null
        ? await store.registerMemberWithServer(
            _draft(),
            channel: _otpChannel,
            password: _password.text,
          )
        : store.registerMember(_draft(), password: _password.text);
    if (!mounted) return;
    if (user == null) {
      showPortalSnackBar(context, 'Email atau nomor WhatsApp sudah terdaftar.');
      setState(() => _step = 1);
      return;
    }
    navigator.pop(user);
  }

  void _next() {
    if (!_validateStep(_step)) return;
    if (_step < _stepCount - 1) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  // ------------------------------------------------------------ Tampilan

  InputDecoration _decoration(String label, {String? hint, String? helper}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
      );

  Widget _gap() => const SizedBox(height: 12);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Daftar Anggota PAMAS', style: headingStyle(18)),
      ),
      body: Stepper(
        currentStep: _step,
        onStepTapped: (i) {
          // Boleh kembali ke langkah sebelumnya; maju harus lewat "Lanjut".
          if (i < _step) setState(() => _step = i);
        },
        onStepContinue: _next,
        onStepCancel: _step == 0 ? null : () => setState(() => _step--),
        controlsBuilder: (context, details) {
          final last = details.stepIndex == _stepCount - 1;
          return Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(
                  key: Key('register-next-${details.stepIndex}'),
                  onPressed: _submitting ? null : details.onStepContinue,
                  child: Text(
                    last
                        ? (_alreadyVerified ? 'Daftar' : 'Verifikasi & daftar')
                        : 'Lanjut',
                  ),
                ),
                if (details.stepIndex > 0) ...[
                  TextButton(
                    onPressed: details.onStepCancel,
                    child: const Text('Kembali'),
                  ),
                ],
              ],
            ),
          );
        },
        steps: [
          _stepDataDiri(),
          _stepKontak(),
          _stepPendidikan(),
          _stepKarier(),
          _stepKonfirmasi(),
        ],
      ),
    );
  }

  StepState _state(int i) => i < _step
      ? StepState.complete
      : i == _step
      ? StepState.editing
      : StepState.indexed;

  Step _stepDataDiri() => Step(
    title: const Text('Data diri'),
    isActive: _step >= 0,
    state: _state(0),
    content: Form(
      key: _formKeys[0],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            key: const Key('register-name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration('Nama lengkap *'),
            validator: (v) => _required(v, 'Nama lengkap'),
          ),
          _gap(),
          Text('Jenis kelamin *', style: bodyMutedStyle(size: 12.5)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final g in Gender.values)
                ChoiceChip(
                  key: Key('register-gender-${g.name}'),
                  label: Text(g.label),
                  selected: _gender == g,
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    color: _gender == g ? Colors.white : AppColors.textPrimary,
                  ),
                  onSelected: (_) => setState(() {
                    _gender = g;
                    _genderError = null;
                  }),
                ),
            ],
          ),
          if (_genderError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _genderError!,
                style: const TextStyle(color: AppColors.danger, fontSize: 12),
              ),
            ),
          _gap(),
          TextFormField(
            key: const Key('register-birth-place'),
            controller: _birthPlace,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration('Tempat lahir *'),
            validator: (v) => _required(v, 'Tempat lahir'),
          ),
          _gap(),
          InkWell(
            key: const Key('register-birth-date'),
            onTap: _pickBirthDate,
            child: InputDecorator(
              decoration: _decoration(
                'Tanggal lahir *',
              ).copyWith(errorText: _birthDateError),
              child: Text(
                _birthDate == null ? 'Pilih tanggal' : formatDate(_birthDate!),
                style: TextStyle(
                  color: _birthDate == null
                      ? AppColors.textMuted
                      : AppColors.textPrimary,
                ),
              ),
            ),
          ),
          _gap(),
          TextFormField(
            key: const Key('register-city'),
            controller: _city,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration(
              'Domisili (kota/kabupaten) *',
              hint: 'Medan',
            ),
            validator: (v) => _required(v, 'Domisili'),
          ),
          _gap(),
          TextFormField(
            key: const Key('register-nik'),
            controller: _nik,
            keyboardType: TextInputType.number,
            maxLength: 16,
            decoration: _decoration(
              'NIK (KTP) *',
              hint: '16 digit sesuai KTP',
              helper: 'Dipakai staff untuk memverifikasi keanggotaan PAMAS',
            ),
            validator: (v) {
              final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.isEmpty) return 'NIK wajib diisi';
              if (digits.length != 16) return 'NIK harus 16 digit';
              return null;
            },
          ),
        ],
      ),
    ),
  );

  Step _stepKontak() => Step(
    title: const Text('Kontak'),
    isActive: _step >= 1,
    state: _state(1),
    content: Form(
      key: _formKeys[1],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            key: const Key('register-email'),
            controller: _email,
            enabled: widget.verifiedChannel != OtpChannel.email,
            keyboardType: TextInputType.emailAddress,
            decoration: _decoration('Email (Gmail) *', hint: 'nama@gmail.com'),
            validator: (v) =>
                RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim())
                ? null
                : 'Email tidak valid',
          ),
          _gap(),
          TextFormField(
            key: const Key('register-phone'),
            controller: _phone,
            enabled: widget.verifiedChannel != OtpChannel.whatsapp,
            keyboardType: TextInputType.phone,
            decoration: _decoration('Nomor WhatsApp *', hint: '08xxxxxxxxxx'),
            validator: (v) {
              final n = normalizePhone(v ?? '').length;
              return n < 10 || n > 15 ? 'Nomor tidak valid' : null;
            },
          ),
          _gap(),
          TextFormField(
            key: const Key('register-password'),
            controller: _password,
            obscureText: _obscurePassword,
            decoration: _decoration('Kata sandi *', hint: 'Minimal 8 karakter')
                .copyWith(
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
            validator: (v) =>
                (v ?? '').length < 8 ? 'Kata sandi minimal 8 karakter' : null,
          ),
          if (_contactError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                _contactError!,
                style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Email, nomor WhatsApp, dan kata sandi dipakai untuk masuk.',
            style: bodyMutedStyle(size: 12),
          ),
        ],
      ),
    ),
  );

  Step _stepPendidikan() {
    final isKuliah = _studyStatus == StudyStatus.sedangKuliah;
    return Step(
      title: const Text('Pendidikan'),
      isActive: _step >= 2,
      state: _state(2),
      content: Form(
        key: _formKeys[2],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status pendidikan *', style: bodyMutedStyle(size: 12.5)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (final s in StudyStatus.values)
                  ChoiceChip(
                    key: Key('register-study-${s.name}'),
                    label: Text(s.label),
                    selected: _studyStatus == s,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: _studyStatus == s
                          ? Colors.white
                          : AppColors.textPrimary,
                    ),
                    onSelected: (_) => setState(() => _studyStatus = s),
                  ),
              ],
            ),
            _gap(),
            DropdownButtonFormField<String>(
              key: const Key('register-level'),
              initialValue: _level,
              decoration: _decoration(
                isKuliah ? 'Jenjang ditempuh *' : 'Pendidikan terakhir *',
              ),
              items: [
                for (final l in educationLevels)
                  DropdownMenuItem(value: l, child: Text(l)),
              ],
              onChanged: (v) => setState(() => _level = v),
              validator: (v) => v == null ? 'Pilih jenjang pendidikan' : null,
            ),
            _gap(),
            TextFormField(
              key: const Key('register-university'),
              controller: _university,
              textCapitalization: TextCapitalization.words,
              decoration: _decoration('Universitas / sekolah *'),
              validator: (v) => _required(v, 'Universitas / sekolah'),
            ),
            _gap(),
            TextFormField(
              key: const Key('register-major'),
              controller: _major,
              textCapitalization: TextCapitalization.words,
              decoration: _decoration('Jurusan *', hint: 'Manajemen'),
              validator: (v) => _required(v, 'Jurusan'),
            ),
            _gap(),
            TextFormField(
              key: const Key('register-grad-year'),
              controller: _gradYear,
              keyboardType: TextInputType.number,
              decoration: _decoration(
                isKuliah ? 'Perkiraan tahun lulus (opsional)' : 'Tahun lulus *',
                hint: isKuliah ? 'Mis. 2027' : '2024',
                helper: isKuliah
                    ? 'Boleh dikosongkan karena sedang kuliah'
                    : 'Tahun kamu menamatkan pendidikan',
              ),
              validator: (v) {
                final text = (v ?? '').trim();
                if (text.isEmpty) {
                  return isKuliah ? null : 'Tahun lulus wajib diisi';
                }
                final year = int.tryParse(text);
                final now = DateTime.now().year;
                if (year == null || year < 1970 || year > now + 7) {
                  return 'Tahun tidak valid';
                }
                return null;
              },
            ),
            _gap(),
            TextFormField(
              key: const Key('register-degrees'),
              controller: _degrees,
              decoration: _decoration(
                'Gelar akademik',
                hint: 'S.Kom.',
                helper: isKuliah
                    ? 'Kosongkan bila sedang kuliah / belum bergelar.'
                    : 'Kosongkan bila belum bergelar. Pisahkan dengan koma bila '
                          'lebih dari satu. Gelar baru nanti diajukan dari profil.',
              ),
              validator: (v) => splitDegrees(v ?? '').any((d) => d.length > 30)
                  ? 'Gelar terlalu panjang'
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Step _stepKarier() => Step(
    title: const Text('Karier & keahlian'),
    isActive: _step >= 3,
    state: _state(3),
    content: Form(
      key: _formKeys[3],
      child: Column(
        children: [
          TextFormField(
            key: const Key('register-skills'),
            controller: _skills,
            decoration: _decoration(
              'Keahlian *',
              hint: 'Microsoft Excel, administrasi',
              helper: 'Pisahkan dengan koma',
            ),
            validator: (v) => _required(v, 'Keahlian'),
          ),
          _gap(),
          TextFormField(
            controller: _experience,
            maxLines: 3,
            decoration: _decoration(
              'Pengalaman kerja / organisasi',
              hint: 'Staff admin di PT ... (2023–2024)',
            ),
          ),
          _gap(),
          TextFormField(
            controller: _preference,
            decoration: _decoration(
              'Preferensi lokasi & jenis kerja',
              hint: 'Medan · Full-time',
            ),
          ),
          _gap(),
          TextFormField(
            controller: _summary,
            maxLines: 3,
            decoration: _decoration('Ringkasan diri'),
          ),
        ],
      ),
    ),
  );

  Step _stepKonfirmasi() {
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: bodyMutedStyle(size: 12.5)),
          ),
          Expanded(
            child: Text(
              value.trim().isEmpty ? '-' : value,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );

    return Step(
      title: const Text('Konfirmasi'),
      isActive: _step >= 4,
      state: _state(4),
      content: Form(
        key: _formKeys[4],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  row('Nama', _name.text),
                  row('Jenis kelamin', _gender?.label ?? ''),
                  row(
                    'Tempat, tgl lahir',
                    '${_birthPlace.text}, '
                        '${_birthDate == null ? '' : formatDate(_birthDate!)}',
                  ),
                  row('Domisili', _city.text),
                  row('NIK', _nik.text),
                  row('Email', _email.text),
                  row('WhatsApp', _phone.text),
                  row(
                    'Pendidikan',
                    '${_level ?? ''} ${_major.text} · ${_university.text}',
                  ),
                  row('Status kuliah', _studyStatus.label),
                  row(
                    'Tahun lulus',
                    _gradYear.text.trim().isEmpty &&
                            _studyStatus == StudyStatus.sedangKuliah
                        ? 'Masih kuliah'
                        : _gradYear.text,
                  ),
                  row('Gelar', splitDegrees(_degrees.text).join(', ')),
                  row('Keahlian', _skills.text),
                ],
              ),
            ),
            if (!_alreadyVerified) ...[
              const SizedBox(height: 14),
              Text(
                'Kode pendaftaran dikirim lewat WhatsApp ke nomor yang kamu '
                'isi di langkah Kontak.',
                style: bodyMutedStyle(size: 12.5),
              ),
            ],
            const SizedBox(height: 8),
            CheckboxListTile(
              key: const Key('register-agree'),
              value: _agreed,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) => setState(() {
                _agreed = v ?? false;
                _agreeError = null;
              }),
              title: const Text(
                'Data yang saya isi benar, dan saya menyetujui aturan '
                'komunitas serta kebijakan privasi PAMAS.',
                style: TextStyle(fontSize: 13),
              ),
              subtitle: _agreeError == null
                  ? null
                  : Text(
                      _agreeError!,
                      style: const TextStyle(color: AppColors.danger),
                    ),
            ),
            Text(
              'Setelah mendaftar, staff PAMAS memeriksa datamu dulu. Aplikasi '
              'baru bisa dipakai setelah akunmu di-ACC staff.',
              style: bodyMutedStyle(size: 12),
            ),
          ],
        ),
      ),
    );
  }
}
