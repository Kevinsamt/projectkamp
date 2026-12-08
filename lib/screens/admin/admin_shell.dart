import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/account_settings_page.dart';
import 'package:sambung_app/screens/admin/admin_applications_tab.dart';
import 'package:sambung_app/screens/admin/admin_jobs_tab.dart';
import 'package:sambung_app/screens/admin/admin_posts_tab.dart';
import 'package:sambung_app/screens/admin/admin_upload_page.dart';
import 'package:sambung_app/screens/admin/admin_users_tab.dart';
import 'package:sambung_app/screens/admin/support_inbox_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

enum _Page { dashboard, jobs, applications, posts, members, support }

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
      if (isAdmin) _Page.applications,
      _Page.posts,
      _Page.members,
      _Page.support,
    ];
    final index = pages.indexOf(_page).clamp(0, pages.length - 1);

    Widget body(_Page page) => switch (page) {
      _Page.dashboard => _Dashboard(
        onNavigate: (p) => setState(() => _page = p),
      ),
      _Page.jobs => const AdminJobsTab(),
      _Page.applications => const AdminApplicationsTab(),
      _Page.posts => const AdminPostsTab(),
      _Page.members => const AdminUsersTab(),
      _Page.support => SupportInboxPage(
        channel: isAdmin ? SupportChannel.admin : SupportChannel.staff,
      ),
    };

    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    ({IconData icon, IconData selected, String label, int count}) navMeta(
      _Page page,
    ) => switch (page) {
      _Page.dashboard => (
        icon: Icons.dashboard_outlined,
        selected: Icons.dashboard_rounded,
        label: 'Dasbor',
        count: 0,
      ),
      _Page.jobs => (
        icon: Icons.work_outline_rounded,
        selected: Icons.work_rounded,
        label: 'Lowongan',
        count: 0,
      ),
      _Page.applications => (
        icon: Icons.description_outlined,
        selected: Icons.description_rounded,
        label: 'Lamaran',
        count: 0,
      ),
      _Page.posts => (
        icon: Icons.forum_outlined,
        selected: Icons.forum_rounded,
        label: 'Postingan',
        count: reportedPosts,
      ),
      _Page.members => (
        icon: Icons.group_outlined,
        selected: Icons.group_rounded,
        label: 'Anggota',
        count: pendingMembers,
      ),
      _Page.support => (
        icon: Icons.support_agent_outlined,
        selected: Icons.support_agent_rounded,
        label: 'Chat Admin',
        count: 0,
      ),
    };

    NavigationDestination destination(_Page page) {
      final meta = navMeta(page);
      return NavigationDestination(
        icon: Badge(
          isLabelVisible: meta.count > 0,
          label: Text('${meta.count}'),
          child: Icon(meta.icon),
        ),
        selectedIcon: Badge(
          isLabelVisible: meta.count > 0,
          label: Text('${meta.count}'),
          child: Icon(meta.selected),
        ),
        label: meta.label,
      );
    }

    final stack = IndexedStack(
      index: index,
      children: [for (final p in pages) body(p)],
    );

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PortalTopBar(
              initials: store.currentUser?.initials ?? '?',
              onAvatarTap: () => _openAccountMenu(context),
            ),
            Expanded(
              child: isDesktop
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          width: 232,
                          decoration: const BoxDecoration(
                            color: AppColors.surface,
                            border: Border(
                              right: BorderSide(color: AppColors.border),
                            ),
                          ),
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                child: Text(
                                  'PANEL ${store.currentUser?.role.label.toUpperCase() ?? ''}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (var i = 0; i < pages.length; i++) ...[
                                _SidebarNavItem(
                                  icon: index == i
                                      ? navMeta(pages[i]).selected
                                      : navMeta(pages[i]).icon,
                                  label: navMeta(pages[i]).label,
                                  count: navMeta(pages[i]).count,
                                  selected: index == i,
                                  onTap: () => setState(() => _page = pages[i]),
                                ),
                                const SizedBox(height: 4),
                              ],
                              const Spacer(),
                              const Divider(
                                height: 1,
                                color: AppColors.divider,
                              ),
                              const SizedBox(height: 10),
                              ListTile(
                                dense: true,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.control,
                                  ),
                                ),
                                leading: const Icon(
                                  Icons.settings_outlined,
                                  size: 19,
                                  color: AppColors.textSecondary,
                                ),
                                title: const Text(
                                  'Pengaturan akun',
                                  style: TextStyle(fontSize: 13),
                                ),
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => const AccountSettingsPage(),
                                  ),
                                ),
                              ),
                              ListTile(
                                dense: true,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.control,
                                  ),
                                ),
                                leading: const Icon(
                                  Icons.logout_rounded,
                                  size: 19,
                                  color: AppColors.danger,
                                ),
                                title: const Text(
                                  'Keluar',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.danger,
                                  ),
                                ),
                                onTap: () => _confirmLogout(context),
                              ),
                            ],
                          ),
                        ),
                        Expanded(child: stack),
                      ],
                    )
                  : stack,
            ),
          ],
        ),
      ),
      bottomNavigationBar: isDesktop
          ? null
          : NavigationBar(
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
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: 960,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 28 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 28 : 16,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                crossAxisCount: isDesktop ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: isDesktop ? 1.45 : 1.6,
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
              const SizedBox(height: 22),
              Text('Aksi cepat', style: headingStyle(16)),
              const SizedBox(height: 10),
              Container(
                decoration: portalCardDecoration(),
                child: Column(
                  children: [
                    _QuickAction(
                      icon: Icons.manage_accounts_rounded,
                      title: 'Pantau akun',
                      subtitle:
                          'Verifikasi pendaftar, lihat profil, batasi akun',
                      onTap: () => onNavigate(_Page.members),
                    ),
                    const Divider(height: 1, color: AppColors.divider),
                    _QuickAction(
                      icon: Icons.forum_rounded,
                      title: 'Kelola postingan',
                      subtitle: user.isAdmin
                          ? 'Tinjau laporan & hapus postingan yang tidak relevan'
                          : 'Hapus postingan yang tidak relevan',
                      onTap: () => onNavigate(_Page.posts),
                    ),
                    if (user.isAdmin) ...[
                      const Divider(height: 1, color: AppColors.divider),
                      _QuickAction(
                        icon: Icons.post_add_rounded,
                        title: 'Unggah lowongan',
                        subtitle: 'Langsung tayang sebagai lowongan resmi',
                        onTap: () => openAdminPostJob(context),
                      ),
                      const Divider(height: 1, color: AppColors.divider),
                      _QuickAction(
                        icon: Icons.upload_file_rounded,
                        title: 'Upload data anggota',
                        subtitle: 'Impor daftar anggota PAMAS (CSV)',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AdminUploadPage(),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SidebarNavItem extends StatelessWidget {
  const _SidebarNavItem({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.brand : AppColors.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandSoft : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.brand : AppColors.textPrimary,
                ),
              ),
            ),
            if (count > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
          ],
        ),
      ),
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
    return Material(
      color: Colors.transparent,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.brandSoft,
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          child: Icon(icon, color: AppColors.brand, size: 19),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(subtitle, style: bodyMutedStyle(size: 12)),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}
