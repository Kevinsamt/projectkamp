import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:video_player/video_player.dart';

/// Gambar / sampul satu media. Foto ditampilkan dengan kualitas penuh.
class MediaThumb extends StatelessWidget {
  const MediaThumb({required this.media, this.fit = BoxFit.cover, super.key});

  final PostMedia media;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (media.isVideo) {
      return Stack(
        fit: StackFit.expand,
        children: [
          if (media.thumbnail != null)
            Image.memory(media.thumbnail!, fit: fit, gaplessPlayback: true)
          else
            const ColoredBox(color: Color(0xFF0F172A)),
          Center(
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
          ),
        ],
      );
    }
    if (media.bytes != null) {
      return Image.memory(
        media.bytes!,
        fit: fit,
        gaplessPlayback: true,
        cacheWidth: 720,
        filterQuality: FilterQuality.medium,
      );
    }
    if (media.assetPath != null) {
      return Image.asset(
        media.assetPath!,
        fit: fit,
        cacheWidth: 720,
        filterQuality: FilterQuality.medium,
      );
    }
    return const ColoredBox(color: AppColors.tagBg);
  }
}

/// Grid media gaya LinkedIn: 1 besar, 2 berdampingan, 3+ grid 2x2 dengan
/// penanda "+N" pada kotak terakhir.
class PostMediaGrid extends StatelessWidget {
  const PostMediaGrid({required this.media, super.key});

  final List<PostMedia> media;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();

