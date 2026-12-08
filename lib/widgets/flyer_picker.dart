import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/theme/app_colors.dart';

/// Kolom unggah satu foto flyer/desain (lowongan atau pelatihan).
///
/// Memakai [MediaService] yang sama dengan feed (kompres ke JPEG maks 1280px),
/// menyimpan hasilnya sebagai base64. Memanggil [onChanged] dengan base64 (atau
/// string kosong bila dihapus). Gambar di atas [maxBase64Chars] ditolak.
class FlyerPickerField extends StatefulWidget {
  const FlyerPickerField({
    required this.initialData,
    required this.onChanged,
    this.label = 'Flyer / desain (opsional)',
    this.hint = 'Unggah poster atau desain. Tampil di kartu & detail.',
    super.key,
  });

  final String initialData;
  final ValueChanged<String> onChanged;
  final String label;
  final String hint;

  /// Batas aman agar muat dikirim ke server (≈ 950 KB base64).
  static const int maxBase64Chars = 950000;

  @override
  State<FlyerPickerField> createState() => _FlyerPickerFieldState();
}

class _FlyerPickerFieldState extends State<FlyerPickerField> {
  Uint8List? _bytes;
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _bytes = decodeBase64Image(widget.initialData);
  }

  Future<void> _pick() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result = await MediaService().pickPhotos(remaining: 1);
      final picked = result.media.isNotEmpty ? result.media.first.bytes : null;
      if (!mounted) return;
      if (picked == null || picked.isEmpty) {
        setState(() {
          _busy = false;
          if (result.messages.isNotEmpty) _message = result.messages.first;
        });
        return;
      }
      final b64 = base64Encode(picked);
      if (b64.length > FlyerPickerField.maxBase64Chars) {
        setState(() {
          _busy = false;
          _message =
              'Gambar terlalu besar (${formatBytes(picked.length)}). '
              'Pakai gambar yang lebih kecil.';
        });
        return;
      }
      setState(() {
        _bytes = picked;
        _busy = false;
        _message = 'Flyer siap · ${formatBytes(picked.length)}';
      });
      widget.onChanged(b64);
    } on Object {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Gagal memuat gambar.';
      });
    }
  }

  void _remove() {
    setState(() {
      _bytes = null;
      _message = null;
    });
    widget.onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 6),
        if (bytes != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Stack(
              children: [
                Image.memory(
                  bytes,
                  width: double.infinity,
                  height: 180,
                  fit: BoxFit.cover,
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _busy ? null : _remove,
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          InkWell(
            onTap: _busy ? null : _pick,
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: Container(
              height: 110,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: AppColors.border,
                  style: BorderStyle.solid,
                ),
              ),
              child: Center(
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 26,
                            color: AppColors.brand,
                          ),
                          const SizedBox(height: 6),
                          Text('Unggah flyer', style: bodyMutedStyle(size: 13)),
                        ],
                      ),
              ),
            ),
          ),
        if (bytes != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.swap_horiz_rounded, size: 17),
            label: const Text('Ganti flyer'),
          ),
        ],
        const SizedBox(height: 4),
        Text(
          _message ?? widget.hint,
          style: bodyMutedStyle(size: 11.5, color: AppColors.textMuted),
        ),
      ],
    );
  }
}
