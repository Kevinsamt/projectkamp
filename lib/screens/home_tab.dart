import 'package:flutter/material.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/assistant_hub.dart';
import 'package:sambung_app/screens/notifications_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/mascot_sprite.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Beranda: feed postingan anggota PAMAS (gaya LinkedIn). Lowongan kerja ada
/// di tab Lowongan.
class HomeTab extends StatelessWidget {
  const HomeTab({
    required this.onNavigateTab,
    this.onOpenLamaran,
    this.onOpenPelatihan,
    this.onOpenUmkm,
    this.showTopBar = true,
    super.key,
  });

  final ValueChanged<int> onNavigateTab;
  final VoidCallback? onOpenLamaran;
  final VoidCallback? onOpenPelatihan;
  final VoidCallback? onOpenUmkm;
  final bool showTopBar;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final posts = store.posts;
    final isDesktop = MediaQuery.sizeOf(context).width >= kDesktopBreakpoint;

    Widget buildFeedHeader() => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Composer(onJobsTap: () => onNavigateTab(1)),
        if (!isDesktop) ...[
          const SizedBox(height: 12),
          _QuickNavStrip(
            onLamaranTap: onOpenLamaran ?? () => onNavigateTab(2),
            onPelatihanTap: onOpenPelatihan ?? () => onNavigateTab(3),
            onUmkmTap: onOpenUmkm ?? () => onNavigateTab(4),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            Text('Kabar Pasukan', style: headingStyle(16)),
            const Spacer(),
            Text(
              '${posts.length} postingan',
              style: bodyMutedStyle(size: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (posts.isEmpty)
          Container(
            padding: const EdgeInsets.all(28),
            decoration: portalCardDecoration(),
            child: Column(
              children: [
                const MascotSprite(
                  action: MascotAction.semangatLompat,
                  size: 74,
                ),
                const SizedBox(height: 8),
                Text(
                  'Belum ada postingan. Mulai berbagi cerita pertamamu!',
                  textAlign: TextAlign.center,
                  style: bodyMutedStyle(size: 13),
                ),
              ],
            ),
          ),
      ],
    );

    if (isDesktop) {
      return _wrapMascotFab(
        context,
        Column(
        children: [
          if (showTopBar)
            PortalTopBar(
              onNotificationsTap: () => openNotificationsPage(
                context,
                onOpenProfile: () => onNavigateTab(5),
                onOpenTab: onNavigateTab,
              ),
            ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 280,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: _DesktopProfileSidebar(
                            onNavigateTab: onNavigateTab,
                          ),
                        ),
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: CustomScrollView(
                          slivers: [
                            SliverPadding(
                              padding: const EdgeInsets.only(top: 24),
                              sliver: SliverToBoxAdapter(child: buildFeedHeader()),
                            ),
                            if (posts.isNotEmpty)
                              SliverPadding(
                                padding: const EdgeInsets.only(bottom: 28),
                                sliver: SliverList.builder(
                                  itemCount: posts.length,
                                  itemBuilder: (context, index) {
                                    final post = posts[index];
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: FeedPostCard(
                                        key: ValueKey(post.id),
                                        post: post,
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
        ),
      );
    }

    return _wrapMascotFab(
      context,
      CustomScrollView(
      slivers: [
        if (showTopBar)
          SliverToBoxAdapter(
            child: PortalTopBar(
              onNotificationsTap: () => openNotificationsPage(
                context,
                onOpenProfile: () => onNavigateTab(5),
                onOpenTab: onNavigateTab,
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: PortalPageFrame(
            maxWidth: 680,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: buildFeedHeader(),
          ),
        ),
        if (posts.isNotEmpty)
          SliverList.builder(
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              final isLast = index == posts.length - 1;
              return PortalPageFrame(
                maxWidth: 680,
                padding: EdgeInsets.fromLTRB(16, 0, 16, isLast ? 28 : 12),
                child: FeedPostCard(key: ValueKey(post.id), post: post),
              );
            },
          ),
      ],
      ),
    );
  }
}

/// Membungkus isi Beranda dengan tombol melayang maskot PAMAS untuk membuka Chat Admin & AI.
Widget _wrapMascotFab(BuildContext context, Widget child) {
  final unread = PortalScope.of(context).myChat?.unreadForUser ?? 0;
  return Stack(
    fit: StackFit.expand,
    children: [
      child,
      Positioned(
        right: 16,
        bottom: 16,
        child: _MascotAssistantFab(
          unreadCount: unread,
          onTap: () => showAssistantHubSheet(context),
        ),
      ),
    ],
  );
}

/// Tombol melayang bulat berisi maskot melambai; membuka pilihan Chat Admin & AI.
class _MascotAssistantFab extends StatelessWidget {
  const _MascotAssistantFab({required this.onTap, this.unreadCount = 0});

  final VoidCallback onTap;
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Chat Admin & AI PAMAS',
      child: Tooltip(
        message: 'Chat Admin & AI',
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Material(
              key: const Key('mascot-assistant-fab'),
              color: AppColors.surface,
              elevation: 3,
              shadowColor: Colors.black26,
              clipBehavior: Clip.antiAlias,
              shape: const CircleBorder(
                side: BorderSide(color: AppColors.brandBorder),
              ),
              child: InkWell(
                onTap: onTap,
                child: const Padding(
                  padding: EdgeInsets.fromLTRB(7, 5, 7, 11),
                  child: MascotSprite(
                    action: MascotAction.lambai,
                    size: 46,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -4,
              child: IgnorePointer(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: const Text(
                    'AI · Admin',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ),
            ),
            if (unreadCount > 0)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.teal,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    unreadCount > 9 ? '9+' : '$unreadCount',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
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

class _DesktopProfileSidebar extends StatelessWidget {
  const _DesktopProfileSidebar({required this.onNavigateTab});

  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (user != null) ...[
          Container(
            padding: const EdgeInsets.all(18),
            decoration: portalCardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InitialsAvatar(name: user.name, size: 46),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: headingStyle(15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.university.isEmpty
                                ? user.role.label
                                : user.university,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: bodyMutedStyle(size: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    const MascotSprite(
                      action: MascotAction.lambai,
                      size: 42,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Divider(height: 1, color: AppColors.divider),
                const SizedBox(height: 12),
                _SidebarStatRow(
                  label: 'Lowongan tersimpan',
                  value: '${store.savedJobIds.length}',
                  onTap: () => onNavigateTab(1),
                ),
                const SizedBox(height: 8),
                _SidebarStatRow(
                  label: 'Lamaran dikirim',
                  value: '${store.applications.length}',
                  onTap: () => onNavigateTab(2),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => onNavigateTab(5),
                    child: const Text('Lihat profil'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        Container(
          padding: const EdgeInsets.all(16),
          decoration: portalCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ringkasan Portal', style: headingStyle(14)),
              const SizedBox(height: 10),
              _SidebarStatRow(
                label: 'Lowongan aktif',
                value: '${store.publicJobCount}',
                onTap: () => onNavigateTab(1),
              ),
              const SizedBox(height: 8),
              _SidebarStatRow(
                label: 'Kabar Pasukan',
                value: '${store.publicPostCount}',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SidebarStatRow extends StatelessWidget {
  const _SidebarStatRow({
    required this.label,
    required this.value,
    this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: bodyMutedStyle(size: 12.5),
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickNavStrip extends StatelessWidget {
  const _QuickNavStrip({
    this.onLamaranTap,
    this.onPelatihanTap,
    this.onUmkmTap,
  });

  final VoidCallback? onLamaranTap;
  final VoidCallback? onPelatihanTap;
  final VoidCallback? onUmkmTap;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        key: const Key('quick-nav-lamaran'),
        icon: Icons.description_outlined,
        label: 'Lamaran',
        color: AppColors.brand,
        bg: AppColors.brandSoft,
        onTap: onLamaranTap,
      ),
      (
        key: const Key('quick-nav-pelatihan'),
        icon: Icons.menu_book_outlined,
        label: 'Pelatihan',
        color: AppColors.teal,
        bg: AppColors.tealSoft,
        onTap: onPelatihanTap,
      ),
      (
        key: const Key('quick-nav-umkm'),
        icon: Icons.storefront_outlined,
        label: 'UMKM',
        color: AppColors.amber,
        bg: AppColors.amberSoft,
        onTap: onUmkmTap,
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: InkWell(
              key: items[i].key,
              onTap: items[i].onTap,
              borderRadius: BorderRadius.circular(AppRadius.card),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 10,
                ),
                decoration: portalCardDecoration(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: items[i].bg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        items[i].icon,
                        size: 20,
                        color: items[i].color,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      items[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({required this.onJobsTap});

  final VoidCallback onJobsTap;

  @override
  Widget build(BuildContext context) {
    final user = PortalScope.of(context).currentUser;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      decoration: portalCardDecoration(elevated: true),
      child: Column(
        children: [
          Row(
            children: [
              if (user != null)
                InitialsAvatar(name: user.name)
              else
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: AppColors.tagBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.person_rounded,
                    color: AppColors.textMuted,
                  ),
                ),
              const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  onTap: () => openCreatePost(context),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      user == null
                          ? 'Mulai posting, berbagi kabar...'
                          : 'Mulai posting, ${user.name.split(' ').first}...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const MascotSprite(
                action: MascotAction.semangatLompat,
                size: 40,
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: AppColors.divider),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => openCreatePost(context),
                  icon: const Icon(
                    Icons.edit_note_rounded,
                    color: AppColors.accent,
                  ),
                  label: const Text('Tulis'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                  ),
                ),
              ),
              Expanded(
                child: TextButton.icon(
                  onPressed: onJobsTap,
                  icon: const Icon(
                    Icons.work_outline_rounded,
                    color: AppColors.blue,
                  ),
                  label: const Text('Cari loker'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
