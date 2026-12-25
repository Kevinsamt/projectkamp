import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_companies_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/flyer_picker.dart';

const jobWorkTypes = ['Full-time', 'Part-time', 'Kontrak', 'Magang'];
const jobWorkModes = ['On-site', 'Hybrid', 'Remote'];

/// Formulir posting / edit lowongan. Sengaja tidak ada kolom gaji — gaji tidak
/// ditampilkan di portal PAMAS.
///
/// Mode baru: mengembalikan [JobDraft]. Mode edit ([initial] diisi):
/// mengembalikan [JobItem] yang sudah diperbarui (perusahaan tidak bisa diubah).
class JobFormPage extends StatefulWidget {
  const JobFormPage({this.initial, this.initialCompanyId, super.key});

  /// Perusahaan yang dipilih awal (mis. "Tambah posisi" di grup perusahaan).
  final String? initialCompanyId;
  final JobItem? initial;

  @override
  State<JobFormPage> createState() => _JobFormPageState();
}

class _JobFormPageState extends State<JobFormPage> {
  static const _customCompany = '__custom__';

  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _customName = TextEditingController();
  late final _location = TextEditingController(text: widget.initial?.location);
  late final _description = TextEditingController(
    text: widget.initial?.description,
  );
  late final _requirements = TextEditingController(
    text: widget.initial?.requirements.join('\n'),
  );
  late final _benefits = TextEditingController(
    text: widget.initial?.benefits.join('\n'),
  );
  late final _majors = TextEditingController(
    text: widget.initial?.majors.join(', '),
  );
  late String _minEducation = widget.initial?.minEducation ?? '';
  late String _companyId = widget.initialCompanyId ?? _customCompany;
  late String _workType = widget.initial?.workType ?? jobWorkTypes.first;
  late String _workMode = widget.initial?.workMode ?? jobWorkModes.first;
  late String _flyerData = widget.initial?.flyerData ?? '';
  late int _deadlineMs = widget.initial?.deadlineMs ?? 0;
  bool _initializedCompany = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedCompany) return;
    _initializedCompany = true;
    final companies = PortalScope.read(context).companies;
    if (widget.initialCompanyId == null && companies.isNotEmpty) {
      _companyId = companies.first.id;
    }
  }

  bool get _isEdit => widget.initial != null;

  @override
  void dispose() {
    for (final c in [
      _title,
      _customName,
      _location,
      _description,
      _requirements,
      _benefits,
      _majors,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController c) => c.text
      .split('\n')
      .map((l) => l.trim().replaceFirst(RegExp(r'^[-•*]\s*'), ''))
      .where((l) => l.isNotEmpty)
      .toList();

  List<String> get _majorList => {
    for (final m in _majors.text.split(RegExp(r'[,\n]')))
      if (m.trim().isNotEmpty) m.trim(),
  }.toList();

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final initial = widget.initial;
    if (initial != null) {
      Navigator.of(context).pop(
        initial.copyWith(
          title: _title.text.trim(),
          location: _location.text.trim(),
          workType: _workType,
          workMode: _workMode,
          description: _description.text.trim(),
          requirements: _lines(_requirements),
          benefits: _lines(_benefits),
          flyerData: _flyerData,
          deadlineMs: _deadlineMs,
          minEducation: _minEducation,
          majors: _majorList,
        ),
      );
      return;
    }
    final partner = _companyId == _customCompany
        ? null
        : PortalScope.read(context).companyById(_companyId);
    Navigator.of(context).pop(
      JobDraft(
        title: _title.text,
        company: partner == null
            ? CompanyChoice.custom(_customName.text)
            : CompanyChoice.partner(partner),
        location: _location.text,
        workType: _workType,
        workMode: _workMode,
        description: _description.text,
        requirements: _lines(_requirements),
        benefits: _lines(_benefits),
        flyerData: _flyerData,
        deadlineMs: _deadlineMs,
        minEducation: _minEducation,
        majors: _majorList,
      ),
    );
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final existing = _deadlineMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(_deadlineMs)
        : now.add(const Duration(days: 30));
    final picked = await showDatePicker(
      context: context,
      initialDate: existing.isBefore(now) ? now : existing,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 3)),
      helpText: 'Batas tutup pendaftaran',
    );
    if (picked == null) return;
    // Akhir hari terpilih (23:59:59) agar lamaran hari itu masih bisa masuk.
    final endOfDay = DateTime(
      picked.year,
      picked.month,
      picked.day,
      23,
      59,
      59,
    );
    setState(() => _deadlineMs = endOfDay.millisecondsSinceEpoch);
  }

  String? _required(String? value, String label) =>
      (value ?? '').trim().isEmpty ? '$label wajib diisi' : null;

  InputDecoration _decoration(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 13.5),
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.card),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: AppColors.textSecondary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = _isEdit ? 'Edit Lowongan' : 'Unggah Lowongan';
    final store = PortalScope.of(context);
    final companies = store.companies;
    final selectedValue =
        (_companyId == _customCompany ||
            companies.any((c) => c.id == _companyId))
        ? _companyId
        : (companies.isNotEmpty ? companies.first.id : _customCompany);

    Future<void> addNewPartner() async {
      final created = await openAdminCreateCompany(context);
      if (created != null && mounted) {
        setState(() => _companyId = created.id);
      }
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text(title, style: headingStyle(18)),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          children: [
            _label('Posisi'),
            TextFormField(
              key: const Key('job-title'),
              controller: _title,
              decoration: _decoration('cth. Staff Administrasi'),
              validator: (v) => _required(v, 'Posisi'),
            ),
            _label('Perusahaan'),
            if (_isEdit)
              TextFormField(
                initialValue: widget.initial!.company,
                enabled: false,
                decoration: _decoration(''),
              )
            else ...[
              if (companies.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: selectedValue,
                  isExpanded: true,
                  decoration: _decoration(''),
                  items: [
                    for (final c in companies)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                    const DropdownMenuItem(
                      value: _customCompany,
                      child: Text('Perusahaan lain (non-mitra)'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _companyId = v);
                  },
                ),
                if (selectedValue == _customCompany) ...[
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const Key('job-company-name'),
                    controller: _customName,
                    decoration: _decoration('Nama perusahaan'),
                    validator: (v) => _required(v, 'Nama perusahaan'),
                  ),
                ],
              ] else ...[
                TextFormField(
                  key: const Key('job-company-name'),
                  controller: _customName,
                  decoration: _decoration('Nama perusahaan'),
                  validator: (v) => _required(v, 'Nama perusahaan'),
                ),
              ],
              if (store.currentUser?.canModerate ?? false)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: addNewPartner,
                    icon: const Icon(Icons.add_business_outlined, size: 16),
                    label: const Text('Tambah perusahaan mitra (MoU) baru'),
                  ),
                ),
            ],
            _label('Lokasi'),
            TextFormField(
              key: const Key('job-location'),
              controller: _location,
              decoration: _decoration('cth. Medan, Sumatera Utara'),
              validator: (v) => _required(v, 'Lokasi'),
            ),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Tipe kerja'),
                      DropdownButtonFormField<String>(
                        initialValue: _workType,
                        isExpanded: true,
                        decoration: _decoration(''),
                        items: [
                          for (final t in {...jobWorkTypes, _workType})
                            DropdownMenuItem(value: t, child: Text(t)),
                        ],
                        onChanged: (v) => setState(() => _workType = v!),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _label('Mode kerja'),
                      DropdownButtonFormField<String>(
                        initialValue: _workMode,
                        isExpanded: true,
                        decoration: _decoration(''),
                        items: [
                          for (final m in {...jobWorkModes, _workMode})
                            DropdownMenuItem(value: m, child: Text(m)),
                        ],
                        onChanged: (v) => setState(() => _workMode = v!),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _label('Deskripsi pekerjaan'),
            TextFormField(
              key: const Key('job-description'),
              controller: _description,
              minLines: 3,
              maxLines: 6,
              decoration: _decoration('Tanggung jawab utama posisi ini'),
              validator: (v) => _required(v, 'Deskripsi'),
            ),
            const SizedBox(height: 18),
            Text('Syarat utama', style: headingStyle(14)),
            const SizedBox(height: 4),
            Text(
              'Dipakai untuk label "Cocok untukmu" dan notifikasi ke anggota '
              'yang jenjang & jurusannya sesuai. Kosongkan bila terbuka untuk '
              'semua.',
              style: bodyMutedStyle(size: 11.5, color: AppColors.textMuted),
            ),
            _label('Pendidikan minimal'),
            DropdownButtonFormField<String>(
              key: const Key('job-min-education'),
              initialValue: _minEducation,
              isExpanded: true,
              decoration: _decoration(''),
              items: [
                const DropdownMenuItem(value: '', child: Text('Semua jenjang')),
                for (final l in educationLevels)
                  DropdownMenuItem(value: l, child: Text('Minimal $l')),
              ],
              onChanged: (v) => setState(() => _minEducation = v ?? ''),
            ),
            _label('Jurusan (pisahkan dengan koma)'),
            TextFormField(
              key: const Key('job-majors'),
              controller: _majors,
              decoration: _decoration(
                'cth. Teknik Informatika, Sistem Informasi (kosong = semua)',
              ),
            ),
            _label('Persyaratan lain (satu per baris)'),
            TextFormField(
              controller: _requirements,
              minLines: 3,
              maxLines: 8,
              decoration: _decoration('Minimal S1 ...\nMenguasai ...'),
            ),
            _label('Benefit (satu per baris, opsional)'),
            TextFormField(
              controller: _benefits,
              minLines: 2,
              maxLines: 6,
              decoration: _decoration('BPJS Kesehatan ...'),
            ),
            const SizedBox(height: 6),
            Text(
              'Informasi gaji tidak ditampilkan di portal PAMAS.',
              style: bodyMutedStyle(size: 11.5, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            FlyerPickerField(
              initialData: _flyerData,
              onChanged: (data) => _flyerData = data,
              hint: 'Punya desain/flyer lowongan? Unggah di sini (opsional).',
            ),
            const SizedBox(height: 16),
            Text('Batas pendaftaran', style: headingStyle(14)),
            const SizedBox(height: 6),
            InkWell(
              onTap: _pickDeadline,
              borderRadius: BorderRadius.circular(AppRadius.control),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.event_rounded,
                      size: 20,
                      color: AppColors.brand,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _deadlineMs > 0
                            ? 'Ditutup ${formatTanggalId(_deadlineMs)}'
                            : 'Tanpa batas (selalu buka)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _deadlineMs > 0
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                    if (_deadlineMs > 0)
                      IconButton(
                        onPressed: () => setState(() => _deadlineMs = 0),
                        icon: const Icon(Icons.close_rounded, size: 18),
                        color: AppColors.textMuted,
                        tooltip: 'Hapus batas',
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Setelah tanggal ini, pelamar tidak bisa mengirim lamaran lagi.',
              style: bodyMutedStyle(size: 11.5, color: AppColors.textMuted),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                key: const Key('job-submit'),
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.brand,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(_isEdit ? 'Simpan perubahan' : 'Unggah lowongan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
