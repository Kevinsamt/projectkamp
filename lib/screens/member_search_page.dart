import 'package:flutter/material.dart';
import 'package:sambung_app/screens/documents_page.dart';
import 'package:sambung_app/screens/login_screen.dart';
import 'package:sambung_app/state/portal_store.dart';
import 'package:sambung_app/theme/app_colors.dart';
import 'package:sambung_app/widgets/feed_widgets.dart';
import 'package:sambung_app/widgets/profile_details.dart';

/// Kolom pencarian anggota di atas feed Beranda. Ketuk → halaman pencarian.
class MemberSearchBar extends StatelessWidget {
  const MemberSearchBar({super.key});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('member-search-bar'),
      onTap: () => Navigator.of(
        context,
      ).push(MaterialPageRoute<void>(builder: (_) => const MemberSearchPage())),
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: const Row(
          children: [
            Icon(Icons.search_rounded, color: AppColors.textMuted, size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Cari anggota',
                style: TextStyle(color: AppColors.textMuted, fontSize: 13.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cari anggota PAMAS berdasarkan nama. Admin disembunyikan dan kontak
/// (email/WA) sengaja tidak ditampilkan ke publik.
class MemberSearchPage extends StatefulWidget {
  const MemberSearchPage({super.key});

  @override
  State<MemberSearchPage> createState() => _MemberSearchPageState();
}

class _MemberSearchPageState extends State<MemberSearchPage> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    if (store.currentUser == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          title: Text('Cari anggota', style: headingStyle(18)),
        ),
        body: const _MemberLockedBody(
          title: 'Masuk untuk mencari anggota PAMAS',
          message:
              'Direktori anggota hanya tersedia bagi anggota PAMAS yang sudah masuk.',
        ),
      );
    }
    final results = store.searchMembers(_controller.text);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: TextField(
          key: const Key('member-search-input'),
          controller: _controller,
          autofocus: true,
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Cari nama atau universitas',
            hintStyle: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 14,
            ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            suffixIcon: _controller.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Hapus pencarian',
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => setState(_controller.clear),
                  ),
          ),
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.divider),
        ),
      ),
      body: results.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Anggota tidak ditemukan.',
                  style: bodyMutedStyle(size: 13.5),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: results.length,
              separatorBuilder: (_, _) => const Divider(
                height: 1,
                indent: 72,
                color: AppColors.divider,
              ),
              itemBuilder: (context, i) {
                final user = results[i];
                return ListTile(
                  leading: UserAvatar(name: user.name, avatarData: user.avatarData),
                  title: Text(
                    user.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    [
                      if (user.university.isNotEmpty) user.university,
                      '${store.posts.where((p) => p.authorId == user.id).length}'
                          ' postingan',
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => openMemberProfile(context, user.id),
                );
              },
            ),
    );
  }
}

void openMemberProfile(BuildContext context, String userId) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => MemberProfilePage(userId: userId)),
  );
}

/// Profil publik anggota: identitas singkat + postingannya.
class MemberProfilePage extends StatelessWidget {
  const MemberProfilePage({required this.userId, super.key});

  final String userId;

  @override
  Widget build(BuildContext context) {
    final store = PortalScope.of(context);
    if (store.currentUser == null) {
      return Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          title: Text('Profil Anggota', style: headingStyle(18)),
        ),
        body: const _MemberLockedBody(
          title: 'Masuk untuk melihat profil anggota',
          message:
              'Profil anggota hanya dapat dilihat setelah masuk sebagai anggota PAMAS.',
        ),
      );
    }
    // Staff/admin boleh melihat info anggota mana pun (mis. dari inbox CS),
    // termasuk yang tak tampil di pencarian publik.
    final isMod = store.currentUser?.canModerate ?? false;
    final user =
        store.publicMemberById(userId) ?? (isMod ? store.userById(userId) : null);
    final posts = store.posts.where((p) => p.authorId == userId).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Profil Anggota', style: headingStyle(18)),
      ),
      body: user == null
          ? const Center(child: Text('Anggota tidak ditemukan.'))
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      UserAvatar(name: user.name, avatarData: user.avatarData, size: 62),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(user.name, style: headingStyle(19)),
                            const SizedBox(height: 4),
                            if (user.university.isNotEmpty) ...[
                              Row(
                                children: [
                                  const Icon(
                                    Icons.school_outlined,
                                    size: 15,
                                    color: AppColors.textSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      user.university,
                                      style: bodyMutedStyle(size: 13),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                            ],
                            Text(
                              'Anggota PAMAS · ${posts.length} postingan',
                              style: bodyMutedStyle(size: 12.5),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ProfileDetailsCard(
                  user: user,
                  showUniversity: false,
                  showPrivate: isMod,
                ),
                if (user.documents.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  UserDocumentsSection(
                    userId: user.id,
                    documents: user.documents,
                  ),
                ],
                const SizedBox(height: 18),
                Text('Postingan', style: headingStyle(16)),
                const SizedBox(height: 10),
                if (posts.isEmpty)
                  Text('Belum ada postingan.', style: bodyMutedStyle(size: 13)),
                for (final post in posts) ...[
                  FeedPostCard(key: ValueKey(post.id), post: post),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _MemberLockedBody extends StatelessWidget {
  const _MemberLockedBody({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              size: 38,
              color: AppColors.textMuted,
            ),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: headingStyle(16)),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: bodyMutedStyle(size: 13),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => openLoginScreen(context),
              child: const Text('Masuk / Daftar'),
            ),
          ],
        ),
      ),
    );
  }
}
