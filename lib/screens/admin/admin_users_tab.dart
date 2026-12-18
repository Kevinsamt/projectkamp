import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/account_settings_page.dart';
import 'package:sambung_app/screens/admin/admin_upload_page.dart';
import 'package:sambung_app/screens/documents_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:sambung_app/widgets/profile_details.dart';

enum _MemberFilter { pending, rejected, degrees, all, restricted, banned, team }

extension on _MemberFilter {
  String get label => switch (this) {
    _MemberFilter.pending => 'Perlu verifikasi',
    _MemberFilter.rejected => 'Ditolak',
    _MemberFilter.degrees => 'Pengajuan gelar',
    _MemberFilter.all => 'Semua',
    _MemberFilter.restricted => 'Dibatasi',
    _MemberFilter.banned => 'Diblokir',
    _MemberFilter.team => 'Staff',
  };

  bool matches(PortalUser u) => switch (this) {
    _MemberFilter.pending => !u.isAdmin && u.status == AccountStatus.pending,
    _MemberFilter.rejected => !u.isAdmin && u.status == AccountStatus.rejected,
    _MemberFilter.degrees => !u.isAdmin && u.pendingDegrees.isNotEmpty,
    _MemberFilter.all => !u.isAdmin,
    _MemberFilter.restricted =>
      !u.isAdmin && u.status == AccountStatus.restricted,
    _MemberFilter.banned => !u.isAdmin && u.status == AccountStatus.banned,
    _MemberFilter.team => u.isStaff,
  };
}

/// Daftar anggota. Staff: tinjau profil & verifikasi pendaftar.
/// Admin: + edit data, atur peran (termasuk staff), batasi/blokir akun.
class AdminUsersTab extends StatefulWidget {
  const AdminUsersTab({super.key});

  @override
  State<AdminUsersTab> createState() => _AdminUsersTabState();
}

