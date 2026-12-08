import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Kartu profil lengkap anggota. Baris kosong tidak ditampilkan.
///
/// Data pribadi (jenis kelamin, tempat & tanggal lahir) hanya tampil bila
/// [showPrivate] — untuk pemilik akun sendiri dan staff/admin.
class ProfileDetailsCard extends StatelessWidget {
  const ProfileDetailsCard({
    required this.user,
    this.showUniversity = true,
    this.showPrivate = false,
    super.key,
  });

  final PortalUser user;

  /// `false` bila universitas sudah tampil di header halaman.
  final bool showUniversity;
  final bool showPrivate;

  @override
  Widget build(BuildContext context) {
    final palette = AppColors.of(context);
    final skills = user.skills
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final birth = [
      user.birthPlace,
      if (user.birthDate != null) formatDate(user.birthDate!),
    ].where((s) => s.isNotEmpty).join(', ');
    final rows = [
      if (showPrivate && user.gender != null)
        (Icons.person_outline_rounded, 'Jenis kelamin', user.gender!.label),
      if (showPrivate && birth.isNotEmpty)
        (Icons.cake_outlined, 'Tempat, tanggal lahir', birth),
      if (user.city.isNotEmpty) (Icons.home_outlined, 'Domisili', user.city),
      if (showUniversity && user.university.isNotEmpty)
        (Icons.account_balance_outlined, 'Universitas', user.university),
      if (user.nim.isNotEmpty) (Icons.badge_outlined, 'NIM', user.nim),
      if (user.graduationOrigin.isNotEmpty)
        (Icons.school_outlined, 'Tamatan', user.graduationOrigin),
      if (user.education.isNotEmpty)
        (
          Icons.school_outlined,
          'Pendidikan & jurusan',
          user.graduationYear.isEmpty
              ? user.education
              : '${user.education} · lulus ${user.graduationYear}',
        ),
      if (user.experience.isNotEmpty)
        (Icons.work_history_outlined, 'Pengalaman', user.experience),
      if (user.workPreference.isNotEmpty)
        (
          Icons.place_outlined,
          'Lokasi & preferensi kerja',
          user.workPreference,
        ),
    ];
    final about = user.bio.isNotEmpty ? user.bio : user.summary;
    final socialLinks = [
      user.socialLinks.linkedin,
      user.socialLinks.instagram,
      user.socialLinks.github,
      user.socialLinks.website,
    ].where((link) => link.isNotEmpty).toList();
    if (rows.isEmpty &&
        skills.isEmpty &&
        about.isEmpty &&
        user.workExperiences.isEmpty &&
        socialLinks.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (about.isNotEmpty) ...[
            Text(
              about,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
          ],
          for (final (icon, label, value) in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 18, color: palette.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: palette.bodyMutedStyle(size: 11.5)),
                        Text(
                          value,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (skills.isNotEmpty) ...[
            Text(
              'Keahlian & pengalaman',
              style: palette.bodyMutedStyle(size: 11.5),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final s in skills) PortalTagChip(label: s)],
            ),
          ],
          if (user.workExperiences.isNotEmpty) ...[
            if (rows.isNotEmpty || skills.isNotEmpty || about.isNotEmpty)
              const SizedBox(height: 12),
            Text('Pengalaman kerja', style: palette.bodyMutedStyle(size: 11.5)),
            const SizedBox(height: 6),
            for (final experience in user.workExperiences)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${experience.role} · ${experience.company} (${experience.period})',
                  style: TextStyle(fontSize: 13, color: palette.textPrimary),
                ),
              ),
          ],
          if (socialLinks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Media sosial', style: palette.bodyMutedStyle(size: 11.5)),
            const SizedBox(height: 4),
            for (final link in socialLinks)
              Text(link, style: TextStyle(fontSize: 13, color: palette.accent)),
          ],
        ],
      ),
    );
  }
}
