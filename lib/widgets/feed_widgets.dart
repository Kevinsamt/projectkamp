import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/screens/member_search_page.dart';
import 'package:sambung_app/services/media_service.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/media_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';
import 'package:sambung_app/widgets/report_dialog.dart';

/// Lingkaran inisial penulis.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({required this.name, this.size = 42, super.key});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.brandBorder),
      ),
      alignment: Alignment.center,
      child: Text(
        initialsOf(name),
        style: TextStyle(
          fontSize: size * 0.32,
          fontWeight: FontWeight.w700,
          color: AppColors.accent,
        ),
      ),
    );
  }
}

/// Avatar pengguna: menampilkan foto profil bila ada, selain itu inisial.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    required this.name,
    this.avatarData = '',
    this.size = 42,
    super.key,
  });

  final String name;
  final String avatarData;
  final double size;

  @override
  Widget build(BuildContext context) {
    final bytes = avatarData.isEmpty ? null : decodeBase64Image(avatarData);
    if (bytes == null) {
      return InitialsAvatar(name: name, size: size);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.brandBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.memory(
        bytes,
        fit: BoxFit.cover,
        width: size,
        height: size,
        cacheWidth: (size * 3).round(),
        gaplessPlayback: true,
      ),
    );
  }
}

/// Buka halaman tulis postingan (minta login dulu bila tamu).
Future<void> openCreatePost(BuildContext context) async {
  final ok = await ensureCanParticipate(
    context,
    reason: 'Masuk untuk membuat postingan.',
  );
  if (!ok || !context.mounted) return;
  await _composeAndPublish(context, isAnnouncement: false);
}

/// Admin membuat pengumuman di feed Beranda.
Future<void> openCreateAnnouncement(BuildContext context) =>
    _composeAndPublish(context, isAnnouncement: true);

/// Pengganti [MediaService] untuk test. `null` = pakai galeri sungguhan.
MediaService? debugMediaServiceOverride;

Future<void> _composeAndPublish(
  BuildContext context, {
  required bool isAnnouncement,
}) async {
  final store = PortalScope.read(context);
  final result = await Navigator.of(context)
      .push<(String, PostCategory, List<PostMedia>)>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => CreatePostPage(isAnnouncement: isAnnouncement),
        ),
      );
  if (result == null || !context.mounted) return;
  final published = await store.publishPost(
    result.$1,
    result.$2,
    media: result.$3,
  );
  if (!context.mounted) return;
  if (published.error != null) {
    showPortalSnackBar(context, published.error!);
    return;
  }
  showPortalSnackBar(
    context,
    isAnnouncement ? 'Pengumuman dipublikasikan.' : 'Postingan dipublikasikan.',
  );
}

class CreatePostPage extends StatefulWidget {
  const CreatePostPage({required this.isAnnouncement, super.key});

  final bool isAnnouncement;

