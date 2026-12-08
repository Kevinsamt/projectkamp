import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/account_settings_page.dart';
import 'package:sambung_app/screens/profile_documents_page.dart';
import 'package:sambung_app/screens/profile_edit_page.dart';
import 'package:sambung_app/screens/saved_jobs_page.dart';
import 'package:sambung_app/screens/settings_page.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:sambung_app/widgets/profile_details.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({
    required this.user,
    required this.savedCount,
    required this.appliedCount,
    required this.onLogout,
    super.key,
  });

  final PortalUser user;
  final int savedCount;
  final int appliedCount;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    final palette = AppColors.of(context);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        PortalPageFrame(
          maxWidth: 820,
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 24 : 16,
            isDesktop ? 24 : 18,
            isDesktop ? 24 : 16,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Profil Alumni', style: palette.headingStyle(24)),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: portalCardDecoration(elevated: true),
                child: Row(
            children: [
              InitialsAvatar(
                name: user.name,
                avatarBytes: user.avatarBytes,
                size: 62,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.name,
                            style: palette.headingStyle(18),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (user.status == AccountStatus.active) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.verified_rounded,
                            size: 17,
                            color: AppColors.accent,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      user.isAdmin
                          ? 'Admin PAMAS'
                          : user.university.isEmpty
                          ? 'Anggota PAMAS'
                          : user.university,
                      style: palette.bodyMutedStyle(size: 12.5),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: switch (user.status) {
                          AccountStatus.active => palette.emeraldSoft,
                          AccountStatus.pending => palette.amberSoft,
                          _ => palette.tagBg,
                        },
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                      child: Text(
                        switch (user.status) {
                          AccountStatus.active => 'Terverifikasi',
                          AccountStatus.pending => 'Menunggu verifikasi staff',
                          AccountStatus.restricted => 'Akun dibatasi',
                          AccountStatus.banned => 'Diblokir',
                        },
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: switch (user.status) {
                            AccountStatus.active => AppColors.emerald,
                            AccountStatus.pending => AppColors.amber,
                            _ => palette.textSecondary,
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _ProfileMetricCard(
                label: 'Lowongan Disimpan',
                value: '$savedCount',
                icon: Icons.bookmark_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ProfileMetricCard(
                label: 'Lamaran Terkirim',
                value: '$appliedCount',
                icon: Icons.send_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ProfileDetailsCard(
          user: user,
          showUniversity: false,
          showPrivate: true,
        ),
        const SizedBox(height: 10),
        _ProfileMenuTile(
          icon: Icons.manage_accounts_outlined,
          title: 'Edit profil',
          subtitle: 'Foto, identitas, pendidikan, pengalaman, keahlian',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ProfileEditPage()),
          ),
        ),
        const SizedBox(height: 10),
        _ProfileMenuTile(
          icon: Icons.folder_open_outlined,
          title: 'Dokumen profil',
          subtitle: 'CV, SKCK, KTP, KK, dan sertifikat',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ProfileDocumentsPage(),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _ProfileMenuTile(
          icon: Icons.bookmark_outline_rounded,
          title: 'Lowongan tersimpan',
          subtitle: '$savedCount lowongan disimpan',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SavedJobsPage()),
          ),
        ),
        const SizedBox(height: 10),
        _ProfileMenuTile(
          icon: Icons.tune_rounded,
          title: 'Pengaturan',
          subtitle: 'Tema, pusat bantuan, informasi & legal',
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage())),
        ),
        const SizedBox(height: 10),
        _ProfileMenuTile(
          icon: Icons.settings_outlined,
          title: 'Pengaturan akun',
          subtitle: 'Email & WhatsApp, notifikasi, privasi, hapus akun',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AccountSettingsPage(),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _ProfileMenuTile(
          icon: Icons.description_outlined,
          title: 'CV & Portofolio',
          subtitle: '${user.documents.length} dokumen tersimpan',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ProfileDocumentsPage(),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _ProfileMenuTile(
          icon: Icons.workspace_premium_outlined,
          title: 'Sertifikat Pelatihan',
          subtitle:
              '${user.documents.where((d) => d.type == DocumentType.certificate).length} sertifikat diunggah',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const ProfileDocumentsPage(),
            ),
          ),
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: onLogout,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Keluar'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              backgroundColor: palette.surface,
              side: const BorderSide(color: Color(0xFFFECACA)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileMetricCard extends StatelessWidget {
  const _ProfileMetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: palette.sageSoft,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Icon(icon, size: 18, color: palette.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: palette.headingStyle(18)),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: palette.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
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
    final palette = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: palette.accent),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: palette.bodyMutedStyle(size: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: palette.textMuted),
          ],
        ),
      ),
    );
  }
}
