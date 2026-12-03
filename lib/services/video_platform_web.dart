import 'dart:typed_data';

import 'package:video_player/video_player.dart';

/// Browser tidak bisa mengompres video di sisi klien lewat plugin; kompresi
/// dilakukan di aplikasi Android/iOS (atau nanti di server).
bool get canCompressVideo => false;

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

Future<ProcessedVideo> processVideo(
  String path,
  int sizeBytes, {
  required int thresholdBytes,
}) async => ProcessedVideo(path: path, sizeBytes: sizeBytes);

/// Di web, path video dari image_picker adalah blob URL.
VideoPlayerController createVideoController(String path) =>
    VideoPlayerController.networkUrl(Uri.parse(path));
