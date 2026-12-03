import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../providers/community_provider.dart';
import '../../providers/post_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_chip.dart';
import '../../widgets/post_card.dart';
import '../../widgets/user_avatar.dart';
import '../post/create_post_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final posts = context.watch<PostProvider>();
    final communities = context.watch<CommunityProvider>().joined;
    final profile = context.watch<ProfileProvider>();
    final name = profile.username.isEmpty ? 'U' : profile.username;

    final chips = ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        AppChip(
          label: 'Semua',
          selected: posts.communityFilter == null,
          onTap: () => posts.setFilter(null),
        ),
        for (final c in communities)
          AppChip(
            label: c.name,
            selected: posts.communityFilter == c.id,
            onTap: () => posts.setFilter(c.id),
          ),
      ],
    );

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: posts.fetch,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. judul + search: ikut ter-scroll ke atas
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: SizedBox(
                              height: 46,
                              child: Image.asset(
                                'assets/images/kobbies-logo.png',
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        UserAvatar(name: name, imageUrl: profile.avatarUrl),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      onSubmitted: posts.setSearch,
                      decoration: InputDecoration(
                        hintText: 'Cari apa hari ini',
                        prefixIcon: const Icon(Icons.search),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(30),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 2. chip komunitas: menempel di atas saat di-scroll
            SliverPersistentHeader(
              pinned: true,
              delegate: _PinnedHeader(chips),
            ),
            // 3. daftar postingan
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _Composer(name: name, avatarUrl: profile.avatarUrl),
                  const SizedBox(height: 16),
                  if (posts.loading && posts.posts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (posts.error != null)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Gagal memuat: ${posts.error}'),
                    )
                  else if (posts.posts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: Text('Belum ada postingan')),
                    )
                  else
                    for (final p in posts.posts)
                      PostCard(post: p, onChanged: posts.fetch),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// pembungkus supaya sebuah widget bisa "menempel" di atas layar (sliver pinned)
class _PinnedHeader extends SliverPersistentHeaderDelegate {
  final Widget child;
  _PinnedHeader(this.child);

  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => ColoredBox(color: AppColors.bg, child: child);

  @override
  bool shouldRebuild(covariant _PinnedHeader oldDelegate) => true;
}

class _Composer extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  const _Composer({required this.name, this.avatarUrl});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const CreatePostScreen()),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: AppColors.shadow,
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            UserAvatar(name: name, imageUrl: avatarUrl, radius: 18),
            const SizedBox(width: 12),
            const Expanded(child: Text('Apa kabar hari ini?')),
            const Icon(Icons.add_circle_outline),
          ],
        ),
      ),
    );
  }
}
