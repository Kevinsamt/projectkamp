import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/account_settings_page.dart';
import 'package:sambung_app/screens/admin/admin_companies_page.dart';
import 'package:sambung_app/screens/admin/admin_cancellations_page.dart';
import 'package:sambung_app/screens/admin/admin_chat_tab.dart';
import 'package:sambung_app/screens/admin/admin_logs_page.dart';
import 'package:sambung_app/screens/admin/admin_jobs_tab.dart';
import 'package:sambung_app/screens/admin/admin_posts_tab.dart';
import 'package:sambung_app/screens/admin/admin_trainings_tab.dart';
import 'package:sambung_app/screens/admin/admin_upload_page.dart';
import 'package:sambung_app/screens/admin/applicants_page.dart';
import 'package:sambung_app/screens/admin/admin_users_tab.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

enum _Page { dashboard, jobs, trainings, posts, members, chat }

/// Panel pengelola PAMAS (masuk lewat OTP): pantau semua akun, kelola
/// postingan anggota, dan unggah lowongan resmi.
///
/// Staff dan Admin memiliki akses penuh yang sama terhadap pengelolaan
/// anggota, postingan, dan lowongan resmi (staff tidak bisa mengubah/menghapus
/// akun Admin).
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
    final pendingMembers = store.users
        .where(
          (u) =>
              u.role == UserRole.anggota && u.status == AccountStatus.pending,
        )
        .length;
    final reportedPosts = store.pendingReportsByPost.length;
    final unreadChats = store.unreadChatCount;
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    final pages = [
      _Page.dashboard,
      _Page.jobs,
      _Page.trainings,
      _Page.posts,
      _Page.members,
      _Page.chat,
    ];
    final mobilePages = [_Page.dashboard, _Page.jobs, _Page.members];
    final index = pages.indexOf(_page).clamp(0, pages.length - 1);
    final mobileIndex = mobilePages.indexOf(_page);
    final safeMobileIndex = mobileIndex < 0 ? 0 : mobileIndex;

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
      _Page.trainings => (
        icon: Icons.menu_book_outlined,
        selected: Icons.menu_book_rounded,
        label: 'Pelatihan',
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
      _Page.chat => (
        icon: Icons.support_agent_outlined,
        selected: Icons.support_agent_rounded,
        label: 'Chat CS',
        count: unreadChats,
      ),
    };

    late Widget Function(_Page) body;

    void openPage(_Page p) {
      if (isDesktop || mobilePages.contains(p)) {
        setState(() => _page = p);
        return;
      }
      final meta = navMeta(p);
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              title: Text(meta.label, style: headingStyle(18)),
              bottom: const PreferredSize(
                preferredSize: Size.fromHeight(1),
                child: Divider(height: 1, color: AppColors.divider),
              ),
            ),
            body: body(p),
          ),
        ),
      );
    }

    body = (_Page page) => switch (page) {
      _Page.dashboard => _Dashboard(
        onNavigate: openPage,
        reportedPosts: reportedPosts,
        unreadChats: unreadChats,
      ),
      _Page.jobs => const AdminJobsTab(),
      _Page.trainings => const AdminTrainingsTab(),
      _Page.posts => const AdminPostsTab(),
      _Page.members => const AdminUsersTab(),
      _Page.chat => const AdminChatTab(),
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
          : Container(
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: NavigationBar(
                selectedIndex: safeMobileIndex,
                backgroundColor: AppColors.surface,
                elevation: 0,
                indicatorColor: AppColors.brandSoft,
                onDestinationSelected: (i) =>
                    setState(() => _page = mobilePages[i]),
                destinations: [for (final p in mobilePages) destination(p)],
              ),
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
  const _Dashboard({
    required this.onNavigate,
    required this.reportedPosts,
    required this.unreadChats,
  });

  final ValueChanged<_Page> onNavigate;
  final int reportedPosts;
  final int unreadChats;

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
              Container(
                padding: EdgeInsets.all(isDesktop ? 24 : 18),
                decoration: portalHeroDecoration(),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned(
                      right: -28,
                      top: -28,
                      child: Container(
                        width: 130,
                        height: 130,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Panel ${user.role.label} PAMAS',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Halo, ${user.name.split(' ').first}',
                          style: const TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Pantau anggota, kelola lowongan resmi, kelas pelatihan, dan moderasi feed.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Color(0xE6FFFFFF),
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.icon(
                              onPressed: () => openAdminPostJob(context),
                              icon: const Icon(Icons.add_rounded, size: 17),
                              label: const Text('Unggah Lowongan'),
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.brand,
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: () => onNavigate(_Page.trainings),
                              icon: const Icon(
                                Icons.menu_book_rounded,
                                size: 16,
                              ),
                              label: Text(
                                'Pelatihan (${store.trainings.length})',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.45),
                                ),
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              GridView.count(
                crossAxisCount: isDesktop ? 4 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: isDesktop ? 1.35 : 1.36,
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
                  _StatCard(
                    label: 'Postingan dilaporkan',
                    value: store.pendingReportsByPost.length,
                    icon: Icons.flag_rounded,
                    color: AppColors.brand,
                    onTap: () => onNavigate(_Page.posts),
                  ),
                  _StatCard(
                    label: 'Lowongan resmi',
                    value: store.jobs.length,
                    icon: Icons.work_rounded,
                    color: AppColors.blue,
                    onTap: () => onNavigate(_Page.jobs),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _AdminShortcutStrip(
                onNavigate: onNavigate,
                reportedPosts: reportedPosts,
                unreadChats: unreadChats,
              ),
              const SizedBox(height: 20),
              Text('Aksi cepat', style: headingStyle(16)),
              const SizedBox(height: 10),

              // Grup 1 — Anggota & komunitas.
              _ActionGroup(
                title: 'Anggota & Komunitas',
                icon: Icons.groups_rounded,
                actions: [
                  _QuickAction(
                    icon: Icons.manage_accounts_rounded,
                    color: AppColors.emerald,
                    title: 'Pantau akun',
                    subtitle: 'Verifikasi pendaftar, lihat profil, batasi akun',
                    onTap: () => onNavigate(_Page.members),
                  ),
                  _QuickAction(
                    icon: Icons.support_agent_rounded,
                    color: AppColors.brand,
                    title: 'Chat CS ($unreadChats belum dibaca)',
                    subtitle: 'Terima atau balas pesan bantuan anggota',
                    onTap: () => onNavigate(_Page.chat),
                  ),
                  _QuickAction(
                    icon: Icons.upload_file_rounded,
                    color: AppColors.emerald,
                    title: 'Upload data anggota',
                    subtitle: 'Impor daftar anggota PAMAS (CSV)',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminUploadPage(),
                      ),
                    ),
                  ),
                  _QuickAction(
                    icon: Icons.forum_rounded,
                    color: AppColors.blue,
                    title: 'Kelola postingan',
                    subtitle:
                        'Tinjau laporan & hapus postingan yang tidak relevan',
                    onTap: () => onNavigate(_Page.posts),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Grup 2 — Karier & lowongan.
              _ActionGroup(
                title: 'Karier & Lowongan',
                icon: Icons.work_rounded,
                actions: [
                  _QuickAction(
                    icon: Icons.post_add_rounded,
                    color: AppColors.brand,
                    title: 'Unggah lowongan',
                    subtitle: 'Langsung tayang sebagai lowongan resmi',
                    onTap: () => openAdminPostJob(context),
                  ),
                  _QuickAction(
                    icon: Icons.business_rounded,
                    color: AppColors.blue,
                    title: 'Kelola perusahaan (MoU)',
                    subtitle:
                        'Tambah & edit profil PT mitra (${store.companies.length} terdaftar)',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminCompaniesPage(),
                      ),
                    ),
                  ),
                  _QuickAction(
                    icon: Icons.assignment_ind_rounded,
                    color: AppColors.purple,
                    title: 'Pelamar lowongan',
                    subtitle: 'Lihat pelamar per lowongan & ubah statusnya',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ApplicantsPage(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Grup 3 — Pelatihan.
              _ActionGroup(
                title: 'Pelatihan',
                icon: Icons.menu_book_rounded,
                actions: [
                  _QuickAction(
                    icon: Icons.menu_book_rounded,
                    color: AppColors.amber,
                    title: 'Kelola kelas pelatihan',
                    subtitle:
                        'Tambah, ubah, atau hapus kelas kompetensi PAMAS (${store.trainings.length} aktif)',
                    onTap: () => onNavigate(_Page.trainings),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Grup 4 — Pemantauan & log.
              _ActionGroup(
                title: 'Pemantauan & Log',
                icon: Icons.insights_rounded,
                actions: [
                  _QuickAction(
                    icon: Icons.cancel_schedule_send_rounded,
                    color: AppColors.amber,
                    title: 'Pembatalan (${store.cancellations.length})',
                    subtitle: 'Alasan batal lamaran & pelatihan dari anggota',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminCancellationsPage(),
                      ),
                    ),
                  ),
                  _QuickAction(
                    icon: Icons.history_rounded,
                    color: AppColors.blue,
                    title: 'Log aktivitas',
                    subtitle:
                        'Riwayat login, logout, ubah sandi/WA/email & aktivitas',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AdminLogsPage(),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AdminShortcutStrip extends StatelessWidget {
  const _AdminShortcutStrip({
    required this.onNavigate,
    required this.reportedPosts,
    required this.unreadChats,
  });

  final ValueChanged<_Page> onNavigate;
  final int reportedPosts;
  final int unreadChats;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        page: _Page.trainings,
        icon: Icons.menu_book_rounded,
        label: 'Pelatihan',
        badge: 0,
        color: AppColors.amber,
        bg: AppColors.amberSoft,
      ),
      (
        page: _Page.posts,
        icon: Icons.forum_rounded,
        label: 'Postingan',
        badge: reportedPosts,
        color: AppColors.blue,
        bg: AppColors.blueSoft,
      ),
      (
        page: _Page.chat,
        icon: Icons.support_agent_rounded,
        label: 'Chat CS',
        badge: unreadChats,
        color: AppColors.brand,
        bg: AppColors.brandSoft,
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () => onNavigate(items[i].page),
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                decoration: portalCardDecoration(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Badge(
                      isLabelVisible: items[i].badge > 0,
                      label: Text('${items[i].badge}'),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: items[i].bg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          items[i].icon,
                          size: 20,
                          color: items[i].color,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      items[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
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
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.brandBorder : Colors.transparent,
          ),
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
        decoration: portalCardDecoration(elevated: true),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, color: color, size: 20),
                ),
                const Spacer(),
                const Icon(
                  Icons.north_east_rounded,
                  size: 15,
                  color: AppColors.textMuted,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$value', style: headingStyle(24)),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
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

/// Satu "folder panel" berisi judul grup + daftar aksi di dalam kartu.
class _ActionGroup extends StatelessWidget {
  const _ActionGroup({
    required this.title,
    required this.icon,
    required this.actions,
  });

  final String title;
  final IconData icon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < actions.length; i++) {
      if (i > 0) {
        rows.add(const Divider(height: 1, color: AppColors.divider));
      }
      rows.add(actions[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Row(
            children: [
              Icon(icon, size: 16, color: AppColors.textMuted),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: portalCardDecoration(elevated: true),
          child: Column(children: rows),
        ),
      ],
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        onTap: onTap,
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withValues(alpha: 0.22)),
          ),
          child: Icon(icon, color: color, size: 21),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Text(subtitle, style: bodyMutedStyle(size: 12)),
        trailing: Container(
          width: 28,
          height: 28,
          decoration: const BoxDecoration(
            color: AppColors.surfaceMuted,
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
