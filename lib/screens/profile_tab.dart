import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/account_settings_page.dart';
import 'package:sambung_app/screens/documents_page.dart';
import 'package:sambung_app/screens/edit_profile_page.dart';
import 'package:sambung_app/screens/cv_page.dart';
import 'package:sambung_app/screens/support_chat_page.dart';
import 'package:sambung_app/theme/app_colors.dart';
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
              Text('Profil Alumni', style: headingStyle(24)),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: portalCardDecoration(elevated: true),
                child: Row(
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        color: AppColors.brandSoft,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.brandBorder),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        user.initials,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.accent,
                        ),
                      ),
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
                                  style: headingStyle(18),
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
                            style: bodyMutedStyle(size: 12.5),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: switch (user.status) {
                                AccountStatus.active => AppColors.emeraldSoft,
                                AccountStatus.pending => AppColors.amberSoft,
                                _ => AppColors.tagBg,
                              },
                              borderRadius: BorderRadius.circular(
                                AppRadius.control,
                              ),
                            ),
                            child: Text(
                              switch (user.status) {
                                AccountStatus.active => 'Terverifikasi',
                                AccountStatus.pending =>
                                  'Menunggu verifikasi staff',
                                AccountStatus.restricted => 'Akun dibatasi',
                                AccountStatus.banned => 'Diblokir',
                              },
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: switch (user.status) {
                                  AccountStatus.active => AppColors.emerald,
                                  AccountStatus.pending => AppColors.amber,
                                  _ => AppColors.textSecondary,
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
                subtitle: 'Universitas, pendidikan, keahlian, preferensi kerja',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const EditProfilePage(),
                  ),
                ),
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
                subtitle: _cvSubtitle(user),
                onTap: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute<void>(builder: (_) => const CvPage())),
              ),
              const SizedBox(height: 10),
              _ProfileMenuTile(
                icon: Icons.workspace_premium_outlined,
                title: 'Sertifikat Pelatihan',
                subtitle: _certSubtitle(user),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DocumentsPage(
                      initialKind: UserDocumentKind.certificate,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _ProfileMenuTile(
                icon: Icons.support_agent_rounded,
                title: 'Customer Service',
                subtitle: 'Chat dengan staff PAMAS untuk bantuan',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SupportChatPage(),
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
                    backgroundColor: AppColors.surface,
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
              if (!user.isAdmin) ...[
                const SizedBox(height: 10),
                Center(
                  child: TextButton.icon(
                    key: const Key('profile-delete-account'),
                    onPressed: () => confirmAndDeleteMyAccount(context),
                    icon: const Icon(
                      Icons.delete_forever_outlined,
                      size: 18,
                      color: AppColors.danger,
                    ),
                    label: const Text(
                      'Hapus akun permanen',
                      style: TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

String _cvSubtitle(PortalUser user) {
  final count = user.documents
      .where(
        (d) =>
            d.kind == UserDocumentKind.cv ||
            d.kind == UserDocumentKind.portfolio,
      )
      .length;
  return count > 0
      ? '$count dokumen diunggah'
      : 'Unggah CV & portofolio (PDF / gambar / tautan)';
}

String _certSubtitle(PortalUser user) {
  final count = user.documents
      .where((d) => d.kind == UserDocumentKind.certificate)
      .length;
  return count > 0
      ? '$count sertifikat diunggah'
      : 'Unggah sertifikat pelatihan atau kompetensi';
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: portalCardDecoration(elevated: true),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.brandSoft,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Icon(icon, size: 18, color: AppColors.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: headingStyle(18)),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: portalCardDecoration(elevated: true),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.brandSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.brandBorder),
              ),
              child: Icon(icon, size: 20, color: AppColors.brand),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: bodyMutedStyle(size: 12)),
                ],
              ),
            ),
            Container(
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
          ],
        ),
      ),
    );
  }
}
