import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/community.dart';
import '../../providers/community_provider.dart';
import '../../providers/post_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/community_card.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/interest_search.dart';
import '../../widgets/user_avatar.dart';
import 'community_detail_screen.dart';
import 'create_community_screen.dart';

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});
  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  final _text = TextEditingController();
  String _query = '';
  Set<String> _tags = {};

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _toggle(Community c) async {
    // keluar butuh konfirmasi, gabung langsung
    if (c.joined) {
      final ok = await confirmDialog(
        context,
        title: 'Keluar dari ${c.name}?',
        message:
            'Postingan komunitas ini tidak akan muncul lagi di beranda '
            'Anda. Anda bisa bergabung lagi kapan saja.',
        confirmLabel: 'Keluar',
      );
      if (!ok || !mounted) return;
    }
    await context.read<CommunityProvider>().toggleJoin(c);
    if (!mounted) return;
    // feed Home bergantung pada komunitas yang diikuti, jadi refresh
    context.read<PostProvider>().fetch();
  }

  void _open(Community c) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => CommunityDetailScreen(communityId: c.id, name: c.name),
    ),
  );

  void _create() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const CreateCommunityScreen()),
  );

  Future<void> _openFilter() async {
    final mine = context.read<ProfileProvider>().interests.toSet();
    final r = await showInterestFilterSheet(
      context,
      initial: _tags,
      mine: mine,
      title: 'Filter tag komunitas',
      subtitle: 'Pilih tag untuk menemukan komunitas yang sesuai',
    );
    if (r != null && mounted) setState(() => _tags = r);
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<CommunityProvider>();
    final profile = context.watch<ProfileProvider>();
    final q = _query.toLowerCase();
    final searching = q.isNotEmpty || _tags.isNotEmpty;

    // teks dicocokkan ke nama dan tag; filter tag: minimal satu tag cocok
    bool match(Community c) {
      final textOk =
          q.isEmpty ||
          c.name.toLowerCase().contains(q) ||
          c.tags.any((t) => t.toLowerCase().contains(q));
      final tagOk = _tags.isEmpty || c.tags.any(_tags.contains);
      return textOk && tagOk;
    }

    final mine = prov.all.where((c) => c.joined && match(c)).toList();
    // komunitas milik sendiri di paling atas, sisanya tetap urut jumlah anggota
    final joined = [
      ...mine.where((c) => c.isOwner),
      ...mine.where((c) => !c.isOwner),
    ];
    final others = prov.all.where((c) => !c.joined && match(c)).toList();
    final name = profile.username.isEmpty ? 'U' : profile.username;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: prov.fetch,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Komunitas',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  UserAvatar(name: name, imageUrl: profile.avatarUrl),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: InterestSearchBar(
                controller: _text,
                selected: _tags,
                hint: 'Cari nama atau tag komunitas',
                filterTooltip: 'Filter tag',
                onChanged: (v) => setState(() => _query = v.trim()),
                onRemove: (t) =>
                    setState(() => _tags = ({..._tags}..remove(t))),
                onFilter: _openFilter,
              ),
            ),
            InkWell(
              onTap: _create,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: const BoxDecoration(
                  border: Border.symmetric(
                    horizontal: BorderSide(color: AppColors.ink),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.add, size: 28),
                    SizedBox(width: 12),
                    Text(
                      'Buat Komunitas Anda Sendiri',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (prov.loading && prov.all.isEmpty)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (searching && joined.isEmpty && others.isEmpty && !prov.loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: Text('Komunitas tidak ditemukan')),
              ),
            if (!searching || joined.isNotEmpty)
              _sectionTitle('Komunitas yang Anda Ikuti'),
            if (!searching && joined.isEmpty && !prov.loading)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text('Belum ada komunitas yang diikuti'),
              ),
            for (final c in joined)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: CommunityCard(
                  community: c,
                  highlight: _tags,
                  actionLabel: c.isOwner ? null : 'Keluar',
                  onAction: () => _toggle(c),
                  onTap: () => _open(c),
                ),
              ),
            if (others.isNotEmpty) _sectionTitle('Jelajahi Komunitas'),
            for (final c in others)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: CommunityCard(
                  community: c,
                  highlight: _tags,
                  actionLabel: 'Gabung',
                  onAction: () => _toggle(c),
                  onTap: () => _open(c),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
    child: Text(
      t,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
    ),
  );
}