class _AdminUsersTabState extends State<AdminUsersTab> {
  final _search = TextEditingController();
  _MemberFilter _filter = _MemberFilter.pending;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final canModerate = store.currentUser?.canModerate ?? false;
    final q = _search.text.trim().toLowerCase();
    final users = store.users.where((u) {
      if (u.isAdmin || !_filter.matches(u)) return false;
      if (q.isEmpty) return true;
      return [
        u.name,
        u.email,
        u.whatsapp,
        u.university,
        u.education,
        u.skills,
      ].any((f) => f.toLowerCase().contains(q));
    }).toList();

    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    final horizontalPad = isDesktop ? 28.0 : 16.0;

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: PortalPageFrame(
            maxWidth: 960,
            padding: EdgeInsets.fromLTRB(
              horizontalPad,
              isDesktop ? 24 : 18,
              horizontalPad,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text('Anggota', style: headingStyle(24))),
                    if (store.userApi != null)
                      IconButton(
                        tooltip: 'Segarkan dari server',
                        onPressed: () async {
                          await store.refreshUsersFromServer();
                          if (context.mounted) {
                            showPortalSnackBar(
                              context,
                              'Data anggota disegarkan.',
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    if (canModerate)
                      FilledButton.icon(
                        key: const Key('admin-open-add-member'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminUploadPage(),
                          ),
                        ),
                        icon: const Icon(
                          Icons.person_add_alt_1_rounded,
                          size: 18,
                        ),
                        label: const Text('Tambah anggota'),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Verifikasi pendaftar dan tinjau profil lengkap anggota.',
                  style: bodyMutedStyle(size: 13),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: portalCardDecoration(),
                  child: Builder(
                    builder: (context) {
                      final searchField = TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText:
                              'Cari nama, email, pendidikan, atau keahlian',
                          prefixIcon: const Icon(Icons.search_rounded),
                          filled: true,
                          fillColor: AppColors.background,
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                        ),
                      );
                      final filterDropdown = Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(
                            AppRadius.control,
                          ),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.filter_list_rounded,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<_MemberFilter>(
                                  key: const Key('admin-member-filter'),
                                  value: _filter,
                                  isExpanded: true,
                                  isDense: true,
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: AppColors.textSecondary,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                  dropdownColor: AppColors.surface,
                                  items: [
                                    for (final f in _MemberFilter.values)
                                      DropdownMenuItem<_MemberFilter>(
                                        value: f,
                                        child: Text(
                                          f == _MemberFilter.pending ||
                                                  f == _MemberFilter.degrees
                                              ? '${f.label} (${store.users.where(f.matches).length})'
                                              : f.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (selected) {
                                    if (selected != null) {
                                      setState(() => _filter = selected);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                      if (isDesktop) {
                        return Row(
                          children: [
                            Expanded(child: searchField),
                            const SizedBox(width: 10),
                            SizedBox(width: 240, child: filterDropdown),
                          ],
                        );
                      }
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          searchField,
                          const SizedBox(height: 10),
                          filterDropdown,
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                if (users.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: Container(
                      padding: const EdgeInsets.all(28),
                      decoration: portalCardDecoration(),
                      child: Center(
                        child: Text(
                          'Tidak ada anggota di kategori ini.',
                          style: bodyMutedStyle(size: 13),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (users.isNotEmpty)
          SliverList.builder(
            itemCount: users.length,
            itemBuilder: (context, i) {
              final isFirst = i == 0;
              final isLast = i == users.length - 1;
              final radius = BorderRadius.vertical(
                top: isFirst
                    ? const Radius.circular(AppRadius.card)
                    : Radius.zero,
                bottom: isLast
                    ? const Radius.circular(AppRadius.card)
                    : Radius.zero,
              );
              return PortalPageFrame(
                maxWidth: 960,
                padding: EdgeInsets.fromLTRB(
                  horizontalPad,
                  0,
                  horizontalPad,
                  isLast ? 28 : 0,
                ),
                child: Material(
                  color: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: radius,
                    side: const BorderSide(color: AppColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isFirst)
                        const Divider(height: 1, color: AppColors.divider),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                MemberReviewPage(userId: users[i].id),
                          ),
                        ),
                        leading: UserAvatar(
                          name: users[i].name,
                          avatarData: users[i].avatarData,
                        ),
                        title: Text(
                          users[i].name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (users[i].pendingDegrees.isNotEmpty)
                              'Ajukan gelar ${users[i].pendingDegrees.join(', ')}',
                            if (users[i].canModerate) users[i].role.label,
                            if (users[i].university.isNotEmpty)
                              users[i].university,
                            if (users[i].education.isNotEmpty)
                              users[i].education,
                            if (users[i].email.isNotEmpty) users[i].email,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: bodyMutedStyle(size: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _StatusChip(status: users[i].status),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final AccountStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      AccountStatus.pending => (AppColors.amberSoft, AppColors.amber),
      AccountStatus.rejected => (AppColors.dangerSoft, AppColors.danger),
      AccountStatus.active => (AppColors.emeraldSoft, AppColors.emerald),
      AccountStatus.restricted => (AppColors.tagBg, AppColors.textSecondary),
      AccountStatus.banned => (AppColors.dangerSoft, AppColors.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: Text(
        status.label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

/// Profil lengkap anggota untuk staff/admin, beserta aksi sesuai peran.
class MemberReviewPage extends StatelessWidget {
  const MemberReviewPage({required this.userId, super.key});

  final String userId;

  Future<void> _setStatus(
    BuildContext context,
    PortalStore store,
    PortalUser user,
    AccountStatus status,
    String confirmText,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(confirmText),
        content: Text('${user.name} → ${status.label}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final saved = await store.setAccountStatus(user.id, status);
    if (!context.mounted) return;
    showPortalSnackBar(
      context,
      saved
          ? 'Status ${user.name}: ${status.label}.'
          : 'Gagal mengubah status ke server.',
    );
  }

  /// Tolak pendaftaran: staff menandai data yang kurang / salah agar
  /// pendaftar tahu apa yang harus diperbaiki sebelum mengajukan ulang.
  Future<void> _rejectRegistration(
    BuildContext context,
    PortalStore store,
    PortalUser user,
  ) async {
    final result = await showDialog<(List<String>, String)>(
      context: context,
      builder: (_) => _RejectRegistrationDialog(name: user.name),
    );
    if (result == null || !context.mounted) return;
    final error = await store.rejectRegistration(
      user.id,
      issues: result.$1,
      note: result.$2,
    );
    if (!context.mounted) return;
    showPortalSnackBar(
      context,
      error ??
          'Pendaftaran ${user.name} ditolak. Pendaftar diminta memperbaiki data.',
    );
  }

  Future<void> _setRole(
    BuildContext context,
    PortalStore store,
    PortalUser user,
    UserRole role,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          role == UserRole.staff ? 'Jadikan staff?' : 'Cabut peran staff?',
        ),
        content: Text(
          role == UserRole.staff
              ? '${user.name} akan bisa memantau akun, memverifikasi '
                    'pendaftar, dan menghapus postingan.'
              : '${user.name} kembali menjadi anggota biasa.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final saved = await store.setRole(user.id, role);
    if (!context.mounted) return;
    showPortalSnackBar(
      context,
      saved
          ? '${user.name} sekarang ${role.label}.'
          : 'Gagal mengubah peran ke server.',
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
        isContactTaken: (email, phone) {
          final normPhone = normalizePhone(phone);
          return store.users.any(
            (u) =>
                u.id != user.id &&
                (u.email.toLowerCase() == email.toLowerCase() ||
                    (normPhone.isNotEmpty &&
                        normalizePhone(u.whatsapp) == normPhone)),
          );
        },
      ),
    );
    if (updated == null || !context.mounted) return;
    final saved = await store.updateUser(updated);
    if (!context.mounted) return;
    showPortalSnackBar(
      context,
      saved
          ? 'Data ${updated.name} diperbarui.'
          : 'Gagal menyimpan perubahan ke server. Coba lagi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.userById(userId);
    final me = store.currentUser;
    if (user == null || me == null) {
      return const Scaffold(body: Center(child: Text('Tidak ditemukan.')));
    }
    final posts = store.posts.where((p) => p.authorId == user.id).length;

    final actions = <Widget>[
      if (store.canSetStatus(user, AccountStatus.active) &&
          (user.status == AccountStatus.pending ||
              user.status == AccountStatus.rejected))
        FilledButton.icon(
          key: const Key('member-verify'),
          onPressed: () => _setStatus(
            context,
            store,
            user,
            AccountStatus.active,
            'Verifikasi akun?',
          ),
          icon: const Icon(Icons.verified_rounded, size: 18),
          label: const Text('Verifikasi akun'),
        ),
      if (store.canSetStatus(user, AccountStatus.rejected) &&
          user.role == UserRole.anggota &&
          user.status == AccountStatus.pending)
        OutlinedButton.icon(
          key: const Key('member-reject'),
          onPressed: () => _rejectRegistration(context, store, user),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.danger,
            side: const BorderSide(color: AppColors.danger),
          ),
          icon: const Icon(Icons.assignment_late_outlined, size: 18),
          label: const Text('Tolak pendaftaran'),
        ),
      if (me.canModerate && user.id != me.id && !user.isAdmin) ...[
        // Admin & staff punya akses penuh untuk mengelola anggota/staff.
        if (user.role == UserRole.anggota &&
            user.status == AccountStatus.active)
          OutlinedButton.icon(
            key: const Key('member-make-staff'),
            onPressed: () => _setRole(context, store, user, UserRole.staff),
            icon: const Icon(Icons.badge_outlined, size: 18),
            label: const Text('Jadikan staff'),
          ),
        if (user.isStaff)
          OutlinedButton.icon(
            key: const Key('member-revoke-staff'),
            onPressed: () => _setRole(context, store, user, UserRole.anggota),
            icon: const Icon(Icons.person_remove_outlined, size: 18),
            label: const Text('Cabut staff'),
          ),
        if (user.status == AccountStatus.active)
          OutlinedButton.icon(
            onPressed: () => _setStatus(
              context,
              store,
              user,
              AccountStatus.restricted,
              'Batasi akun?',
            ),
            icon: const Icon(Icons.block_flipped, size: 18),
            label: const Text('Batasi akun'),
          ),
        if (user.status == AccountStatus.restricted ||
            user.status == AccountStatus.banned)
          OutlinedButton.icon(
            onPressed: () => _setStatus(
              context,
              store,
              user,
              AccountStatus.active,
              'Pulihkan akun?',
            ),
            icon: const Icon(Icons.restore_rounded, size: 18),
            label: const Text('Pulihkan akun'),
          ),
        if (user.status != AccountStatus.banned)
          OutlinedButton.icon(
            onPressed: () => _setStatus(
              context,
              store,
              user,
              AccountStatus.banned,
              'Blokir akun?',
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.danger),
            ),
            icon: const Icon(Icons.gpp_bad_outlined, size: 18),
            label: const Text('Blokir akun'),
          ),
        if (!user.isAdmin)
          FilledButton.icon(
            key: const Key('member-delete'),
            onPressed: () async {
              final deleted = await confirmAndDeleteMemberByAdmin(
                context,
                user,
              );
              if (deleted && context.mounted) {
                Navigator.of(context).pop();
              }
            },
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            icon: const Icon(Icons.delete_forever_outlined, size: 18),
            label: const Text('Hapus akun'),
          ),
      ],
    ];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Profil anggota', style: headingStyle(18)),
        actions: [
          if (me.canModerate && !user.isAdmin)
            IconButton(
              tooltip: 'Edit data',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(context, store, user),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Row(
            children: [
              UserAvatar(
                name: user.name,
                avatarData: user.avatarData,
                size: 56,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.nameWithDegrees, style: headingStyle(19)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _StatusChip(status: user.status),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${user.role.label} · $posts postingan',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: bodyMutedStyle(size: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Kontak hanya untuk staff/admin, tidak tampil di profil publik.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user.email, style: const TextStyle(fontSize: 13.5)),
                const SizedBox(height: 4),
                Text(
                  '+${user.whatsapp}',
                  style: const TextStyle(fontSize: 13.5),
                ),
                if (user.nik.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.badge_outlined,
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'NIK ${user.nik}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (user.status == AccountStatus.rejected) ...[
            const SizedBox(height: 12),
            _ReviewNotesCard(user: user),
          ],
          if (user.pendingDegrees.isNotEmpty) ...[
            const SizedBox(height: 12),
            _DegreeRequestsCard(user: user, store: store),
          ],
          const SizedBox(height: 12),
          ProfileDetailsCard(user: user, showPrivate: true),
          if (user.documents.isNotEmpty) ...[
            const SizedBox(height: 12),
            UserDocumentsSection(userId: user.id, documents: user.documents),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Pengajuan gelar baru dari anggota: admin/staff menyetujui (gelar tampil
/// di profil & CV) atau menolak.
class _DegreeRequestsCard extends StatelessWidget {
  const _DegreeRequestsCard({required this.user, required this.store});

  final PortalUser user;
  final PortalStore store;

  Future<void> _review(
    BuildContext context,
    String degree, {
    required bool approve,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          approve ? 'Setujui gelar $degree?' : 'Tolak gelar $degree?',
        ),
        content: Text(
          approve
              ? 'Pastikan ijazah ${user.name} sudah dicek. Gelar akan tampil '
                    'di profil dan CV-nya.'
              : '${user.name} akan diberi tahu bahwa pengajuannya ditolak.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(approve ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    store.reviewDegree(user.id, degree, approve: approve);
    showPortalSnackBar(
      context,
      approve ? 'Gelar $degree disetujui.' : 'Pengajuan gelar $degree ditolak.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('member-degree-requests'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pengajuan gelar baru', style: headingStyle(15)),
          const SizedBox(height: 2),
          Text(
            user.degrees.isEmpty
                ? 'Belum ada gelar tercatat.'
                : 'Gelar saat ini: ${user.degrees.join(', ')}',
            style: bodyMutedStyle(size: 12.5),
          ),
          const SizedBox(height: 10),
          for (final degree in user.pendingDegrees)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    degree,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  FilledButton.icon(
                    key: Key('degree-approve-$degree'),
                    onPressed: () => _review(context, degree, approve: true),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Setujui'),
                  ),
                  OutlinedButton(
                    key: Key('degree-reject-$degree'),
                    onPressed: () => _review(context, degree, approve: false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: const BorderSide(color: AppColors.danger),
                    ),
                    child: const Text('Tolak'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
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
  late final _birthPlace = TextEditingController(text: widget.user.birthPlace);
  late final _city = TextEditingController(text: widget.user.city);
  late final _major = TextEditingController(text: widget.user.major);
  late final _gradYear = TextEditingController(
    text: widget.user.graduationYear,
  );
  late final _degrees = TextEditingController(
    text: widget.user.degrees.join(', '),
  );
  late String? _level = educationLevels.contains(widget.user.educationLevel)
      ? widget.user.educationLevel
      : null;
  late StudyStatus? _studyStatus = widget.user.effectiveStudyStatus;
  late UserRole _role = widget.user.role;
  String? _contactError;

  @override
  void dispose() {
    for (final c in [
      _name,
      _email,
      _phone,
      _university,
      _birthPlace,
      _city,
      _major,
      _gradYear,
      _degrees,
    ]) {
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
        birthPlace: _birthPlace.text.trim(),
        city: _city.text.trim(),
        educationLevel: _level ?? widget.user.educationLevel,
        major: _major.text.trim(),
        studyStatus: _studyStatus,
        graduationYear: _gradYear.text.trim(),
        degrees: splitDegrees(_degrees.text),
        // Gelar yang kini tercatat tidak perlu lagi menunggu verifikasi.
        pendingDegrees: [
          for (final d in widget.user.pendingDegrees)
            if (!splitDegrees(
              _degrees.text,
            ).any((x) => x.toLowerCase() == d.toLowerCase()))
              d,
        ],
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
              Text('Edit data anggota', style: headingStyle(19)),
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
                decoration: const InputDecoration(labelText: 'Universitas'),
              ),
              TextFormField(
                controller: _birthPlace,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Tempat lahir'),
              ),
              TextFormField(
                controller: _city,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Domisili (kota/kabupaten)',
                ),
              ),
              const SizedBox(height: 8),
              Text('Status pendidikan', style: bodyMutedStyle(size: 12)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                children: [
                  for (final s in StudyStatus.values)
                    ChoiceChip(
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
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _level,
                decoration: const InputDecoration(
                  labelText: 'Pendidikan terakhir',
                ),
                items: [
                  for (final l in educationLevels)
                    DropdownMenuItem(value: l, child: Text(l)),
                ],
                onChanged: (v) => setState(() => _level = v),
              ),
              TextFormField(
                controller: _major,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Jurusan'),
              ),
              TextFormField(
                controller: _gradYear,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _studyStatus == StudyStatus.sedangKuliah
                      ? 'Perkiraan tahun lulus (opsional)'
                      : 'Tahun lulus',
                ),
              ),
              TextFormField(
                key: const Key('edit-user-degrees'),
                controller: _degrees,
                decoration: const InputDecoration(
                  labelText: 'Gelar akademik',
                  helperText: 'Pisahkan dengan koma, mis. S.Kom., S.E.',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                key: const Key('edit-user-role'),
                initialValue: _role,
                decoration: InputDecoration(
                  labelText: 'Peran',
                  helperText: widget.isSelf
                      ? 'Anda tidak bisa mengubah peran akun sendiri'
                      : 'Staff: pantau akun, verifikasi pendaftar, kelola postingan',
                ),
                items: [
                  for (final r in UserRole.values)
                    DropdownMenuItem(value: r, child: Text(r.label)),
                ],
                onChanged: widget.isSelf
                    ? null
                    : (v) => setState(() => _role = v!),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _save,
                style: FilledButton.styleFrom(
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

/// Dialog tolak pendaftaran: pilih data yang kurang / salah + catatan.
class _RejectRegistrationDialog extends StatefulWidget {
  const _RejectRegistrationDialog({required this.name});

  final String name;

  @override
  State<_RejectRegistrationDialog> createState() =>
      _RejectRegistrationDialogState();
}

class _RejectRegistrationDialogState extends State<_RejectRegistrationDialog> {
  final _selected = <String>{};
  final _note = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    if (_selected.isEmpty && _note.text.trim().isEmpty) {
      setState(() => _error = 'Pilih minimal satu data atau tulis catatan.');
      return;
    }
    Navigator.pop(context, (
      [
        for (final k in registrationIssueLabels.keys)
          if (_selected.contains(k)) k,
      ],
      _note.text.trim(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Tolak pendaftaran ${widget.name}?'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tandai data yang kurang / salah. Pendaftar akan melihatnya, '
                'memperbaiki, lalu mengajukan ulang.',
                style: bodyMutedStyle(size: 13),
              ),
              const SizedBox(height: 8),
              for (final entry in registrationIssueLabels.entries)
                CheckboxListTile(
                  key: Key('reject-issue-${entry.key}'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _selected.contains(entry.key),
                  title: Text(entry.value),
                  onChanged: (v) => setState(() {
                    _error = null;
                    if (v ?? false) {
                      _selected.add(entry.key);
                    } else {
                      _selected.remove(entry.key);
                    }
                  }),
                ),
              const SizedBox(height: 8),
              TextField(
                key: const Key('reject-note'),
                controller: _note,
                maxLines: 3,
                maxLength: 600,
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                decoration: InputDecoration(
                  labelText: 'Catatan untuk pendaftar',
                  hintText:
                      'mis. NIK kurang 1 digit, nama kampus belum lengkap',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                ),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger, fontSize: 12),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('reject-submit'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: _submit,
          child: const Text('Tolak pendaftaran'),
        ),
      ],
    );
  }
}

/// Ringkasan alasan penolakan untuk staff (pendaftar sedang memperbaiki).
class _ReviewNotesCard extends StatelessWidget {
  const _ReviewNotesCard({required this.user});

  final PortalUser user;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pendaftaran ditolak — menunggu perbaikan dari pendaftar',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.danger,
            ),
          ),
          if (user.reviewIssues.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in user.reviewIssues)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(registrationIssueLabels[k] ?? k),
                  ),
              ],
            ),
          ],
          if (user.reviewNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(user.reviewNote, style: const TextStyle(fontSize: 13.5)),
          ],
        ],
      ),
    );
  }
}
