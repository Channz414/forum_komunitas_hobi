import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/interests.dart';
import '../../models/friendship.dart';
import '../../providers/friend_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_chip.dart';
import '../../widgets/friend_button.dart';
import '../../widgets/interest_tags.dart';
import '../../widgets/user_avatar.dart';
import '../profile/user_profile_screen.dart';

enum _Tab { discover, friends, incoming, outgoing }

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  _Tab _tab = _Tab.discover;

  // pencarian berdasarkan username
  final _search = TextEditingController();
  Timer? _debounce;
  List<UserLite> _results = [];
  bool _searching = false;
  String _query = '';

  // pencarian berdasarkan ketertarikan
  Set<String> _filter = {};
  List<UserLite> _discover = [];
  bool _discovering = false;
  int _discoverToken = 0;

  @override
  void initState() {
    super.initState();
    // filter awal = ketertarikan saya sendiri
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _setFilter(context.read<ProfileProvider>().interests.toSet());
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  // ---------- ketertarikan ----------
  void _setFilter(Set<String> f) {
    setState(() => _filter = f);
    _loadDiscover();
  }

  void _toggleInterest(String name) {
    final next = {..._filter};
    if (!next.remove(name)) next.add(name);
    _setFilter(next);
  }

  Future<void> _loadDiscover() async {
    final token = ++_discoverToken; // untuk mengabaikan hasil yang sudah usang
    if (_filter.isEmpty) {
      setState(() {
        _discover = [];
        _discovering = false;
      });
      return;
    }
    setState(() => _discovering = true);
    try {
      final r = await context.read<FriendProvider>().searchByInterests(
        _filter.toList(),
      );
      if (!mounted || token != _discoverToken) return;
      setState(() {
        _discover = r;
        _discovering = false;
      });
    } catch (_) {
      if (mounted && token == _discoverToken) {
        setState(() => _discovering = false);
      }
    }
  }

  // yang paling banyak kesamaannya di atas, teman yang sudah diterima disembunyikan
  List<UserLite> _discoverList(FriendProvider fp) {
    final list = _discover
        .where((u) => fp.relationWith(u.id)?.isAccepted != true)
        .toList();
    int score(UserLite u) => u.interests.where(_filter.contains).length;
    list.sort((a, b) {
      final d = score(b) - score(a);
      return d != 0
          ? d
          : a.username.toLowerCase().compareTo(b.username.toLowerCase());
    });
    return list;
  }

  // ---------- username ----------
  // pencarian ditunda 400 ms setelah user berhenti mengetik,
  // supaya tidak mengirim request di setiap huruf
  void _onChanged(String v) {
    _debounce?.cancel();
    final q = v.trim();
    setState(() {
      _query = q;
      if (q.isEmpty) {
        _results = [];
        _searching = false;
      }
    });
    if (q.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted) return;
      setState(() => _searching = true);
      try {
        final r = await context.read<FriendProvider>().searchUsers(q);
        if (!mounted || _query != q) return;
        setState(() {
          _results = r;
          _searching = false;
        });
      } catch (_) {
        if (mounted) setState(() => _searching = false);
      }
    });
  }

  Widget _row(
    BuildContext context, {
    required String id,
    required String username,
    String? avatar,
    List<String> interests = const [],
    Set<String> highlight = const {},
  }) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => UserProfileScreen(userId: id, username: username),
        ),
      ),
      child: AppCard(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            UserAvatar(name: username, imageUrl: avatar, radius: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (interests.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: InterestTags(
                        tags: interests,
                        highlight: highlight,
                        maxShown: 4,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FriendButton(userId: id, username: username, compact: true),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fp = context.watch<FriendProvider>();
    final profile = context.watch<ProfileProvider>();
    final name = profile.username.isEmpty ? 'U' : profile.username;
    final mine = profile.interests.toSet();
    final filterIsMine =
        mine.isNotEmpty &&
        _filter.length == mine.length &&
        _filter.containsAll(mine);

    final List<Widget> rows;
    final String emptyText;
    final bool busy;

    if (_query.isNotEmpty) {
      rows = [
        for (final u in _results)
          _row(
            context,
            id: u.id,
            username: u.username,
            avatar: u.avatarUrl,
            interests: u.interests,
            highlight: mine,
          ),
      ];
      emptyText = 'Pengguna tidak ditemukan';
      busy = _searching;
    } else if (_tab == _Tab.discover) {
      rows = [
        for (final u in _discoverList(fp))
          _row(
            context,
            id: u.id,
            username: u.username,
            avatar: u.avatarUrl,
            interests: u.interests,
            highlight: _filter,
          ),
      ];
      emptyText = _filter.isEmpty
          ? 'Pilih ketertarikan di atas untuk mencari teman'
          : 'Belum ada pengguna lain dengan ketertarikan ini';
      busy = _discovering;
    } else {
      final list = switch (_tab) {
        _Tab.friends => fp.friends,
        _Tab.incoming => fp.incoming,
        _ => fp.outgoing,
      };
      rows = [
        for (final f in list)
          _row(
            context,
            id: f.otherId,
            username: f.otherUsername,
            avatar: f.otherAvatar,
          ),
      ];
      emptyText = switch (_tab) {
        _Tab.friends =>
          'Belum punya teman.\nCoba tab Temukan untuk cari teman sehobi.',
        _Tab.incoming => 'Tidak ada permintaan pertemanan masuk',
        _ => 'Tidak ada permintaan yang sedang menunggu',
      };
      busy = fp.loading && fp.all.isEmpty;
    }

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Teman',
                    style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                ),
                UserAvatar(name: name, imageUrl: profile.avatarUrl),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: _search,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: 'Cari pengguna berdasarkan username',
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
          ),
          if (_query.isEmpty) ...[
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  AppChip(
                    label: 'Temukan',
                    selected: _tab == _Tab.discover,
                    onTap: () => setState(() => _tab = _Tab.discover),
                  ),
                  AppChip(
                    label: 'Teman (${fp.friends.length})',
                    selected: _tab == _Tab.friends,
                    onTap: () => setState(() => _tab = _Tab.friends),
                  ),
                  AppChip(
                    label: 'Permintaan (${fp.incoming.length})',
                    selected: _tab == _Tab.incoming,
                    onTap: () => setState(() => _tab = _Tab.incoming),
                  ),
                  AppChip(
                    label: 'Terkirim (${fp.outgoing.length})',
                    selected: _tab == _Tab.outgoing,
                    onTap: () => setState(() => _tab = _Tab.outgoing),
                  ),
                ],
              ),
            ),
            // filter ketertarikan, hanya di tab Temukan
            if (_tab == _Tab.discover)
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    AppChip(
                      label: 'Ketertarikanku',
                      selected: filterIsMine,
                      onTap: () => _setFilter(mine),
                    ),
                    for (final i in kInterests)
                      AppChip(
                        label: '${i.emoji} ${i.name}',
                        selected: _filter.contains(i.name),
                        onTap: () => _toggleInterest(i.name),
                      ),
                  ],
                ),
              ),
          ],
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await fp.fetch();
                if (_tab == _Tab.discover) await _loadDiscover();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  if (busy)
                    const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_query.isEmpty &&
                      _tab != _Tab.discover &&
                      fp.error != null)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Gagal memuat: ${fp.error}'),
                    )
                  else if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(40),
                      child: Center(
                        child: Text(emptyText, textAlign: TextAlign.center),
                      ),
                    )
                  else ...[
                    if (_query.isEmpty && _tab == _Tab.discover)
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 10),
                        child: Text(
                          '${rows.length} pengguna cocok',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ...rows,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