  @override
  State<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends State<CreatePostPage> {
  static const _maxLength = 1500;
  final _controller = TextEditingController();
  late final MediaService _mediaService =
      debugMediaServiceOverride ?? MediaService();
  final List<PostMedia> _media = [];
  PostCategory _category = PostCategory.berbagi;
  bool _processing = false;
  String? _processingLabel;

  int get _photoCount => MediaLimits.photoCount(_media);
  int get _videoCount => MediaLimits.videoCount(_media);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _addPhotos() async {
    setState(() {
      _processing = true;
      _processingLabel = 'Mengompres foto...';
    });
    try {
      final result = await _mediaService.pickPhotos(
        remaining: MediaLimits.maxPhotos - _photoCount,
      );
      _applyResult(result);
    } catch (e) {
      _showInfo('Gagal mengambil foto: $e');
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _addVideos() async {
    setState(() {
      _processing = true;
      _processingLabel = 'Menyiapkan video...';
    });
    try {
      final result = await _mediaService.pickVideos(
        remaining: MediaLimits.maxVideos - _videoCount,
        onCompressing: () {
          if (mounted) {
            setState(
              () =>
                  _processingLabel = 'Video besar, sedang dikompres ke 720p...',
            );
          }
        },
      );
      _applyResult(result);
    } catch (e) {
      _showInfo('Gagal memproses video: $e');
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _applyResult(MediaPickResult result) {
    if (!mounted) return;
    setState(() => _media.addAll(result.media));
    if (result.messages.isNotEmpty) _showInfo(result.messages.join('\n'));
  }

  /// Konfirmasi sadar sebelum publikasi (aturan verifikasi #9).
  Future<void> _confirmAndPublish() async {
    final isAnnouncement = widget.isAnnouncement;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: MascotDialogTitle(
          title: isAnnouncement
              ? 'Publikasikan pengumuman?'
              : 'Publikasikan postingan?',
          subtitle: MascotAction.yakin.caption,
        ),
        content: Text(
          isAnnouncement
              ? 'Pengumuman akan tampil di Beranda semua anggota PAMAS.'
              : 'Postingan akan tampil di Beranda dan bisa dilihat anggota '
                    'PAMAS. Lanjutkan?',
          style: bodyMutedStyle(size: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Periksa lagi'),
          ),
          FilledButton(
            key: const Key('post-publish-confirm'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.brand),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Publikasikan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.of(context).pop((_controller.text, _category, List.of(_media)));
  }

  void _showInfo(String message) {
    if (mounted) showPortalSnackBar(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final user = PortalScope.of(context).currentUser;
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;
    final canPost =
        !_processing &&
        (_controller.text.trim().isNotEmpty || _media.isNotEmpty);

    final composerContent = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  InitialsAvatar(name: user?.name ?? '?', size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        Text(
                          widget.isAnnouncement
                              ? 'Pengumuman resmi · tampil untuk semua'
                              : 'Tampil untuk semua pengunjung PAMAS',
                          style: bodyMutedStyle(size: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (!widget.isAnnouncement) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in PostCategory.values.where(
                      (c) => c != PostCategory.pengumuman,
                    ))
                      ChoiceChip(
                        label: Text(c.label),
                        selected: _category == c,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                key: const Key('post-content'),
                controller: _controller,
                autofocus: true,
                minLines: 2,
                maxLines: 12,
                maxLength: _maxLength,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: widget.isAnnouncement
                      ? 'Tulis pengumuman untuk anggota PAMAS...'
                      : 'Bagikan cerita, pencapaian, atau pertanyaan karier...',
                  hintStyle: const TextStyle(color: AppColors.textMuted),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                ),
                style: const TextStyle(fontSize: 14.5, height: 1.45),
              ),
              if (_media.isNotEmpty) ...[
                const SizedBox(height: 8),
                SizedBox(
                  height: 92,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _media.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, i) => _MediaPreviewTile(
                      media: _media[i],
                      onRemove: () => setState(() => _media.removeAt(i)),
                    ),
                  ),
                ),
              ],
              if (_processing) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _processingLabel ?? 'Memproses...',
                        style: bodyMutedStyle(size: 12.5),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.divider),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  TextButton.icon(
                    key: const Key('post-add-photo'),
                    onPressed:
                        _processing || _photoCount >= MediaLimits.maxPhotos
                        ? null
                        : _addPhotos,
                    icon: const Icon(
                      Icons.photo_library_outlined,
                      size: 19,
                      color: AppColors.emerald,
                    ),
                    label: Text('Foto $_photoCount/${MediaLimits.maxPhotos}'),
                  ),
                  TextButton.icon(
                    key: const Key('post-add-video'),
                    onPressed:
                        _processing || _videoCount >= MediaLimits.maxVideos
                        ? null
                        : _addVideos,
                    icon: const Icon(
                      Icons.videocam_outlined,
                      size: 19,
                      color: AppColors.blue,
                    ),
                    label: Text('Video $_videoCount/${MediaLimits.maxVideos}'),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  'Foto otomatis dikompres · video di atas '
                  '${formatBytes(MediaLimits.videoCompressThresholdBytes)} '
                  'dikompres ke 720p',
                  style: bodyMutedStyle(
                    size: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: isDesktop ? AppColors.background : AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Text(
          widget.isAnnouncement ? 'Buat Pengumuman' : 'Buat Postingan',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: headingStyle(16),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              key: const Key('post-publish'),
              onPressed: canPost ? _confirmAndPublish : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.brand,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(0, 36),
              ),
              child: const Text('Posting'),
            ),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            isDesktop ? 24 : 0,
            isDesktop ? 24 : 0,
            isDesktop ? 24 : 0,
            24,
          ),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: isDesktop
                  ? DecoratedBox(
                      decoration: portalCardDecoration(),
                      child: composerContent,
                    )
                  : composerContent,
            ),
          ),
        ),
      ),
    );
  }
}

class _MediaPreviewTile extends StatelessWidget {
  const _MediaPreviewTile({required this.media, required this.onRemove});

