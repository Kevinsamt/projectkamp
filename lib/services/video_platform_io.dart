import 'dart:io';
import 'dart:typed_data';

import 'package:video_compress/video_compress.dart';
import 'package:video_player/video_player.dart';

/// Kompresi video hanya didukung plugin di Android, iOS, dan macOS.
bool get canCompressVideo =>
    Platform.isAndroid || Platform.isIOS || Platform.isMacOS;

class ProcessedVideo {
  const ProcessedVideo({
    required this.path,
    required this.sizeBytes,
    this.originalSizeBytes,
    this.thumbnail,
  });

  final String path;
  final int sizeBytes;
  final int? originalSizeBytes;
  final Uint8List? thumbnail;
}

/// Kompres video ke 720p bila ukurannya melewati [thresholdBytes].
Future<ProcessedVideo> processVideo(
  String path,
  int sizeBytes, {
  required int thresholdBytes,
}) async {
  if (!canCompressVideo) {
    return ProcessedVideo(path: path, sizeBytes: sizeBytes);
  }
  final thumbnail = await VideoCompress.getByteThumbnail(path, quality: 60);
  if (sizeBytes <= thresholdBytes) {
    return ProcessedVideo(
      path: path,
      sizeBytes: sizeBytes,
      thumbnail: thumbnail,
    );
  }
  final info = await VideoCompress.compressVideo(
    path,
    quality: VideoQuality.Res1280x720Quality,
    deleteOrigin: false,
    includeAudio: true,
  );
  final compressedPath = info?.path;
  final compressedSize = info?.filesize;
  if (compressedPath == null ||
      compressedSize == null ||
      compressedSize >= sizeBytes) {
    // Kompresi gagal / tidak lebih kecil → pakai file asli.
    return ProcessedVideo(
      path: path,
      sizeBytes: sizeBytes,
      thumbnail: thumbnail,
    );
  }
  return ProcessedVideo(
    path: compressedPath,
    sizeBytes: compressedSize,
    originalSizeBytes: sizeBytes,
    thumbnail: thumbnail,
  );
}

VideoPlayerController createVideoController(String path) =>
    VideoPlayerController.file(File(path));
