import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/otp_verification_page.dart';
import 'package:sambung_app/services/otp_service.dart';
import 'package:sambung_app/services/whatsapp_bot_otp_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Pengaturan akun untuk semua peran.
///
/// - Anggota: kontak login, notifikasi, privasi, hapus akun.
/// - Staff: nama tampilan, peran, kontak login, hapus akun.
/// - Admin: nama tampilan, peran, kontak login (akun admin tidak bisa dihapus).
class AccountSettingsPage extends StatelessWidget {
  const AccountSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    if (user == null) return const SizedBox.shrink();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Pengaturan akun', style: headingStyle(18)),
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PortalPageFrame(
            maxWidth: 720,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
          if (user.canModerate) ...[
            const _SectionTitle('Akun pengelola'),
            _Card(
              children: [
                ListTile(
                  key: const Key('settings-name'),
                  leading: const Icon(
                    Icons.badge_outlined,
                    color: AppColors.textSecondary,
                  ),
                  title: Text('Nama tampilan', style: bodyMutedStyle(size: 12)),
                  subtitle: Text(
                    user.name,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  trailing: TextButton(
                    onPressed: () => _changeName(context, store),
                    child: const Text('Ubah'),
                  ),
                ),
                const Divider(height: 1, color: AppColors.divider),
                ListTile(
                  leading: const Icon(
                    Icons.admin_panel_settings_outlined,
                    color: AppColors.textSecondary,
                  ),
                  title: Text('Peran', style: bodyMutedStyle(size: 12)),
                  subtitle: Text(
                    user.role.label,
                    style: const TextStyle(
                      fontSize: 14.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  trailing: Text(
                    user.canModerate ? 'Akses penuh' : 'Anggota',
                    style: bodyMutedStyle(size: 12),
                  ),
                ),
              ],
            ),
          ],
          const _SectionTitle('Kontak login'),
          _Card(
            children: [
              _ContactTile(
                key: const Key('settings-email'),
                icon: Icons.mail_outline_rounded,
                label: 'Email (Gmail)',
                value: user.email,
                // Email anggota terkunci; hanya staff/admin yang mengubahnya.
                onChange: user.isIdentityLocked
                    ? null
                    : () => _changeContact(context, OtpChannel.email),
              ),
              const Divider(height: 1, color: AppColors.divider),
              _ContactTile(
                key: const Key('settings-whatsapp'),
                icon: Icons.chat_outlined,
                label: 'Nomor WhatsApp',
                value: '+${user.whatsapp}',
                onChange: () => _changeContact(context, OtpChannel.whatsapp),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(
              user.isIdentityLocked
                  ? 'Kode OTP masuk dikirim ke nomor WhatsApp ini. Nomor baru '
                        'diverifikasi dengan OTP sebelum disimpan. Email akun '
                        'terkunci, hubungi admin PAMAS bila perlu diubah.'
                  : 'Kode OTP masuk dikirim ke kontak ini. Kontak baru '
                        'diverifikasi dengan OTP sebelum disimpan.',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          const _SectionTitle('Keamanan'),
          _Card(
            children: [
              ListTile(
                key: const Key('settings-password'),
                leading: const Icon(
                  Icons.key_outlined,
                  color: AppColors.textSecondary,
                ),
                title: Text('Kata sandi', style: bodyMutedStyle(size: 12)),
                subtitle: const Text(
                  '••••••••',
                  style: TextStyle(
                    fontSize: 14.5,
                    color: AppColors.textPrimary,
                  ),
                ),
                trailing: TextButton(
                  onPressed: () => _changePassword(context),
                  child: const Text('Ubah'),
                ),
              ),
            ],
          ),
          // Admin & staff tidak tampil di pencarian dan tidak memakai lonceng
          // notifikasi portal, jadi bagian ini khusus anggota.
          if (!user.canModerate) ...[
            const _SectionTitle('Notifikasi'),
            _Card(
              children: [
                SwitchListTile(
                  key: const Key('settings-notify-likes'),
                  title: const Text('Suka pada postinganku'),
                  value: user.notifyLikes,
                  onChanged: (v) => store.updateMySettings(notifyLikes: v),
                ),
                const Divider(height: 1, color: AppColors.divider),
                SwitchListTile(
                  key: const Key('settings-notify-comments'),
                  title: const Text('Komentar pada postinganku'),
                  value: user.notifyComments,
                  onChanged: (v) => store.updateMySettings(notifyComments: v),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Text(
                'Notifikasi soal akun (verifikasi, pembatasan, postingan '
                'dihapus admin) selalu dikirim.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
          ],
          if (!user.isAdmin) ...[
            const _SectionTitle('Hapus akun'),
            _Card(
              children: [
                ListTile(
                  key: const Key('settings-delete-account'),
                  leading: const Icon(
                    Icons.delete_forever_outlined,
                    color: AppColors.danger,
                  ),
                  title: const Text(
                    'Hapus akun',
                    style: TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    user.isStaff
                        ? 'Akun staff, postingan, dan komentarmu dihapus '
                              'permanen setelah verifikasi 2 langkah.'
                        : 'Akun, postingan, dan komentarmu dihapus permanen '
                              'setelah verifikasi 2 langkah.',
                  ),
                  onTap: () => confirmAndDeleteMyAccount(context),
                ),
              ],
            ),
          ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _changeName(BuildContext context, PortalStore store) async {
    final me = store.currentUser!;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _NameDialog(initial: me.name),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    store.updateMyProfile(me.copyWith(name: name));
    showPortalSnackBar(context, 'Nama tampilan diperbarui.');
  }

  Future<void> _changePassword(BuildContext context) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _PasswordDialog(),
    );
    if (changed == true && context.mounted) {
      showPortalSnackBar(
        context,
        'Kata sandi diperbarui. Sesi di perangkat lain sudah dikeluarkan.',
      );
    }
  }

  Future<void> _changeContact(BuildContext context, OtpChannel channel) async {
    final store = PortalScope.read(context);
    final navigator = Navigator.of(context);
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _NewContactDialog(channel: channel),
    );
    if (value == null || !context.mounted) return;

    final me = store.currentUser!;
    if (store.isContactTaken(channel, value, exceptId: me.id)) {
      showPortalSnackBar(
        context,
        channel == OtpChannel.email
            ? 'Email sudah dipakai akun lain.'
            : 'Nomor sudah dipakai akun lain.',
      );
      return;
    }
    final destination = channel == OtpChannel.whatsapp
        ? normalizePhone(value)
        : value.trim();
    // OTP selalu lewat WhatsApp: ke nomor baru untuk ganti nomor, ke nomor
    // akun saat ini untuk ganti email. Server memeriksa buktinya.
    final ticket = await requestOtpTicket(
      context,
      store.otpService,
      OtpChannel.whatsapp,
      channel == OtpChannel.whatsapp ? destination : me.whatsapp,
      purpose: OtpPurpose.contact,
    );
    if (ticket == null || !context.mounted) return;
    final verified = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => OtpVerificationPage(
          otpService: store.otpService,
          initialTicket: ticket,
        ),
      ),
    );
    if (verified != true || !context.mounted) return;
    final error = await store.changeMyContact(channel, destination);
    if (!context.mounted) return;
    showPortalSnackBar(
      context,
      error ??
          (channel == OtpChannel.email
              ? 'Email login diperbarui.'
              : 'Nomor WhatsApp diperbarui.'),
    );
  }

  /// Jalankan alur verifikasi 2 langkah (kata sandi + OTP WhatsApp) sebelum
  /// menghapus akun sendiri.
}

Future<({bool confirmed, OtpTicket? ticket})?> _promptTwoStepDelete(
  BuildContext context, {
  required String title,
  required String description,
}) {
  return showDialog<({bool confirmed, OtpTicket? ticket})>(
    context: context,
    builder: (_) => _DeleteAccountDialog(
      title: title,
      description: description,
    ),
  );
}

Future<void> confirmAndDeleteMyAccount(BuildContext context) async {
  final store = PortalScope.read(context);
  final me = store.currentUser;
  if (me == null || me.isAdmin) return;
  final navigator = Navigator.of(context);
  final step1 = await _promptTwoStepDelete(
    context,
    title: 'Hapus akun permanen?',
    description:
        'Akun, postingan, komentar, dan lamaranmu akan dihapus dan tidak '
        'bisa dikembalikan. Lakukan verifikasi 2 langkah untuk melanjutkan.',
  );
  if (step1 == null || !step1.confirmed || !context.mounted) return;

  if (step1.ticket != null) {
    final otpOk = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => OtpVerificationPage(
          otpService: store.otpService,
          initialTicket: step1.ticket!,
        ),
      ),
    );
    if (otpOk != true || !context.mounted) return;
  }

  final res = await store.deleteMyAccount();
  if (!context.mounted) return;
  if (!res.ok) {
    showPortalSnackBar(context, res.error ?? 'Gagal menghapus akun.');
    return;
  }
  showPortalSnackBar(context, 'Akunmu sudah dihapus.');
  navigator.popUntil((route) => route.isFirst);
}

Future<bool> confirmAndDeleteMemberByAdmin(
  BuildContext context,
  PortalUser target,
) async {
  final store = PortalScope.read(context);
  final navigator = Navigator.of(context);
  final step1 = await _promptTwoStepDelete(
    context,
    title: 'Hapus akun ${target.name}?',
    description:
        'Akun ${target.name} beserta postingan, komentar, dan lamarannya akan '
        'dihapus permanen. Konfirmasi penghapusan lalu verifikasi OTP WhatsApp.',
  );
  if (step1 == null || !step1.confirmed || !context.mounted) return false;

  if (step1.ticket != null) {
    final otpOk = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => OtpVerificationPage(
          otpService: store.otpService,
          initialTicket: step1.ticket!,
        ),
      ),
    );
    if (otpOk != true || !context.mounted) return false;
  }

  final res = await store.deleteMemberByAdmin(target.id);
  if (!context.mounted) return false;
  if (!res.ok) {
    showPortalSnackBar(context, res.error ?? 'Gagal menghapus akun.');
    return false;
  }
  showPortalSnackBar(context, 'Akun ${target.name} sudah dihapus.');
  return true;
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChange,
    super.key,
  });

  final IconData icon;
  final String label;
  final String value;

  /// `null` = kontak terkunci (tampil ikon gembok, tidak bisa diubah).
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final change = onChange;
    return ListTile(
      leading: Icon(icon, color: AppColors.textSecondary),
      title: Text(label, style: bodyMutedStyle(size: 12)),
      subtitle: Text(
        value,
        style: const TextStyle(fontSize: 14.5, color: AppColors.textPrimary),
      ),
      trailing: change == null
          ? const Tooltip(
              message: 'Terkunci',
              child: Icon(
                Icons.lock_outline_rounded,
                size: 18,
                color: AppColors.textMuted,
              ),
            )
          : TextButton(onPressed: change, child: const Text('Ubah')),
    );
  }
}

/// Ganti kata sandi: wajib kata sandi lama, sandi baru minimal 8 karakter.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_current.text.isEmpty) {
      setState(() => _error = 'Isi kata sandi lama.');
      return;
    }
    if (_next.text.length < 8) {
      setState(() => _error = 'Kata sandi baru minimal 8 karakter.');
      return;
    }
    if (_next.text != _confirm.text) {
      setState(() => _error = 'Konfirmasi kata sandi tidak sama.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await PortalScope.read(
      context,
    ).changeMyPassword(currentPassword: _current.text, newPassword: _next.text);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _saving = false;
        _error = error;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  InputDecoration _decoration(String label) =>
      InputDecoration(labelText: label, border: const OutlineInputBorder());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah kata sandi'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('settings-password-current'),
              controller: _current,
              obscureText: _obscure,
              autofocus: true,
              decoration: _decoration('Kata sandi lama'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('settings-password-new'),
              controller: _next,
              obscureText: _obscure,
              decoration: _decoration('Kata sandi baru (min. 8 karakter)'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('settings-password-confirm'),
              controller: _confirm,
              obscureText: _obscure,
              decoration: _decoration('Ulangi kata sandi baru'),
              onSubmitted: (_) => _saving ? null : _save(),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 18,
                ),
                label: Text(_obscure ? 'Tampilkan' : 'Sembunyikan'),
              ),
            ),
            if (_error != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.danger,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('settings-password-save'),
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Menyimpan...' : 'Simpan'),
        ),
      ],
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial});

  final String initial;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah nama tampilan'),
      content: TextField(
        key: const Key('settings-name-input'),
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(border: OutlineInputBorder()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('settings-name-save'),
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _NewContactDialog extends StatefulWidget {
  const _NewContactDialog({required this.channel});

  final OtpChannel channel;

  @override
  State<_NewContactDialog> createState() => _NewContactDialogState();
}

class _NewContactDialogState extends State<_NewContactDialog> {
  final _controller = TextEditingController();
  String? _error;

  bool get _isEmail => widget.channel == OtpChannel.email;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final value = _controller.text.trim();
    final valid = _isEmail
        ? RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
        : normalizePhone(value).length >= 10 &&
              normalizePhone(value).length <= 15;
    if (!valid) {
      setState(
        () => _error = _isEmail ? 'Email tidak valid' : 'Nomor tidak valid',
      );
      return;
    }
    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isEmail ? 'Ubah email' : 'Ubah nomor WhatsApp'),
      content: TextField(
        key: const Key('settings-new-contact'),
        controller: _controller,
        autofocus: true,
        keyboardType: _isEmail
            ? TextInputType.emailAddress
            : TextInputType.phone,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: _isEmail ? 'nama@gmail.com' : '08xxxxxxxxxx',
          helperText: _isEmail
              ? 'Kode OTP dikirim lewat WhatsApp ke nomor akunmu.'
              : 'Kode OTP dikirim ke nomor baru.',
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('settings-send-otp'),
          onPressed: _submit,
          child: const Text('Kirim kode'),
        ),
      ],
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _confirmController = TextEditingController();
  bool _checking = false;
  String? _error;

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final store = PortalScope.read(context);
    final me = store.currentUser;
    if (me == null) return;
    setState(() {
      _checking = true;
      _error = null;
    });

    final phone = normalizePhone(me.whatsapp);
    if (phone.isEmpty) {
      if (!mounted) return;
      Navigator.pop(context, (confirmed: true, ticket: null));
      return;
    }

    if (store.userApi == null) {
      final ticket = await store.otpService.sendCode(
        OtpChannel.whatsapp,
        phone,
        purpose: OtpPurpose.delete,
      );
      if (!mounted) return;
      Navigator.pop(context, (confirmed: true, ticket: ticket));
      return;
    }

    try {
      final ticket = await store.otpService.sendCode(
        OtpChannel.whatsapp,
        phone,
        purpose: OtpPurpose.delete,
        requestData: {'token': store.authToken ?? ''},
      );
      if (!mounted) return;
      Navigator.pop(context, (confirmed: true, ticket: ticket));
    } on OtpRequestException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = e.message;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = 'Server OTP tidak bisa dihubungi. Coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = _confirmController.text.trim().toUpperCase() == 'HAPUS';
    final hasPhone =
        normalizePhone(PortalScope.read(context).currentUser?.whatsapp ?? '')
            .isNotEmpty;
    return AlertDialog(
      title: MascotDialogTitle(
        title: widget.title,
        subtitle: MascotAction.yakin.caption,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.description, style: bodyMutedStyle(size: 13)),
            const SizedBox(height: 12),
            Text(
              'Langkah 1 · Ketik HAPUS untuk konfirmasi',
              style: headingStyle(13),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('settings-delete-confirm'),
              controller: _confirmController,
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                hintText: 'HAPUS',
                errorText: _error,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            if (hasPhone) ...[
              const SizedBox(height: 10),
              Text(
                'Langkah 2: Verifikasi OTP WhatsApp ("PAMAS") akan diminta '
                'setelah tombol ini ditekan.',
                style: bodyMutedStyle(size: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _checking ? null : () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('settings-delete-submit'),
          onPressed: (confirmed && !_checking) ? _submit : null,
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          child: _checking
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(hasPhone ? 'Lanjut OTP' : 'Hapus akun'),
        ),
      ],
    );
  }
}
