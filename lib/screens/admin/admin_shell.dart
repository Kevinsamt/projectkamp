import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/account_settings_page.dart';
import 'package:sambung_app/screens/admin/admin_jobs_tab.dart';
import 'package:sambung_app/screens/admin/admin_posts_tab.dart';
import 'package:sambung_app/screens/admin/admin_upload_page.dart';
import 'package:sambung_app/screens/admin/admin_users_tab.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

enum _Page { dashboard, jobs, posts, members }

/// Panel pengelola PAMAS (masuk lewat OTP): pantau semua akun, kelola
/// postingan anggota, dan (khusus admin) unggah lowongan resmi.
///
/// - Staff: verifikasi pendaftar, hapus postingan yang tidak relevan.
/// - Admin: semua akses staff + unggah/kelola lowongan, atur peran,
///   batasi/blokir akun, upload data anggota.
class AdminShell extends StatefulWidget {
  const AdminShell({required this.onLogout, super.key});

  final VoidCallback onLogout;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  _Page _page = _Page.dashboard;
  bool _syncedOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_syncedOnce) {
      _syncedOnce = true;
      PortalScope.read(context).refreshUsersFromServer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final isAdmin = store.currentUser?.isAdmin ?? false;
    final pendingMembers = store.users
        .where((u) => u.status == AccountStatus.pending)
        .length;
    // Kosong untuk staff: laporan hanya untuk admin.
    final reportedPosts = store.pendingReportsByPost.length;

    // Lowongan hanya dikelola admin, jadi tab-nya tidak tampil untuk staff.
    final pages = [
      _Page.dashboard,
      if (isAdmin) _Page.jobs,
      _Page.posts,
      _Page.members,
    ];
    final index = pages.indexOf(_page).clamp(0, pages.length - 1);

    Widget body(_Page page) => switch (page) {
      _Page.dashboard => _Dashboard(
        onNavigate: (p) => setState(() => _page = p),
      ),
      _Page.jobs => const AdminJobsTab(),
      _Page.posts => const AdminPostsTab(),
      _Page.members => const AdminUsersTab(),
    };

    NavigationDestination destination(_Page page) {
      final (icon, selected, label, count) = switch (page) {
        _Page.dashboard => (
          Icons.dashboard_outlined,
          Icons.dashboard_rounded,
          'Dasbor',
          0,
        ),
        _Page.jobs => (
          Icons.work_outline_rounded,
          Icons.work_rounded,
          'Lowongan',
          0,
        ),
        _Page.posts => (
          Icons.forum_outlined,
          Icons.forum_rounded,
          'Postingan',
          reportedPosts,
        ),
        _Page.members => (
          Icons.group_outlined,
          Icons.group_rounded,
          'Anggota',
          pendingMembers,
        ),
      };
      return NavigationDestination(
        icon: Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          child: Icon(icon),
        ),
        selectedIcon: Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          child: Icon(selected),
        ),
        label: label,
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PortalTopBar(
              initials: store.currentUser?.initials ?? '?',
              onAvatarTap: () => _openAccountMenu(context),
            ),
            Expanded(
              child: IndexedStack(
                index: index,
                children: [for (final p in pages) body(p)],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.brandSoft,
        onDestinationSelected: (i) => setState(() => _page = pages[i]),
        destinations: [for (final p in pages) destination(p)],
      ),
    );
  }

  /// Menu akun dari avatar: identitas, Pengaturan akun, Keluar.
  Future<void> _openAccountMenu(BuildContext context) async {
    final user = PortalScope.read(context).currentUser;
    if (user == null) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(user.name, style: headingStyle(16)),
              subtitle: Text('${user.role.label} · ${user.email}'),
            ),
            const Divider(height: 1, color: AppColors.divider),
            ListTile(
              key: const Key('panel-account-settings'),
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Pengaturan akun'),
              onTap: () => Navigator.pop(context, 'settings'),
            ),
            ListTile(
              leading: const Icon(
                Icons.logout_rounded,
                color: AppColors.danger,
              ),
              title: const Text(
                'Keluar',
                style: TextStyle(color: AppColors.danger),
              ),
              onTap: () => Navigator.pop(context, 'logout'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted) return;
    if (choice == 'settings') {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AccountSettingsPage()),
      );
    } else if (choice == 'logout') {
      await _confirmLogout(context);
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari panel?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ok == true) widget.onLogout();
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.onNavigate});

  final ValueChanged<_Page> onNavigate;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser!;
    final members = store.users.where((u) => u.role == UserRole.anggota);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Text('Panel ${user.role.label} PAMAS', style: headingStyle(24)),
        const SizedBox(height: 4),
        Text(
          user.isAdmin
              ? 'Pantau semua akun, kelola postingan anggota, dan unggah '
                    'lowongan resmi.'
              : 'Pantau akun, verifikasi pendaftar, dan kelola postingan '
                    'anggota.',
          style: bodyMutedStyle(size: 13),
        ),
        const SizedBox(height: 18),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            _StatCard(
              label: 'Anggota aktif',
              value: members
                  .where((u) => u.status == AccountStatus.active)
                  .length,
              icon: Icons.group_rounded,
              color: AppColors.emerald,
              onTap: () => onNavigate(_Page.members),
            ),
            _StatCard(
              label: 'Pendaftar menunggu',
              value: members
                  .where((u) => u.status == AccountStatus.pending)
                  .length,
              icon: Icons.person_add_alt_1_rounded,
              color: AppColors.amber,
              onTap: () => onNavigate(_Page.members),
            ),
            if (user.isAdmin)
              _StatCard(
                label: 'Postingan dilaporkan',
                value: store.pendingReportsByPost.length,
                icon: Icons.flag_rounded,
                color: AppColors.brand,
                onTap: () => onNavigate(_Page.posts),
              )
            else
              _StatCard(
                label: 'Postingan',
                value: store.posts.length,
                icon: Icons.forum_rounded,
                color: AppColors.blue,
                onTap: () => onNavigate(_Page.posts),
              ),
            _StatCard(
              label: 'Lowongan resmi',
              value: store.jobs.length,
              icon: Icons.work_rounded,
              color: AppColors.brand,
              onTap: user.isAdmin ? () => onNavigate(_Page.jobs) : null,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('Aksi cepat', style: headingStyle(16)),
        const SizedBox(height: 10),
        _QuickAction(
          icon: Icons.manage_accounts_rounded,
          title: 'Pantau akun',
          subtitle: 'Verifikasi pendaftar, lihat profil, batasi akun',
          onTap: () => onNavigate(_Page.members),
        ),
        _QuickAction(
          icon: Icons.forum_rounded,
          title: 'Kelola postingan',
          subtitle: user.isAdmin
              ? 'Tinjau laporan & hapus postingan yang tidak relevan'
              : 'Hapus postingan yang tidak relevan',
          onTap: () => onNavigate(_Page.posts),
        ),
        if (user.isAdmin) ...[
          _QuickAction(
            icon: Icons.post_add_rounded,
            title: 'Unggah lowongan',
            subtitle: 'Langsung tayang sebagai lowongan resmi',
            onTap: () => openAdminPostJob(context),
          ),
          _QuickAction(
            icon: Icons.upload_file_rounded,
            title: 'Upload data anggota',
            subtitle: 'Impor daftar anggota PAMAS (CSV)',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AdminUploadPage()),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 22),
            Text('$value', style: headingStyle(22)),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: bodyMutedStyle(size: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: const BorderSide(color: AppColors.border),
        ),
        child: ListTile(
          onTap: onTap,
          leading: Icon(icon, color: AppColors.brand),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          subtitle: Text(subtitle, style: bodyMutedStyle(size: 12)),
          trailing: const Icon(
            Icons.chevron_right_rounded,
            color: AppColors.textMuted,
          ),
        ),
      ),
    );
  }
}
