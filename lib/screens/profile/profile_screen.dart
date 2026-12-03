import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/friend_provider.dart';
import '../../providers/post_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/hover_action_button.dart';
import '../../widgets/interest_tags.dart';
import '../../widgets/post_card.dart';
import '../../widgets/user_avatar.dart';
import '../friend/friend_list_screen.dart';
import '../settings/settings_screen.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final pp = context.watch<ProfileProvider>();
    final t = context.watch<SettingsProvider>().t;
    final friendCount = context.watch<FriendProvider>().friends.length;
    context.watch<PostProvider>(); // supaya like di kartu langsung ter-update
    final shownName = pp.username.isEmpty ? 'U' : pp.username;

    void open(Widget screen) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: pp.fetch,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Stack(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      UserAvatar(
                        name: shownName,
                        imageUrl: pp.avatarUrl,
                        radius: 44,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        pp.username,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(pp.email),
                      if (pp.bio != null && pp.bio!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(pp.bio!, textAlign: TextAlign.center),
                        ),
                      // tagar ketertarikan (diubah lewat Edit profil)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: pp.interests.isNotEmpty
                            ? InterestTags(
                                tags: pp.interests,
                                alignment: WrapAlignment.center,
                              )
                            : TextButton(
                                onPressed: () =>
                                    open(const EditProfileScreen()),
                                child: Text(t('profile.interestsHint')),
                              ),
                      ),
                      // ketuk jumlah teman -> daftar teman (hanya terlihat oleh sendiri)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => open(const FriendListScreen()),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                t('profile.friendCount', {'n': '$friendCount'}),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // pojok kanan atas: Pengaturan, dan Edit di bawahnya
                Positioned(
                  top: 0,
                  right: 0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      HoverActionButton(
                        icon: Icons.settings_outlined,
                        label: t('profile.settings'),
                        onTap: () => open(const SettingsScreen()),
                      ),
                      const SizedBox(height: 8),
                      HoverActionButton(
                        icon: Icons.edit_outlined,
                        label: t('profile.edit'),
                        onTap: () => open(const EditProfileScreen()),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              t('profile.myPosts', {'n': '${pp.posts.length}'}),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (pp.loading && pp.posts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (pp.error != null)
              Text(t('profile.loadFailed', {'e': '${pp.error}'}))
            else if (pp.posts.isEmpty)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: Text(t('profile.noPosts'))),
              )
            else
              for (final p in pp.posts) PostCard(post: p, onChanged: pp.fetch),
          ],
        ),
      ),
    );
  }
}