    Widget tile(int index, {String? overlay}) => GestureDetector(
      key: Key('post-media-$index'),
      onTap: () => openMediaViewer(context, media, index),
      child: Stack(
        fit: StackFit.expand,
        children: [
          MediaThumb(media: media[index]),
          if (overlay != null)
            ColoredBox(
              color: Colors.black.withValues(alpha: 0.5),
              child: Center(
                child: Text(
                  overlay,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    const gap = 3.0;
    if (media.length == 1) {
      // Satu gambar/flyer: tampilkan dengan proporsi aslinya (tidak dipaksa
      // 4:3 lalu ter-crop), dibatasi tinggi maksimal supaya tidak kegedean.
      return _SingleMediaTile(
        media: media[0],
        onTap: () => openMediaViewer(context, media, 0),
      );
    }
    if (media.length == 2) {
      return AspectRatio(
        aspectRatio: 2,
        child: Row(
          children: [
            Expanded(child: tile(0)),
            const SizedBox(width: gap),
            Expanded(child: tile(1)),
          ],
        ),
      );
    }
    if (media.length == 3) {
      return AspectRatio(
        aspectRatio: 4 / 3,
        child: Row(
          children: [
            Expanded(flex: 2, child: tile(0)),
            const SizedBox(width: gap),
            Expanded(
              child: Column(
                children: [
                  Expanded(child: tile(1)),
                  const SizedBox(height: gap),
                  Expanded(child: tile(2)),
                ],
              ),
            ),
          ],
        ),
      );
    }
    final extra = media.length - 4;
    return AspectRatio(
      aspectRatio: 1,
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                Expanded(child: tile(0)),
                const SizedBox(width: gap),
                Expanded(child: tile(1)),
              ],
            ),
          ),
          const SizedBox(height: gap),
          Expanded(
            child: Row(
              children: [
                Expanded(child: tile(2)),
                const SizedBox(width: gap),
                Expanded(child: tile(3, overlay: extra > 0 ? '+$extra' : null)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Menampilkan satu foto/flyer pada postingan feed dengan rasio aslinya.
///
/// Video tetap memakai bingkai 4:3. Untuk foto, rasio asli dibaca dari gambar
/// lalu dibatasi ([_minRatio]..[_maxRatio]) supaya flyer potret yang sangat
/// tinggi tidak memenuhi layar, dan tinggi dibatasi [_maxHeight]. Hasilnya
/// rata tengah sehingga proporsinya terjaga, bukan dipaksa melebar penuh.
class _SingleMediaTile extends StatefulWidget {
  const _SingleMediaTile({required this.media, required this.onTap});

  final PostMedia media;
  final VoidCallback onTap;

  @override
  State<_SingleMediaTile> createState() => _SingleMediaTileState();
}

class _SingleMediaTileState extends State<_SingleMediaTile> {
  // Potret maksimal ~4:5, lanskap maksimal ~16:9.
  static const double _minRatio = 0.8;
  static const double _maxRatio = 16 / 9;
  static const double _maxHeight = 460;

  double? _ratio;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  ImageProvider? get _provider {
    final m = widget.media;
    if (m.bytes != null) return MemoryImage(m.bytes!);
    if (m.assetPath != null) return AssetImage(m.assetPath!);
    return null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.media.isVideo) return;
    final provider = _provider;
    if (provider == null) return;
    final stream = provider.resolve(const ImageConfiguration());
    if (stream.key == _stream?.key) return;
    final listener = ImageStreamListener((info, _) {
      final w = info.image.width.toDouble();
      final h = info.image.height.toDouble();
      if (!mounted || h <= 0 || w <= 0) return;
      final r = w / h;
      if (_ratio != r) setState(() => _ratio = r);
    });
    _detach();
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _detach() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ratio = widget.media.isVideo
        ? 4 / 3
        : (_ratio ?? 4 / 3).clamp(_minRatio, _maxRatio);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: _maxHeight),
        child: AspectRatio(
          aspectRatio: ratio,
          child: GestureDetector(
            key: const Key('post-media-0'),
            onTap: widget.onTap,
            child: ColoredBox(
              color: const Color(0xFF0B1220),
              child: MediaThumb(media: widget.media),
            ),
          ),
        ),
      ),
    );
  }
}

void openMediaViewer(
  BuildContext context,
  List<PostMedia> media,
  int initialIndex,
) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => MediaViewerPage(media: media, initialIndex: initialIndex),
    ),
  );
}

/// Penampil layar penuh: geser antar media, cubit untuk zoom foto, video
/// bisa diputar.
class MediaViewerPage extends StatefulWidget {
  const MediaViewerPage({
    required this.media,
    required this.initialIndex,
    super.key,
  });

  final List<PostMedia> media;
  final int initialIndex;

  @override
  State<MediaViewerPage> createState() => _MediaViewerPageState();
}

class _MediaViewerPageState extends State<MediaViewerPage> {
  late final _controller = PageController(initialPage: widget.initialIndex);
  late int _index = widget.initialIndex;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          '${_index + 1} / ${widget.media.length}',
          style: const TextStyle(fontSize: 15),
        ),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.media.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, i) {
          final item = widget.media[i];
          if (item.isVideo) {
            return _VideoView(key: ValueKey(item.path), media: item);
          }
          return InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: MediaThumb(media: item, fit: BoxFit.contain),
            ),
          );
        },
      ),
    );
  }
}

class _VideoView extends StatefulWidget {
  const _VideoView({required this.media, super.key});

  final PostMedia media;

  @override
  State<_VideoView> createState() => _VideoViewState();
}

class _VideoViewState extends State<_VideoView> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final path = widget.media.path;
    if (path == null) {
      setState(() => _error = 'Video tidak tersedia.');
      return;
    }
    try {
      final controller = createVideoController(path);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
      await controller.play();
    } catch (_) {
      // video_player belum mendukung Linux/Windows desktop.
      if (mounted) {
        setState(
          () =>
              _error = 'Pemutar video tersedia di aplikasi Android/iOS & web.',
        );
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ),
      );
    }
    if (controller == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return GestureDetector(
      onTap: () => setState(() {
        controller.value.isPlaying ? controller.pause() : controller.play();
      }),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
          ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) => value.isPlaying
                ? const SizedBox.shrink()
                : const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white70,
                    size: 72,
                  ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 24,
            child: VideoProgressIndicator(controller, allowScrubbing: true),
          ),
        ],
      ),
    );
  }
}
