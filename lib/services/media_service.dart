import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/photo_compress_web.dart'
    if (dart.library.io) 'package:sambung_app/services/photo_compress_io.dart'
    as photo;
import 'package:sambung_app/services/video_platform_web.dart'
    if (dart.library.io) 'package:sambung_app/services/video_platform_io.dart'
    as video;

export 'package:sambung_app/services/video_platform_web.dart'
    if (dart.library.io) 'package:sambung_app/services/video_platform_io.dart'
    show canCompressVideo, createVideoController;

/// Batas lampiran per postingan.
abstract final class MediaLimits {
  static const maxPhotos = 10;
  static const maxVideos = 5;

  /// Foto otomatis dikompres ke sisi terpanjang maks 1280 px, kualitas JPEG 78
  /// agar hemat memori di browser & perangkat.
  static const photoMaxDimension = 1280.0;
  static const photoQuality = 78;

  /// Video di atas ukuran ini otomatis dikompres ke 720p.
  static const videoCompressThresholdBytes = 8 * 1024 * 1024;

  /// Video yang tetap lebih besar dari ini (setelah kompresi) ditolak.
  static const maxVideoBytes = 50 * 1024 * 1024;

  static int photoCount(List<PostMedia> media) =>
      media.where((m) => !m.isVideo).length;

  static int videoCount(List<PostMedia> media) =>
      media.where((m) => m.isVideo).length;

  static bool isWithinLimits(List<PostMedia> media) =>
      photoCount(media) <= maxPhotos && videoCount(media) <= maxVideos;
}

class MediaPickResult {
  const MediaPickResult(this.media, {this.messages = const []});

  final List<PostMedia> media;

  /// Info untuk pengguna (mis. melebihi batas, video dikompres/ditolak).
  final List<String> messages;
}

/// Memilih foto/video dari galeri dan memprosesnya sesuai [MediaLimits].
class MediaService {
  MediaService({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  Future<MediaPickResult> pickPhotos({required int remaining}) async {
    if (remaining <= 0) {
      return const MediaPickResult(
        [],
        messages: ['Maksimal ${MediaLimits.maxPhotos} foto per postingan.'],
      );
    }
    // Di web, image_picker_for_web ImageResizer memakai double-canvas + revokeObjectURL;
    // biarkan pickMultiImage mengambil file mentah lalu dikompres satu kali oleh
    // photo.compressPhoto agar lebih stabil di semua browser.
    final files = kIsWeb
        ? await _picker.pickMultiImage(limit: remaining)
        : await _picker.pickMultiImage(
            maxWidth: MediaLimits.photoMaxDimension,
            maxHeight: MediaLimits.photoMaxDimension,
            imageQuality: MediaLimits.photoQuality,
            limit: remaining,
          );
    final messages = <String>[];
    var selected = files;
    if (files.length > remaining) {
      selected = files.take(remaining).toList();
      messages.add(
        'Hanya $remaining foto pertama yang ditambahkan '
        '(maks ${MediaLimits.maxPhotos}).',
      );
    }
    final media = <PostMedia>[];
    var totalBefore = 0;
    var totalAfter = 0;
    var compressedCount = 0;
    for (final file in selected) {
      final Uint8List raw;
      try {
        raw = await file.readAsBytes();
      } on Object {
        messages.add('Gagal membaca ${file.name}.');
        continue;
      }
      if (raw.isEmpty) {
        messages.add('File ${file.name} kosong.');
        continue;
      }
      final optimized = await photo.compressPhoto(
        raw,
        maxDimension: MediaLimits.photoMaxDimension.toInt(),
        quality: MediaLimits.photoQuality,
      );
      totalBefore += raw.length;
      totalAfter += optimized.length;
      if (optimized.length < raw.length) compressedCount++;
      media.add(
        PostMedia(
          type: PostMediaType.image,
          bytes: optimized,
          sizeBytes: optimized.length,
          originalSizeBytes: optimized.length < raw.length ? raw.length : null,
        ),
      );
    }
    if (compressedCount > 0) {
      messages.add(
        '$compressedCount foto dikompres ${formatBytes(totalBefore)} → '
        '${formatBytes(totalAfter)}.',
      );
    }
    return MediaPickResult(media, messages: messages);
  }

  Future<MediaPickResult> pickVideos({
    required int remaining,
    void Function()? onCompressing,
  }) async {
    if (remaining <= 0) {
      return const MediaPickResult(
        [],
        messages: ['Maksimal ${MediaLimits.maxVideos} video per postingan.'],
      );
    }
    final List<XFile> files;
    if (remaining == 1) {
      final file = await _picker.pickVideo(source: ImageSource.gallery);
      files = [?file];
    } else {
      files = await _picker.pickMultiVideo(limit: remaining);
    }

    final messages = <String>[];
    var selected = files;
    if (files.length > remaining) {
      selected = files.take(remaining).toList();
      messages.add(
        'Hanya $remaining video pertama yang ditambahkan '
        '(maks ${MediaLimits.maxVideos}).',
      );
    }

    final media = <PostMedia>[];
    var notifiedCompressing = false;
    for (final file in selected) {
      final size = await file.length();
      if (size > MediaLimits.videoCompressThresholdBytes &&
          video.canCompressVideo &&
          !notifiedCompressing) {
        notifiedCompressing = true;
        onCompressing?.call();
      }
      final processed = await video.processVideo(
        file.path,
        size,
        thresholdBytes: MediaLimits.videoCompressThresholdBytes,
      );
      if (processed.sizeBytes > MediaLimits.maxVideoBytes) {
        messages.add(
          '${file.name} terlalu besar (${formatBytes(processed.sizeBytes)}). '
          'Maks ${formatBytes(MediaLimits.maxVideoBytes)} per video.',
        );
        continue;
      }
      if (processed.originalSizeBytes != null) {
        messages.add(
          '${file.name} dikompres '
          '${formatBytes(processed.originalSizeBytes!)} → '
          '${formatBytes(processed.sizeBytes)}.',
        );
      }
      media.add(
        PostMedia(
          type: PostMediaType.video,
          path: processed.path,
          thumbnail: processed.thumbnail,
          sizeBytes: processed.sizeBytes,
          originalSizeBytes: processed.originalSizeBytes,
        ),
      );
    }
    return MediaPickResult(media, messages: messages);
  }
}
