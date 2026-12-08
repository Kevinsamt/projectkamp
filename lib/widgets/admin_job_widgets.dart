import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Kartu ringkas lowongan untuk daftar kelola lowongan di panel admin.
class AdminJobCard extends StatelessWidget {
  const AdminJobCard({
    required this.job,
    this.actions = const [],
    this.onTap,
    super.key,
  });

  final JobItem job;
  final List<Widget> actions;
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
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CompanyLogoBox(
                  logoText: job.logoText,
                  logoSubtext: job.logoSubtext,
                  logoColor: job.logoColor,
                  logoImage: job.logoImage,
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
                        '${job.location} · ${job.workType} · ${job.postedAgo}',
                        style: bodyMutedStyle(size: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: actions),
            ],
          ],
        ),
      ),
    );
  }
}

/// Detail lengkap lowongan dalam bottom sheet (panel admin).
void showJobPreviewSheet(BuildContext context, JobItem job) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
    ),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Text(job.title, style: headingStyle(19)),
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
