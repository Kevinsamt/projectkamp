import 'package:flutter/material.dart';
import 'package:sambung_app/screens/admin/admin_jobs_tab.dart';
import 'package:sambung_app/screens/admin/admin_posts_tab.dart';
import 'package:sambung_app/screens/admin/admin_upload_page.dart';
import 'package:sambung_app/screens/admin/admin_users_tab.dart';
import 'package:sambung_app/screens/admin/admin_verification_tab.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Panel admin PAMAS (aplikasi perantara): verifikasi & posting lowongan,
/// kelola pengguna, dan upload data anggota. Hanya bisa diakses setelah login
/// OTP WhatsApp/Gmail dengan akun berperan admin.
class AdminShell extends StatefulWidget {
  const AdminShell({required this.onLogout, super.key});

  final VoidCallback onLogout;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final pendingCount = store.pendingJobs.length;
    final pages = [
      _AdminDashboard(onNavigate: (i) => setState(() => _index = i)),
      const AdminVerificationTab(),
      const AdminJobsTab(),
      const AdminUsersTab(),
      const AdminPostsTab(),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            PortalTopBar(
              initials: store.currentUser?.initials ?? 'AD',
              onAvatarTap: () => _confirmLogout(context),
            ),
            Expanded(
              child: IndexedStack(index: _index, children: pages),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.sageSoft,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Dasbor',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingCount > 0,
              label: Text('$pendingCount'),
              child: const Icon(Icons.fact_check_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: pendingCount > 0,
              label: Text('$pendingCount'),
              child: const Icon(Icons.fact_check_rounded),
            ),
            label: 'Verifikasi',
          ),
          const NavigationDestination(
            icon: Icon(Icons.work_outline_rounded),
            selectedIcon: Icon(Icons.work_rounded),
            label: 'Lowongan',
          ),
          const NavigationDestination(
            icon: Icon(Icons.group_outlined),
            selectedIcon: Icon(Icons.group_rounded),
            label: 'Pengguna',
          ),
          const NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum_rounded),
            label: 'Postingan',
          ),
        ],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari panel admin?'),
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

class _AdminDashboard extends StatelessWidget {
  const _AdminDashboard({required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    final members = store.users.where((u) => !u.isAdmin).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      children: [
        Text('Panel Admin PAMAS', style: headingStyle(24)),
        const SizedBox(height: 4),
        Text(
          'Masuk sebagai ${user?.name ?? '-'} · terverifikasi OTP',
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
              label: 'Menunggu verifikasi',
              value: store.pendingJobs.length,
              icon: Icons.hourglass_top_rounded,
              color: AppColors.amber,
              onTap: () => onNavigate(1),
            ),
            _StatCard(
              label: 'Lowongan tayang',
              value: store.approvedJobs.length,
              icon: Icons.work_rounded,
              color: AppColors.emerald,
              onTap: () => onNavigate(2),
            ),
            _StatCard(
              label: 'Anggota terdaftar',
              value: members.length,
              icon: Icons.group_rounded,
              color: AppColors.blue,
              onTap: () => onNavigate(3),
            ),
            _StatCard(
              label: 'Akun nonaktif',
              value: members.where((u) => !u.isActive).length,
              icon: Icons.person_off_rounded,
              color: const Color(0xFFDC2626),
              onTap: () => onNavigate(3),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('Aksi cepat', style: headingStyle(16)),
        const SizedBox(height: 10),
        _QuickAction(
          icon: Icons.fact_check_rounded,
          title: 'Verifikasi lowongan',
          subtitle: 'Setujui atau tolak lowongan yang diajukan anggota',
          onTap: () => onNavigate(1),
        ),
        _QuickAction(
          icon: Icons.post_add_rounded,
          title: 'Posting lowongan baru',
          subtitle: 'Lowongan dari admin langsung tayang',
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
        _QuickAction(
          icon: Icons.campaign_rounded,
          title: 'Moderasi postingan',
          subtitle: 'Buat pengumuman atau hapus postingan yang melanggar',
          onTap: () => onNavigate(4),
        ),
        _QuickAction(
          icon: Icons.manage_accounts_rounded,
          title: 'Edit pengguna',
          subtitle: 'Ubah data, peran, atau nonaktifkan akun',
          onTap: () => onNavigate(3),
        ),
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
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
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
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border),
        ),
        child: ListTile(
          onTap: onTap,
          leading: Icon(icon, color: AppColors.navy),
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
