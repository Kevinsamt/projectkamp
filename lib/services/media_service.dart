import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:sambung_app/models/portal_data.dart';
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

  /// Foto tetap HD: hanya diperkecil bila sisi terpanjang > 2560 px
  /// (masih di atas Full HD), dengan kualitas JPEG 92.
  static const photoMaxDimension = 2560.0;
  static const photoQuality = 92;

  /// Video di atas ukuran ini otomatis dikompres ke 720p.
  static const videoCompressThresholdBytes = 20 * 1024 * 1024;

  /// Video yang tetap lebih besar dari ini (setelah kompresi) ditolak.
  static const maxVideoBytes = 100 * 1024 * 1024;

  static int photoCount(List<PostMedia> media) =>
      media.where((m) => !m.isVideo).length;

  static int videoCount(List<PostMedia> media) =>
      media.where((m) => m.isVideo).length;

  static bool isWithinLimits(List<PostMedia> media) =>
      photoCount(media) <= maxPhotos && videoCount(media) <= maxVideos;
}

class PickedImageFile {
  const PickedImageFile({
    required this.fileName,
    required this.bytes,
    required this.sizeBytes,
  });

  final String fileName;
  final Uint8List bytes;
  final int sizeBytes;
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

  Future<PickedImageFile?> pickSingleImage({
    ImageSource source = ImageSource.gallery,
    double maxDimension = 1600,
    int quality = 88,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: maxDimension,
      maxHeight: maxDimension,
      imageQuality: quality,
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return PickedImageFile(
      fileName: file.name,
      bytes: bytes,
      sizeBytes: bytes.length,
    );
  }

  Future<MediaPickResult> pickPhotos({required int remaining}) async {
    if (remaining <= 0) {
      return const MediaPickResult(
        [],
        messages: ['Maksimal ${MediaLimits.maxPhotos} foto per postingan.'],
      );
    }
    final files = await _picker.pickMultiImage(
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
    for (final file in selected) {
      final bytes = await file.readAsBytes();
      media.add(
        PostMedia(
          type: PostMediaType.image,
          bytes: bytes,
          sizeBytes: bytes.length,
        ),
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
