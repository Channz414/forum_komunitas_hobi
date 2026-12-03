import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/friendship.dart';
import '../../providers/friend_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_chip.dart';
import '../../widgets/friend_button.dart';
import '../../widgets/interest_search.dart';
import '../../widgets/interest_tags.dart';
import '../../widgets/user_avatar.dart';
import '../profile/user_profile_screen.dart';

enum _Tab { friends, incoming, outgoing }

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});
  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  _Tab _tab = _Tab.friends;

  final _text = TextEditingController();
  Timer? _debounce;
  String _query = '';
  Set<String> _interests = {};
  List<UserLite> _results = [];
  bool _searching = false;
  int _token = 0; // untuk mengabaikan hasil pencarian yang sudah usang

  // mode pencarian aktif kalau ada teks atau ada ketertarikan terpilih
  bool get _isSearching => _query.isNotEmpty || _interests.isNotEmpty;

  @override
  void dispose() {
    _debounce?.cancel();
    _text.dispose();
    super.dispose();
  }

  // teks: ditunda 400 ms setelah user berhenti mengetik,
  // supaya tidak mengirim request di setiap huruf
  void _onTextChanged(String v) {
    setState(() => _query = v.trim());
    _scheduleSearch();
  }

  void _scheduleSearch({bool immediate = false}) {
    _debounce?.cancel();
    if (!_isSearching) {
      _token++; // batalkan pencarian yang masih berjalan
      setState(() {
        _results = [];
        _searching = false;
      });
      return;
    }
    if (immediate) {
      _run();
    } else {
      _debounce = Timer(const Duration(milliseconds: 400), _run);
    }
  }

  Future<void> _run() async {
    if (!mounted) return;
    final token = ++_token;
    final q = _query;
    final interests = _interests.toList();
    setState(() => _searching = true);
    try {
      final r = await context.read<FriendProvider>().searchUsers(
        query: q,
        interests: interests,
      );
      if (!mounted || token != _token) return;
      // yang paling banyak kesamaan ketertarikannya di atas
      final list = [...r];
      int score(UserLite u) => u.interests.where(_interests.contains).length;
      list.sort((a, b) {
        final d = score(b) - score(a);
        return d != 0
            ? d
            : a.username.toLowerCase().compareTo(b.username.toLowerCase());
      });
      setState(() {
        _results = list;
        _searching = false;
      });
    } catch (_) {
      if (mounted && token == _token) setState(() => _searching = false);
    }
  }

  Future<void> _openFilter() async {
    final mine = context.read<ProfileProvider>().interests.toSet();
    final r = await showInterestFilterSheet(
      context,
      initial: _interests,
      mine: mine,
    );
    if (r == null || !mounted) return;
    setState(() => _interests = r);
    _scheduleSearch(immediate: true);
  }

  void _removeInterest(String name) {
    setState(() => _interests = ({..._interests}..remove(name)));
    _scheduleSearch(immediate: true);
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

    final List<Widget> rows;
    final String emptyText;
    final bool busy;

    if (_isSearching) {
      // tagar yang cocok disorot: sesuai filter, atau sesuai ketertarikan saya
      final highlight = _interests.isNotEmpty ? _interests : mine;
      rows = [
        for (final u in _results)
          _row(
            context,
            id: u.id,
            username: u.username,
            avatar: u.avatarUrl,
            interests: u.interests,
            highlight: highlight,
          ),
      ];
      emptyText = 'Pengguna tidak ditemukan';
      busy = _searching;
    } else {
      final list = switch (_tab) {
        _Tab.friends => fp.friends,
        _Tab.incoming => fp.incoming,
        _Tab.outgoing => fp.outgoing,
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
        _Tab.friends => 'Belum punya teman.\nCari lewat kolom di atas, atau pakai tombol filter untuk menemukan teman sehobi.',
        _Tab.incoming => 'Tidak ada permintaan pertemanan masuk',
        _Tab.outgoing => 'Tidak ada permintaan yang sedang menunggu',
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
            child: InterestSearchBar(
              controller: _text,
              selected: _interests,
              onChanged: _onTextChanged,
              onRemove: _removeInterest,
              onFilter: _openFilter,
            ),
          ),
          // tab hanya tampil saat tidak sedang mencari
          if (!_isSearching)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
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
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await fp.fetch();
                if (_isSearching) await _run();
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
                  else if (!_isSearching && fp.error != null)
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
                    if (_isSearching)
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 10),
                        child: Text(
                          '${rows.length} pengguna ditemukan',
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
