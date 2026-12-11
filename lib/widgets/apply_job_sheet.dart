import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/doc_picker.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';

/// Menampilkan sheet konfirmasi lamaran dengan opsi lampiran surat lamaran (PDF).
///
/// Mengembalikan `null` bila dibatalkan, atau record berisi berkas surat
/// lamaran yang dipilih (bisa null bila tidak melampirkan) saat "Kirim" ditekan.
Future<({PickedDocumentFile? coverLetter})?> showApplyJobSheet(
  BuildContext context,
  JobItem job,
) {
  return showModalBottomSheet<({PickedDocumentFile? coverLetter})>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ApplyJobSheet(job: job),
  );
}

class _ApplyJobSheet extends StatefulWidget {
  const _ApplyJobSheet({required this.job});

  final JobItem job;

  @override
  State<_ApplyJobSheet> createState() => _ApplyJobSheetState();
}

class _ApplyJobSheetState extends State<_ApplyJobSheet> {
  PickedDocumentFile? _file;
  bool _picking = false;
  String? _error;

  Future<void> _pick() async {
    if (_picking) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final picked = await pickDocumentFile();
      if (picked == null) return;
      final isPdf =
          picked.mimeType.toLowerCase().contains('pdf') ||
          picked.name.toLowerCase().endsWith('.pdf');
      if (!isPdf) {
        setState(() => _error = 'Surat lamaran harus berupa berkas PDF.');
        return;
      }
      if (picked.bytes.length > maxDocumentFileBytes) {
        setState(
          () => _error =
              'Ukuran berkas melebihi batas 1,5 MB. Kompres dulu PDF-nya.',
        );
        return;
      }
      setState(() => _file = picked);
    } catch (_) {
      setState(() => _error = 'Gagal membuka berkas. Coba lagi.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  String _sizeLabel(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).ceil()} KB';
  }

  Future<void> _submit() async {
    final job = widget.job;
    final attachmentNote = _file == null
        ? 'Tanpa lampiran surat lamaran PDF.'
        : 'Lampiran: ${_file!.name} (${_sizeLabel(_file!.bytes.length)}).';
    final ok = await showMascotFinalCheck(
      context: context,
      title: 'Yakin nih mau melamar?',
      message:
          'Lamaran akan dikirim ke ${job.company} untuk posisi "${job.title}".\n$attachmentNote',
      checkLabel: 'Saya yakin profil dan berkas lamaran saya sudah siap.',
      confirmLabel: 'Ya, Kirim Lamaran',
      checkKey: const Key('apply-confirm-check'),
      confirmKey: const Key('apply-confirm-submit'),
    );
    if (ok && mounted) {
      Navigator.of(context).pop((coverLetter: _file));
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 10,
          bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              MascotDialogTitle(
                title: 'Kirim Lamaran',
                subtitle: 'Langkah 1 dari 2 · ${job.title} (${job.company})',
                action: MascotAction.semangatLompat,
                mascotSize: 44,
              ),
              if (job.deadlineDate != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Batas lamar: ${formatTanggalId(job.deadlineMs)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Text(
                'Lampirkan surat lamaran untuk ${job.company} (opsional). '
                'Setiap perusahaan sebaiknya memakai surat lamaran yang berbeda.',
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              _buildFileArea(),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textMuted,
                          side: const BorderSide(color: AppColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                          ),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        key: const Key('apply-sheet-next'),
                        onPressed: _picking ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.brand,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadius.control,
                            ),
                          ),
                        ),
                        child: const Text(
                          'Lanjut Konfirmasi',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFileArea() {
    if (_file != null) {
      final f = _file!;
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.brandSoft,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: AppColors.brandBorder),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.picture_as_pdf_rounded,
              color: AppColors.brand,
              size: 26,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    f.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _sizeLabel(f.bytes.length),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _file = null),
              icon: const Icon(Icons.close_rounded, size: 20),
              color: AppColors.textMuted,
              tooltip: 'Hapus berkas',
            ),
          ],
        ),
      );
    }
    return InkWell(
      onTap: _picking ? null : _pick,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(
            color: AppColors.border,
            style: BorderStyle.solid,
          ),
        ),
        child: Row(
          children: [
            if (_picking)
              const MascotSprite(action: MascotAction.pleaseWait, size: 28)
            else
              const Icon(Icons.upload_file_rounded, color: AppColors.brand),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _picking ? 'Membuka berkas…' : 'Pilih berkas PDF surat lamaran',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
