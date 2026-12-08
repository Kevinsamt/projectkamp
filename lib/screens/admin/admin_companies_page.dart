import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_jobs_tab.dart';
import 'package:sambung_app/services/photo_compress_web.dart'
    if (dart.library.io) 'package:sambung_app/services/photo_compress_io.dart'
    as photo;
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Buka formulir tambah mitra perusahaan / MoU.
Future<CompanyInfo?> openAdminCreateCompany(BuildContext context) async {
  final store = PortalScope.read(context);
  final created = await Navigator.of(context).push<CompanyInfo>(
    MaterialPageRoute(builder: (_) => const CompanyFormPage()),
  );
  if (created == null || !context.mounted) return null;
  final saved = store.postCompany(created);
  showPortalSnackBar(context, 'Perusahaan "${created.name}" ditambahkan.');
  return saved;
}

/// Halaman kelola perusahaan mitra / MoU (khusus admin & staff): tambah,
/// edit, hapus, dan shortcut unggah lowongan atas nama PT tersebut.
class AdminCompaniesPage extends StatefulWidget {
  const AdminCompaniesPage({super.key});

  @override
  State<AdminCompaniesPage> createState() => _AdminCompaniesPageState();
}

class _AdminCompaniesPageState extends State<AdminCompaniesPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _edit(PortalStore store, CompanyInfo company) async {
    final updated = await Navigator.of(context).push<CompanyInfo>(
      MaterialPageRoute(builder: (_) => CompanyFormPage(initial: company)),
    );
    if (updated == null || !mounted) return;
    store.updateCompany(updated);
    showPortalSnackBar(context, 'Data perusahaan "${updated.name}" disimpan.');
  }

  Future<void> _delete(PortalStore store, CompanyInfo company) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus perusahaan mitra?'),
        content: Text(
          '"${company.name}" akan dihapus dari daftar mitra PAMAS. Lowongan yang sudah tayang tetap ada.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    store.deleteCompany(company.id);
    showPortalSnackBar(context, 'Perusahaan dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final query = _search.text.trim().toLowerCase();
    final companies = store.companies.where((c) {
      if (query.isEmpty) return true;
      return c.name.toLowerCase().contains(query) ||
          c.industry.toLowerCase().contains(query) ||
          c.location.toLowerCase().contains(query) ||
          c.mouNumber.toLowerCase().contains(query);
    }).toList();
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Perusahaan Mitra & MoU', style: headingStyle(18)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => openAdminCreateCompany(context),
              icon: const Icon(Icons.add_business_rounded, size: 17),
              label: const Text('Tambah PT'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PortalPageFrame(
            maxWidth: 920,
            padding: EdgeInsets.fromLTRB(
              isDesktop ? 28 : 16,
              isDesktop ? 24 : 18,
              isDesktop ? 28 : 16,
              32,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama perusahaan, nomor MoU, atau kota...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 16),
                if (companies.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: portalCardDecoration(elevated: true),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.business_rounded,
                          size: 36,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          store.companies.isEmpty
                              ? 'Belum ada perusahaan mitra (MoU).'
                              : 'Tidak ada hasil yang cocok.',
                          style: headingStyle(15),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tambahkan mitra PT baru yang menjalin MoU dengan PAMAS agar muncul di direktori & pilihan unggah lowongan.',
                          textAlign: TextAlign.center,
                          style: bodyMutedStyle(size: 12.5),
                        ),
                        if (store.companies.isEmpty) ...[
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () => openAdminCreateCompany(context),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Tambah Perusahaan Pertama'),
                          ),
                        ],
                      ],
                    ),
                  )
                else
                  Container(
                    clipBehavior: Clip.antiAlias,
                    decoration: portalCardDecoration(elevated: true),
                    child: Column(
                      children: [
                        for (var i = 0; i < companies.length; i++) ...[
                          if (i > 0)
                            const Divider(height: 1, color: AppColors.divider),
                          _CompanyAdminRow(
                            company: companies[i],
                            jobsCount: store.jobs
                                .where((j) => j.companyId == companies[i].id)
                                .length,
                            onAddJob: () => openAdminPostJob(
                              context,
                              companyId: companies[i].id,
                            ),
                            onEdit: () => _edit(store, companies[i]),
                            onDelete: () => _delete(store, companies[i]),
                          ),
                        ],
                      ],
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

class _CompanyAdminRow extends StatelessWidget {
  const _CompanyAdminRow({
    required this.company,
    required this.jobsCount,
    required this.onAddJob,
    required this.onEdit,
    required this.onDelete,
  });

  final CompanyInfo company;
  final int jobsCount;
  final VoidCallback onAddJob;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onEdit,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CompanyLogoBox(
                  logoText: company.logoText,
                  logoSubtext: company.logoSubtext,
                  logoColor: company.logoColor,
                  logoImage: company.logoImage,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        company.name,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          company.industry,
                          if (company.location.isNotEmpty) company.location,
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: bodyMutedStyle(size: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _CompanyTag(
                  label: company.badgeLabel,
                  bg: company.isOfficialPartner
                      ? AppColors.brandSoft
                      : AppColors.tagBg,
                  fg: company.isOfficialPartner
                      ? AppColors.brand
                      : AppColors.textSecondary,
                ),
                if (company.mouNumber.isNotEmpty)
                  _CompanyTag(
                    label: 'MoU: ${company.mouNumber}',
                    bg: AppColors.emeraldSoft,
                    fg: AppColors.emerald,
                  ),
                _CompanyTag(
                  label: '$jobsCount lowongan',
                  bg: AppColors.blueSoft,
                  fg: AppColors.blue,
                ),
                TextButton.icon(
                  onPressed: onAddJob,
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: const Text('Tambah Loker'),
                ),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 15),
                  label: const Text('Edit'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    side: const BorderSide(color: AppColors.border),
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus',
                  onPressed: onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: AppColors.danger,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CompanyTag extends StatelessWidget {
  const _CompanyTag({required this.label, required this.bg, required this.fg});

  final String label;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

/// Formulir tambah / edit perusahaan mitra & MoU PAMAS.
class CompanyFormPage extends StatefulWidget {
  const CompanyFormPage({this.initial, super.key});

  final CompanyInfo? initial;

  @override
  State<CompanyFormPage> createState() => _CompanyFormPageState();
}

class _CompanyFormPageState extends State<CompanyFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _industry;
  late final TextEditingController _location;
  late final TextEditingController _address;
  late final TextEditingController _website;
  late final TextEditingController _mouNumber;
  late final TextEditingController _badgeLabel;
  late final TextEditingController _foundedYear;
  late final TextEditingController _employeeCount;
  late final TextEditingController _alumniCount;
  late final TextEditingController _about;
  late bool _isOfficialPartner;
  late String _logoImage;
  bool _uploadingLogo = false;

  bool get _isEdit => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final c = widget.initial;
    _name = TextEditingController(text: c?.name ?? '');
    _industry = TextEditingController(text: c?.industry ?? '');
    _location = TextEditingController(text: c?.location ?? 'Medan, Sumatera Utara');
    _address = TextEditingController(text: c?.address ?? '');
    _website = TextEditingController(text: c?.website ?? '');
    _mouNumber = TextEditingController(text: c?.mouNumber ?? '');
    _badgeLabel = TextEditingController(
      text: c?.badgeLabel ?? 'Mitra Resmi MoU',
    );
    _foundedYear = TextEditingController(text: c?.foundedYear ?? '');
    _employeeCount = TextEditingController(text: c?.employeeCount ?? '');
    _alumniCount = TextEditingController(
      text: c != null && c.alumniCount > 0 ? '${c.alumniCount}' : '',
    );
    _about = TextEditingController(text: c?.about ?? '');
    _isOfficialPartner = c?.isOfficialPartner ?? true;
    _logoImage = c?.logoImage ?? '';
  }

  Future<void> _pickLogo() async {
    setState(() => _uploadingLogo = true);
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      final raw = await picked.readAsBytes();
      final compressed = await photo.compressPhoto(
        raw,
        maxDimension: 256,
        quality: 82,
      );
      if (!mounted) return;
      setState(() {
        _logoImage = 'data:image/jpeg;base64,${base64Encode(compressed)}';
      });
    } on Object {
      if (mounted) {
        showPortalSnackBar(context, 'Gagal memuat gambar logo.');
      }
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  @override
  void dispose() {
    for (final ctrl in [
      _name,
      _industry,
      _location,
      _address,
      _website,
      _mouNumber,
      _badgeLabel,
      _foundedYear,
      _employeeCount,
      _alumniCount,
      _about,
    ]) {
      ctrl.dispose();
    }
    super.dispose();
  }

  String _autoInitials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && w.toUpperCase() != 'PT' && w.toUpperCase() != 'CV')
        .toList();
    if (words.isEmpty) return name.isNotEmpty ? name[0].toUpperCase() : 'PT';
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final name = _name.text.trim();
    final location = _location.text.trim();
    final existing = widget.initial;
    final words = name
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty && w.toUpperCase() != 'PT' && w.toUpperCase() != 'CV')
        .toList();
    final logoText = existing != null && existing.logoText.isNotEmpty
        ? existing.logoText
        : _autoInitials(name);
    final logoSubtext = existing != null && existing.logoSubtext.isNotEmpty
        ? existing.logoSubtext
        : (words.isNotEmpty ? words.first.toUpperCase() : 'MITRA');

    Navigator.of(context).pop(
      CompanyInfo(
        id: existing?.id ?? '',
        name: name,
        industry: _industry.text.trim().isEmpty
            ? 'Umum'
            : _industry.text.trim(),
        location: location,
        address: _address.text.trim().isEmpty ? location : _address.text.trim(),
        employeeCount: _employeeCount.text.trim().isEmpty
            ? '-'
            : _employeeCount.text.trim(),
        foundedYear: _foundedYear.text.trim().isEmpty
            ? '-'
            : _foundedYear.text.trim(),
        website: _website.text.trim().isEmpty ? '-' : _website.text.trim(),
        about: _about.text.trim(),
        alumniCount: int.tryParse(_alumniCount.text.trim()) ?? 0,
        isOfficialPartner: _isOfficialPartner,
        badgeLabel: _badgeLabel.text.trim().isEmpty
            ? (_isOfficialPartner ? 'Mitra Resmi MoU' : 'Alumni Referral')
            : _badgeLabel.text.trim(),
        mouNumber: _mouNumber.text.trim(),
        logoText: logoText,
        logoSubtext: logoSubtext,
        logoColor: existing?.logoColor ?? AppColors.brand,
        logoImage: _logoImage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.initial;
    final previewInitials = _name.text.trim().isNotEmpty
        ? _autoInitials(_name.text)
        : (existing?.logoText.isNotEmpty == true ? existing!.logoText : 'PT');
    final previewColor = existing?.logoColor ?? AppColors.brand;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Perusahaan' : 'Tambah Perusahaan Mitra'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _submit,
              child: Text(_isEdit ? 'Simpan' : 'Tambahkan'),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: portalCardDecoration(elevated: true),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              CompanyLogoBox(
                                logoText: previewInitials,
                                logoSubtext: existing?.logoSubtext ?? '',
                                logoColor: previewColor,
                                logoImage: _logoImage,
                                size: 56,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _name.text.trim().isEmpty
                                          ? 'Nama Perusahaan Mitra'
                                          : _name.text.trim(),
                                      style: headingStyle(15.5),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _badgeLabel.text.trim().isEmpty
                                          ? 'Mitra Resmi MoU'
                                          : _badgeLabel.text.trim(),
                                      style: bodyMutedStyle(
                                        size: 12,
                                        color: AppColors.brand,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              OutlinedButton.icon(
                                onPressed: _uploadingLogo ? null : _pickLogo,
                                icon: _uploadingLogo
                                    ? const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.add_photo_alternate_outlined,
                                        size: 17,
                                      ),
                                label: Text(
                                  _logoImage.isEmpty
                                      ? 'Upload Logo Perusahaan'
                                      : 'Ganti Logo',
                                ),
                              ),
                              if (_logoImage.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () =>
                                      setState(() => _logoImage = ''),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 17,
                                    color: AppColors.danger,
                                  ),
                                  label: const Text(
                                    'Hapus logo',
                                    style: TextStyle(color: AppColors.danger),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _name,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Nama perusahaan / instansi *',
                        hintText: 'Contoh: PT Nusantara Karya Digital',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Nama perusahaan wajib diisi'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _industry,
                      decoration: const InputDecoration(
                        labelText: 'Bidang industri',
                        hintText: 'Teknologi / Perbankan / Manufaktur',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _location,
                            decoration: const InputDecoration(
                              labelText: 'Kota / Wilayah',
                              hintText: 'Medan, Sumatera Utara',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _mouNumber,
                            decoration: const InputDecoration(
                              labelText: 'Nomor / Status MoU',
                              hintText: 'MoU 01/PAMAS/2026',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _address,
                      decoration: const InputDecoration(
                        labelText: 'Alamat lengkap kantor',
                        hintText: 'Jl. ...',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _website,
                            decoration: const InputDecoration(
                              labelText: 'Website',
                              hintText: 'contoh.co.id',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _badgeLabel,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              labelText: 'Label Kemitraan',
                              hintText: 'Mitra Resmi MoU',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mitra Resmi MoU PAMAS'),
                      subtitle: const Text(
                        'Tampilkan lencana resmi pada profil PT dan lowongan kerjanya.',
                      ),
                      value: _isOfficialPartner,
                      onChanged: (v) => setState(() {
                        _isOfficialPartner = v;
                        if (_badgeLabel.text.trim() == 'Mitra Resmi MoU' && !v) {
                          _badgeLabel.text = 'Alumni Referral';
                        } else if (_badgeLabel.text.trim() == 'Alumni Referral' &&
                            v) {
                          _badgeLabel.text = 'Mitra Resmi MoU';
                        }
                      }),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _foundedYear,
                            decoration: const InputDecoration(
                              labelText: 'Tahun berdiri',
                              hintText: '2015',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _employeeCount,
                            decoration: const InputDecoration(
                              labelText: 'Jumlah karyawan',
                              hintText: '50-200',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _alumniCount,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Jumlah Alumni PAMAS',
                        hintText: '10',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _about,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Tentang perusahaan',
                        hintText: 'Profil singkat perusahaan & kerja sama PAMAS',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: _submit,
                      child: Text(
                        _isEdit
                            ? 'Simpan perubahan'
                            : 'Simpan Perusahaan Mitra',
                      ),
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
