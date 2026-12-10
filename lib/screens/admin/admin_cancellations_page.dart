import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Panel admin: daftar pembatalan lamaran beserta alasan dari anggota.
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
        title: Text('Pembatalan Lamaran', style: headingStyle(17)),
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(
                  'Belum ada pembatalan lamaran.',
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
              const Icon(
                Icons.cancel_schedule_send_rounded,
                size: 18,
                color: AppColors.amber,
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
              Text(item.createdAgo, style: bodyMutedStyle(size: 11.5)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Membatalkan: ${item.jobTitle}'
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
