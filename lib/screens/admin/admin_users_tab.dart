import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/admin/admin_upload_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Daftar anggota & admin; admin bisa mengedit data, peran, dan status akun.
class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({super.key});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final q = _search.text.trim().toLowerCase();
    final users = store.users.where((u) {
      if (q.isEmpty) return true;
      return u.name.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q) ||
          u.whatsapp.contains(q);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Row(
          children: [
            Expanded(child: Text('Pengguna', style: headingStyle(24))),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AdminUploadPage(),
                ),
              ),
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Upload data'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Hanya anggota terdaftar yang bisa login dengan OTP.',
          style: bodyMutedStyle(size: 13),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Cari nama, email, atau nomor WA',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
        const SizedBox(height: 12),
        for (final user in users)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: AppColors.border),
              ),
              child: ListTile(
                onTap: () => _edit(context, store, user),
                leading: CircleAvatar(
                  backgroundColor: user.isActive
                      ? AppColors.brandSoft
                      : AppColors.tagBg,
                  child: Text(
                    user.initials,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: user.isActive
                          ? AppColors.accent
                          : AppColors.textMuted,
                    ),
                  ),
                ),
                title: Text(
                  user.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    decoration: user.isActive
                        ? null
                        : TextDecoration.lineThrough,
                  ),
                ),
                subtitle: Text(
                  '${user.role.label}${user.isActive ? '' : ' · Nonaktif'}'
                  '${user.university.isEmpty ? '' : ' · ${user.university}'}\n'
                  '${user.email} · +${user.whatsapp}',
                  style: bodyMutedStyle(size: 12),
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.edit_outlined, size: 18),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    PortalStore store,
    PortalUser user,
  ) async {
    final updated = await showModalBottomSheet<PortalUser>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (_) => _EditUserSheet(
        user: user,
        isSelf: store.currentUser?.id == user.id,
        isContactTaken: (email, phone) => store.users.any(
          (u) =>
              u.id != user.id &&
              (u.email.toLowerCase() == email.toLowerCase() ||
                  normalizePhone(u.whatsapp) == normalizePhone(phone)),
        ),
      ),
    );
    if (updated == null || !context.mounted) return;
    store.updateUser(updated);
    showPortalSnackBar(context, 'Data ${updated.name} diperbarui.');
  }
}

class _EditUserSheet extends StatefulWidget {
  const _EditUserSheet({
    required this.user,
    required this.isSelf,
    required this.isContactTaken,
  });

  final PortalUser user;
  final bool isSelf;
  final bool Function(String email, String phone) isContactTaken;

  @override
  State<_EditUserSheet> createState() => _EditUserSheetState();
}

class _EditUserSheetState extends State<_EditUserSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late final _email = TextEditingController(text: widget.user.email);
  late final _phone = TextEditingController(text: widget.user.whatsapp);
  late final _university = TextEditingController(text: widget.user.university);
  late UserRole _role = widget.user.role;
  late bool _active = widget.user.isActive;
  String? _contactError;

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _university]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    setState(() => _contactError = null);
    if (!_formKey.currentState!.validate()) return;
    if (widget.isContactTaken(_email.text.trim(), _phone.text)) {
      setState(
        () => _contactError = 'Email atau nomor WA sudah dipakai anggota lain',
      );
      return;
    }
    Navigator.pop(
      context,
      widget.user.copyWith(
        name: _name.text.trim(),
        email: _email.text.trim(),
        whatsapp: normalizePhone(_phone.text),
        role: _role,
        university: _university.text.trim(),
        isActive: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit pengguna', style: headingStyle(19)),
              const SizedBox(height: 14),
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nama'),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Nama wajib diisi' : null,
              ),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email (Gmail)'),
                validator: (v) =>
                    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim())
                    ? null
                    : 'Email tidak valid',
              ),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Nomor WhatsApp',
                  errorText: _contactError,
                ),
                validator: (v) {
                  final n = normalizePhone(v ?? '').length;
                  return n < 10 || n > 15 ? 'Nomor tidak valid' : null;
                },
              ),
              TextFormField(
                key: const Key('edit-user-university'),
                controller: _university,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Universitas',
                  hintText: 'cth. Universitas Sumatera Utara',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                initialValue: _role,
                decoration: InputDecoration(
                  labelText: 'Peran',
                  helperText: widget.isSelf
                      ? 'Anda tidak bisa mengubah peran akun sendiri'
                      : null,
                ),
                items: [
                  for (final r in UserRole.values)
                    DropdownMenuItem(value: r, child: Text(r.label)),
                ],
                onChanged: widget.isSelf
                    ? null
                    : (v) => setState(() => _role = v!),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Akun aktif'),
                subtitle: Text(
                  widget.isSelf
                      ? 'Anda tidak bisa menonaktifkan akun sendiri'
                      : 'Akun nonaktif tidak bisa menerima OTP / login',
                ),
                value: _active,
                onChanged: widget.isSelf
                    ? null
                    : (v) => setState(() => _active = v),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.brand,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
