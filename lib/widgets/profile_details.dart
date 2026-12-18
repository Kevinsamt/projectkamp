import 'package:flutter/material.dart';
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
      if (user.education.isNotEmpty || user.educationStatusSummary.isNotEmpty)
        (
          Icons.school_outlined,
          'Pendidikan & jurusan',
          [
            user.education,
            user.educationStatusSummary,
          ].where((s) => s.isNotEmpty).join(' · '),
        ),
      if (user.degrees.isNotEmpty)
        (Icons.workspace_premium_outlined, 'Gelar', user.degrees.join(', ')),
      if (showPrivate && user.pendingDegrees.isNotEmpty)
        (
          Icons.hourglass_top_rounded,
          'Gelar menunggu verifikasi',
          user.pendingDegrees.join(', '),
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
    if (rows.isEmpty && skills.isEmpty && user.summary.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (user.summary.isNotEmpty) ...[
            Text(
              user.summary,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: AppColors.textPrimary,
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
                  Icon(icon, size: 18, color: AppColors.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(label, style: bodyMutedStyle(size: 11.5)),
                        Text(
                          value,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (skills.isNotEmpty) ...[
            Text('Keahlian & pengalaman', style: bodyMutedStyle(size: 11.5)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final s in skills) PortalTagChip(label: s)],
            ),
          ],
        ],
      ),
    );
  }
}
