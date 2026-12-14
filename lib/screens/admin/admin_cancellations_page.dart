import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Panel admin: daftar pembatalan lamaran & pelatihan beserta alasan dari
/// anggota.
///
/// Pembatalan tidak memerlukan persetujuan staff/admin — ini hanya catatan
/// informatif (aturan 7.3).
class AdminCancellationsPage extends StatefulWidget {
  const AdminCancellationsPage({super.key});

  @override
  State<AdminCancellationsPage> createState() => _AdminCancellationsPageState();
}

class _AdminCancellationsPageState extends State<AdminCancellationsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) PortalScope.read(context).refreshPortalFromServer();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final items = store.cancellations;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Pembatalan Lamaran & Pelatihan', style: headingStyle(17)),
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'Belum ada pembatalan.',
                  style: bodyMutedStyle(size: 13),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (_, i) => _CancellationCard(item: items[i]),
            ),
    );
  }
}

class _CancellationCard extends StatelessWidget {
  const _CancellationCard({required this.item});

  final JobCancellation item;

  @override
  Widget build(BuildContext context) {
    return Container(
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
            children: [
              Icon(
                item.isTraining
                    ? Icons.school_rounded
                    : Icons.cancel_schedule_send_rounded,
                size: 18,
                color: item.isTraining ? AppColors.emerald : AppColors.amber,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.userName,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _TypeBadge(isTraining: item.isTraining),
              const SizedBox(width: 8),
              Text(item.createdAgo, style: bodyMutedStyle(size: 11.5)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${item.isTraining ? 'Membatalkan pelatihan' : 'Membatalkan lamaran'}: '
            '${item.jobTitle}'
            '${item.company.isNotEmpty ? ' · ${item.company}' : ''}',
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              'Alasan: ${item.reason}',
              style: const TextStyle(fontSize: 13, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.isTraining});

  final bool isTraining;

  @override
  Widget build(BuildContext context) {
    final color = isTraining ? AppColors.emerald : AppColors.amber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Text(
        isTraining ? 'Pelatihan' : 'Lamaran',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
