import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

class JobStatusBadge extends StatelessWidget {
  const JobStatusBadge({required this.status, super.key});

  final JobStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, icon) = switch (status) {
      JobStatus.pending => (
        AppColors.amberSoft,
        AppColors.amber,
        Icons.hourglass_top_rounded,
      ),
      JobStatus.approved => (
        AppColors.emeraldSoft,
        AppColors.emerald,
        Icons.check_circle_outline_rounded,
      ),
      JobStatus.rejected => (
        const Color(0xFFFEF2F2),
        const Color(0xFFDC2626),
        Icons.cancel_outlined,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu ringkas lowongan untuk daftar moderasi / pengajuan.
class ModerationJobCard extends StatelessWidget {
  const ModerationJobCard({
    required this.job,
    this.showSubmitter = false,
    this.actions = const [],
    this.onTap,
    super.key,
  });

  final JobItem job;
  final bool showSubmitter;
  final List<Widget> actions;
  final VoidCallback? onTap;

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
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CompanyLogoBox(
                  logoText: job.logoText,
                  logoSubtext: job.logoSubtext,
                  logoColor: job.logoColor,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        job.title,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${job.company} · ${job.location}',
                        style: bodyMutedStyle(size: 12),
                      ),
                      if (showSubmitter) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Diajukan oleh ${job.submitterName} · ${job.postedAgo}',
                          style: bodyMutedStyle(
                            size: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      JobStatusBadge(status: job.status),
                    ],
                  ),
                ),
              ],
            ),
            if (job.status == JobStatus.rejected &&
                job.rejectionReason != null) ...[
              const SizedBox(height: 10),
              Text(
                'Alasan ditolak: ${job.rejectionReason}',
                style: const TextStyle(fontSize: 12, color: Color(0xFFB91C1C)),
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    actions[i],
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tampilkan detail lengkap lowongan dalam bottom sheet (untuk admin / pengaju).
void showJobPreviewSheet(BuildContext context, JobItem job) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Row(
            children: [
              Expanded(child: Text(job.title, style: headingStyle(19))),
              JobStatusBadge(status: job.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${job.company} · ${job.location}',
            style: bodyMutedStyle(size: 13),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              PortalTagChip(label: job.workType),
              PortalTagChip(label: job.workMode),
              PortalTagChip(label: 'Pengaju: ${job.submitterName}'),
            ],
          ),
          const SizedBox(height: 16),
          Text('Deskripsi', style: headingStyle(15)),
          const SizedBox(height: 6),
          Text(job.description, style: bodyMutedStyle(size: 13.5)),
          if (job.requirements.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Persyaratan', style: headingStyle(15)),
            const SizedBox(height: 6),
            for (final r in job.requirements)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $r', style: bodyMutedStyle(size: 13.5)),
              ),
          ],
          if (job.benefits.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text('Benefit', style: headingStyle(15)),
            const SizedBox(height: 6),
            for (final b in job.benefits)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $b', style: bodyMutedStyle(size: 13.5)),
              ),
          ],
        ],
      ),
    ),
  );
}