  final PostMedia media;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MediaThumb(media: media),
            Positioned(
              left: 4,
              bottom: 4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: Text(
                  media.wasCompressed
                      ? '${formatBytes(media.sizeBytes)} ↓'
                      : formatBytes(media.sizeBytes),
                  style: const TextStyle(color: Colors.white, fontSize: 9.5),
                ),
              ),
            ),
            Positioned(
              right: 2,
              top: 2,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    shape: BoxShape.circle,
                  ),
                  padding: const EdgeInsets.all(3),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu postingan di feed Beranda.
class FeedPostCard extends StatefulWidget {
  const FeedPostCard({required this.post, super.key});

  final FeedPost post;

  @override
  State<FeedPostCard> createState() => _FeedPostCardState();
}

class _FeedPostCardState extends State<FeedPostCard> {
  bool _expanded = false;

  Future<void> _like() async {
    final ok = await ensureSignedIn(
      context,
      reason: 'Masuk untuk menyukai postingan.',
    );
    if (!ok || !mounted) return;
    PortalScope.read(context).toggleLike(widget.post.id);
  }

  Future<void> _delete(PortalStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: MascotDialogTitle(
          title: 'Hapus postingan?',
          subtitle: MascotAction.yakin.caption,
        ),
        content: const Text('Postingan akan dihapus dari Beranda.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    store.deletePost(widget.post.id);
    showPortalSnackBar(context, 'Postingan dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final post = widget.post;
    final userId = store.currentUser?.id;
    final liked = userId != null && post.likedBy.contains(userId);
    final isAnnouncement = post.category == PostCategory.pengumuman;
    final isLong = post.content.length > 280;
    // Dibaca langsung dari data anggota agar ikut berubah saat admin mengedit.
    final university = store.userById(post.authorId)?.university ?? '';
    // Admin tidak punya profil publik.
    final VoidCallback? openAuthor =
        store.publicMemberById(post.authorId) == null
        ? null
        : () => openMemberProfile(context, post.authorId);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: isAnnouncement
              ? AppColors.accent.withValues(alpha: 0.35)
              : AppColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 4, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: openAuthor,
                  child: InitialsAvatar(name: post.authorName),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: openAuthor,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                post.authorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            if (isAnnouncement) ...[
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.verified_rounded,
                                size: 15,
                                color: AppColors.accent,
                              ),
                            ],
                          ],
                        ),
                        if (university.isNotEmpty)
                          Text(
                            university,
                            key: const Key('post-author-university'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: bodyMutedStyle(size: 12),
                          ),
                        Text(
                          '${post.createdAgo} · ${post.category.label}',
                          style: bodyMutedStyle(
                            size: 11.5,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Penulis/staff/admin: Hapus. Anggota lain & tamu: Laporkan
                // (laporan hanya terlihat oleh admin).
                if (store.canDeletePost(post) ||
                    !(store.currentUser?.canModerate ?? false))
                  PopupMenuButton<String>(
                    key: Key('post-menu-${post.id}'),
                    tooltip: 'Opsi postingan',
                    icon: const Icon(
                      Icons.more_horiz_rounded,
                      color: AppColors.textSecondary,
                    ),
                    onSelected: (value) => value == 'delete'
                        ? _delete(store)
                        : reportPost(context, post),
                    itemBuilder: (_) => [
                      if (store.canDeletePost(post))
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Hapus'),
                        ),
                      if (store.currentUser?.id != post.authorId &&
                          !(store.currentUser?.canModerate ?? false))
                        const PopupMenuItem(
                          value: 'report',
                          child: Text('Laporkan'),
                        ),
                    ],
                  )
                else
                  const SizedBox(width: 10),
              ],
            ),
          ),
          if (post.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
              child: GestureDetector(
                onTap: isLong
                    ? () => setState(() => _expanded = !_expanded)
                    : null,
                child: Text(
                  post.content,
                  maxLines: _expanded || !isLong ? null : 5,
                  overflow: _expanded || !isLong ? null : TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          if (isLong && !_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
              child: GestureDetector(
                onTap: () => setState(() => _expanded = true),
                child: const Text(
                  '...selengkapnya',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          if (post.media.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: PostMediaGrid(media: post.media),
            ),
          if (post.likedBy.isNotEmpty || post.comments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Row(
                children: [
                  if (post.likedBy.isNotEmpty) ...[
                    const Icon(
                      Icons.thumb_up_alt_rounded,
                      size: 14,
                      color: AppColors.blue,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${post.likedBy.length}',
                      style: bodyMutedStyle(size: 12),
                    ),
                  ],
                  const Spacer(),
                  if (post.comments.isNotEmpty)
                    GestureDetector(
                      onTap: () => showCommentsSheet(context, post.id),
                      child: Text(
                        '${post.comments.length} komentar',
                        style: bodyMutedStyle(size: 12),
                      ),
                    ),
                ],
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: Divider(height: 1, color: AppColors.divider),
          ),
          Row(
            children: [
              Expanded(
                child: _PostAction(
                  icon: liked
                      ? Icons.thumb_up_alt_rounded
                      : Icons.thumb_up_alt_outlined,
                  label: 'Suka',
                  active: liked,
                  onTap: _like,
                ),
              ),
              Expanded(
                child: _PostAction(
                  icon: Icons.mode_comment_outlined,
                  label: 'Komentar',
                  onTap: () => showCommentsSheet(context, post.id),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PostAction extends StatelessWidget {
  const _PostAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.blue : AppColors.textSecondary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet daftar komentar + kolom komentar (tamu diminta login).
void showCommentsSheet(BuildContext context, String postId) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
    ),
    builder: (_) => _CommentsSheet(postId: postId),
  );
}

class _CommentsSheet extends StatefulWidget {
  const _CommentsSheet({required this.postId});

  final String postId;

  @override
  State<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<_CommentsSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send(PortalStore store) {
    if (_controller.text.trim().isEmpty) return;
    store.addComment(widget.postId, _controller.text);
    _controller.clear();
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final post = store.findPost(widget.postId);
    final user = store.currentUser;
    if (post == null) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Text(
                'Komentar (${post.comments.length})',
                style: headingStyle(17),
              ),
            ),
            Flexible(
              child: post.comments.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Belum ada komentar. Jadilah yang pertama!',
                        textAlign: TextAlign.center,
                        style: bodyMutedStyle(size: 13),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      itemCount: post.comments.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        final c = post.comments[i];
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InitialsAvatar(name: c.authorName, size: 32),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.tagBg,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.card,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${c.authorName} · ${c.createdAgo}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      c.text,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (store.canDeleteComment(post, c))
                              IconButton(
                                key: Key('comment-delete-${c.id}'),
                                tooltip: 'Hapus komentar',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: AppColors.textMuted,
                                ),
                                onPressed: () =>
                                    store.deleteComment(post.id, c.id),
                              ),
                          ],
                        );
                      },
                    ),
            ),
            const Divider(height: 1, color: AppColors.divider),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                child: user != null && !user.canParticipate
                    ? Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          user.status == AccountStatus.pending
                              ? 'Akunmu menunggu verifikasi staff sebelum bisa berkomentar.'
                              : 'Akunmu sedang dibatasi, tidak bisa berkomentar.',
                          style: bodyMutedStyle(size: 12.5),
                        ),
                      )
                    : user == null
                    ? FilledButton(
                        onPressed: () {
                          // Context sheet tidak valid lagi setelah pop,
                          // jadi pakai navigator yang sudah diambil.
                          final navigator = Navigator.of(context);
                          navigator.pop();
                          navigator.push<void>(
                            MaterialPageRoute(
                              fullscreenDialog: true,
                              builder: (_) => const LoginScreen(
                                reason: 'Masuk untuk menulis komentar.',
                              ),
                            ),
                          );
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.brand,
                        ),
                        child: const Text('Masuk untuk berkomentar'),
                      )
                    : Row(
                        children: [
                          InitialsAvatar(name: user.name, size: 32),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const Key('comment-input'),
                              controller: _controller,
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _send(store),
                              decoration: const InputDecoration(
                                hintText: 'Tulis komentar...',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Kirim komentar',
                            onPressed: () => _send(store),
                            icon: const Icon(
                              Icons.send_rounded,
                              color: AppColors.accent,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
