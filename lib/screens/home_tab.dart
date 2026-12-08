import 'package:material_ui/material_ui.dart';
import 'package:sambung_app/models/portal_data.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/screens/notifications_page.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/portal_widgets.dart';

/// Beranda: feed postingan anggota PAMAS (gaya LinkedIn). Lowongan kerja ada
/// di tab Lowongan.
class HomeTab extends StatelessWidget {
  const HomeTab({
    required this.onNavigateTab,
    this.showTopBar = true,
    super.key,
  });

  final ValueChanged<int> onNavigateTab;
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
                const Icon(
                  Icons.forum_outlined,
                  size: 32,
                  color: AppColors.textMuted,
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
      return Column(
        children: [
          if (showTopBar)
            PortalTopBar(
              onNotificationsTap: () => openNotificationsPage(
                context,
                onOpenProfile: () => onNavigateTab(4),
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
      );
    }

    return CustomScrollView(
      slivers: [
        if (showTopBar)
          SliverToBoxAdapter(
            child: PortalTopBar(
              onNotificationsTap: () => openNotificationsPage(
                context,
                onOpenProfile: () => onNavigateTab(4),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: PortalPageFrame(
            maxWidth: 680,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: _MobileGlassHero(onNavigateTab: onNavigateTab),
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
        GlassHeroCard(
          padding: const EdgeInsets.all(18),
          child: user == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Selamat datang di PAMAS', style: headingStyle(16)),
                    const SizedBox(height: 6),
                    Text(
                      'Masuk untuk melamar lowongan resmi dan berbagi kabar dengan alumni.',
                      style: bodyMutedStyle(size: 12.5),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => openLoginScreen(context),
                        child: const Text('Masuk / Daftar'),
                      ),
                    ),
                  ],
                )
              : Column(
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
                        onPressed: () => onNavigateTab(4),
                        child: const Text('Lihat profil'),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 14),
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
                value: '${store.jobs.length}',
                onTap: () => onNavigateTab(1),
              ),
              const SizedBox(height: 8),
              _SidebarStatRow(
                label: 'Kabar Pasukan',
                value: '${store.posts.length}',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Hero kaca ringkas untuk dashboard mobile: sapaan + dua statistik ringkas.
class _MobileGlassHero extends StatelessWidget {
  const _MobileGlassHero({required this.onNavigateTab});

  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    final user = store.currentUser;
    final greeting = user == null
        ? 'Selamat datang di PAMAS'
        : 'Halo, ${user.name.split(' ').first} 👋';
    final subtitle = user == null
        ? 'Portal karier resmi & kabar sesama alumni PAMAS.'
        : 'Senang melihatmu kembali. Ada kabar baru hari ini.';
    return GlassHeroCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            greeting,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: headingStyle(17),
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: bodyMutedStyle(size: 12.5)),
          const SizedBox(height: 14),
          Row(
            children: [
              _HeroStat(
                icon: Icons.work_rounded,
                value: '${store.jobs.length}',
                label: 'Lowongan aktif',
                onTap: () => onNavigateTab(1),
              ),
              const SizedBox(width: 10),
              _HeroStat(
                icon: Icons.forum_rounded,
                value: '${store.posts.length}',
                label: 'Kabar Pasukan',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.icon,
    required this.value,
    required this.label,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.brandSoft,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: AppColors.brandBorder),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: AppColors.brand),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value,
                      style: headingStyle(16, color: AppColors.brand),
                    ),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: bodyMutedStyle(size: 10.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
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
                          ? 'Masuk untuk mulai posting'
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
