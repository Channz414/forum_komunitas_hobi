import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../models/community_member.dart';
import '../../providers/community_detail_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/user_avatar.dart';
import '../profile/user_profile_screen.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});
  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  late Future<List<CommunityMember>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<CommunityDetailProvider>().fetchMembers();
  }

  Future<void> _reload() async {
    final f = context.read<CommunityDetailProvider>().fetchMembers();
    setState(() {
      _future = f;
    });
    try {
      await f;
    } catch (_) {}
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _setModerator(CommunityMember m, bool make) async {
    final p = context.read<CommunityDetailProvider>();
    final ok = await confirmDialog(
      context,
      title: make
          ? 'Jadikan ${m.username} moderator?'
          : 'Cabut moderator ${m.username}?',
      message: make
          ? 'Moderator bisa menghapus postingan anggota lain di komunitas ini.'
          : '${m.username} tidak lagi bisa menghapus postingan anggota lain.',
      confirmLabel: make ? 'Jadikan moderator' : 'Cabut',
      destructive: !make,
    );
    if (!ok || !mounted) return;
    try {
      if (make) {
        await p.addModerator(m.userId);
      } else {
        await p.removeModerator(m.userId);
      }
      if (!mounted) return;
      _snack(
        make
            ? '${m.username} sekarang moderator'
            : 'Moderator ${m.username} dicabut',
      );
      await _reload();
    } catch (e) {
      if (mounted) _snack('Gagal: $e');
    }
  }

  Widget _badge(String text, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
    ),
  );

  Widget? _trailing(CommunityMember m, bool viewerIsOwner) {
    final Widget? badge = m.isOwner
        ? _badge('Pemilik', AppColors.teal, AppColors.tealText)
        : m.isModerator
        ? _badge('Moderator', AppColors.chip, AppColors.ink)
        : null;

    // hanya pemilik yang melihat menu, dan pemilik tidak punya menu untuk dirinya
    final Widget? menu = (viewerIsOwner && !m.isOwner)
        ? PopupMenuButton<bool>(
            tooltip: 'Opsi',
            icon: const Icon(Icons.more_vert),
            onSelected: (make) => _setModerator(m, make),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: !m.isModerator,
                child: Text(
                  m.isModerator ? 'Cabut moderator' : 'Jadikan moderator',
                ),
              ),
            ],
          )
        : null;

    if (badge == null && menu == null) return null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [if (badge != null) badge, if (menu != null) menu],
    );
  }

  @override
  Widget build(BuildContext context) {
    final myId = supabase.auth.currentUser?.id;
    final viewerIsOwner =
        context.read<CommunityDetailProvider>().info?.isOwner == true;

    return Scaffold(
      appBar: AppBar(title: const Text('Anggota')),
      body: FutureBuilder<List<CommunityMember>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Gagal memuat: ${snap.error}'));
          }
          final members = snap.data ?? [];
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 4),
                  child: Text(
                    '${members.length} anggota',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (viewerIsOwner)
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 12),
                    child: Text(
                      'Ketuk ⋮ pada anggota untuk menjadikannya moderator',
                      style: TextStyle(fontSize: 12),
                    ),
                  )
                else
                  const SizedBox(height: 8),
                for (final m in members)
                  AppCard(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: EdgeInsets.zero,
                    child: ListTile(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => UserProfileScreen(
                            userId: m.userId,
                            username: m.username,
                          ),
                        ),
                      ),
                      leading: UserAvatar(
                        name: m.username,
                        imageUrl: m.avatarUrl,
                        radius: 22,
                      ),
                      title: Text(
                        m.userId == myId ? '${m.username} (Anda)' : m.username,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      trailing: _trailing(m, viewerIsOwner),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
