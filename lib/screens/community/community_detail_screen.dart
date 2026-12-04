import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme.dart';
import '../../models/community.dart';
import '../../models/event.dart';
import '../../providers/community_detail_provider.dart';
import '../../providers/community_provider.dart';
import '../../providers/event_provider.dart';
import '../../providers/post_provider.dart';
import '../../widgets/app_chip.dart';
import '../../widgets/community_card.dart' show formatNumber;
import '../../widgets/confirm_dialog.dart';
import '../../widgets/event_card.dart';
import '../../widgets/post_card.dart';
import '../../widgets/post_composer.dart';
import '../../widgets/profile_link.dart';
import 'edit_community_screen.dart';
import 'members_screen.dart';
import '../../widgets/interest_tags.dart';

const _reportReasons = [
  'Spam',
  'Ujaran kebencian atau pelecehan',
  'Konten tidak pantas',
  'Informasi palsu (hoax)',
  'Lainnya',
];

enum _Action { members, edit, delete, report, leave }

class CommunityDetailScreen extends StatelessWidget {
  final String communityId;
  final String? name; // judul sementara selagi loading
  const CommunityDetailScreen({
    super.key,
    required this.communityId,
    this.name,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CommunityDetailProvider(communityId)..fetch(),
      child: _CommunityDetailView(fallbackName: name),
    );
  }
}

class _CommunityDetailView extends StatelessWidget {
  final String? fallbackName;
  const _CommunityDetailView({this.fallbackName});

  // dialog gabung: aturan ditampilkan dan harus disetujui dulu
  Future<bool> _confirmJoin(BuildContext context, Community c) async {
    final rules = c.ruleList;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Gabung ke ${c.name}?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (rules.isEmpty)
                const Text('Anda akan bergabung ke komunitas ini.')
              else ...[
                const Text(
                  'Dengan bergabung, Anda setuju mengikuti aturan komunitas:',
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < rules.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('${i + 1}. ${rules[i]}'),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(rules.isEmpty ? 'Gabung' : 'Setuju & Gabung'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _toggle(BuildContext context) async {
    final p = context.read<CommunityDetailProvider>();
    final cp = context.read<CommunityProvider>();
    final pp = context.read<PostProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final c = p.info;
    if (c == null) return;

    if (c.joined) {
      // keluar butuh konfirmasi
      final ok = await confirmDialog(
        context,
        title: 'Keluar dari ${c.name}?',
        message:
            'Postingan komunitas ini tidak akan muncul lagi di beranda '
            'Anda. Anda bisa bergabung lagi kapan saja.',
        confirmLabel: 'Keluar',
      );
      if (!ok) return;
    } else {
      // gabung: tampilkan aturan dulu
      if (!await _confirmJoin(context, c)) return;
    }
    try {
      await p.toggleJoin();
      cp.fetch();
      pp.fetch(); // feed Home bergantung pada komunitas yang diikuti
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  // tombol Ikut di kartu event. Event di layar ini salinan sendiri,
  // jadi layar Event utama di-fetch ulang supaya ikut sinkron
  Future<void> _toggleEvent(BuildContext context, Event e) async {
    final ep = context.read<EventProvider>();
    await ep.toggleAttend(e);
    ep.fetch();
  }

  void _members(BuildContext context) {
    final p = context.read<CommunityDetailProvider>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: p,
          child: const MembersScreen(),
        ),
      ),
    );
  }

  void _edit(BuildContext context) {
    final p = context.read<CommunityDetailProvider>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: p,
          child: const EditCommunityScreen(),
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context) async {
    final p = context.read<CommunityDetailProvider>();
    final cp = context.read<CommunityProvider>();
    final pp = context.read<PostProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final ok = await confirmDialog(
      context,
      title: 'Hapus komunitas?',
      message:
          'Semua postingan dan event di komunitas ini ikut terhapus permanen.',
      confirmLabel: 'Hapus',
    );
    if (!ok) return;
    try {
      await p.delete();
      cp.fetch();
      pp.fetch();
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Komunitas dihapus')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
    }
  }

  Future<void> _report(BuildContext context) async {
    final p = context.read<CommunityDetailProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Alasan melaporkan komunitas',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            for (final r in _reportReasons)
              ListTile(title: Text(r), onTap: () => Navigator.pop(ctx, r)),
          ],
        ),
      ),
    );
    if (reason == null) return;
    try {
      await p.report(reason);
      messenger.showSnackBar(
        const SnackBar(content: Text('Laporan terkirim, terima kasih')),
      );
    } on PostgrestException catch (e) {
      // 23505 = unique violation (sudah pernah melapor)
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.code == '23505'
                ? 'Anda sudah melaporkan komunitas ini'
                : 'Gagal melapor: ${e.message}',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal melapor: $e')));
    }
  }

  Widget _stat(IconData icon, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [Icon(icon, size: 18), const SizedBox(width: 6), Text(text)],
  );

  // kartu "Tentang & Aturan": terbuka untuk yang belum gabung,
  // ringkas (bisa dibuka) untuk anggota
  Widget _aboutCard(BuildContext context, Community c) {
    final about = (c.about != null && c.about!.trim().isNotEmpty)
        ? c.about!.trim()
        : (c.description ?? '').trim();
    final rules = c.ruleList;
    const heading = TextStyle(fontSize: 14, fontWeight: FontWeight.w800);

    return Container(
      margin: const EdgeInsets.only(top: 16),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: AppColors.shadow, blurRadius: 6)],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: ValueKey('about_${c.id}'),
          initiallyExpanded: !c.joined,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          collapsedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: const Text(
            'Tentang & Aturan Komunitas',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          children: [
            const Text('Tentang komunitas', style: heading),
            const SizedBox(height: 6),
            Text(about.isEmpty ? 'Belum ada perkenalan komunitas.' : about),
            const SizedBox(height: 16),
            const Text('Aturan komunitas', style: heading),
            const SizedBox(height: 8),
            if (rules.isEmpty)
              const Text('Belum ada aturan.')
            else
              for (var i = 0; i < rules.length; i++)
                _RuleRow(number: i + 1, text: rules[i]),
            if (c.isOwner && (about.isEmpty || rules.isEmpty))
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Lengkapi lewat menu ⋯ → Edit komunitas',
                  style: TextStyle(fontSize: 12, fontStyle: FontStyle.italic),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<CommunityDetailProvider>();
    context.watch<PostProvider>(); // supaya like di kartu ikut ter-update
    context.watch<EventProvider>(); // supaya tombol Ikut ikut ter-update
    final c = p.info;

    final children = <Widget>[];
    if (c == null) {
      children.add(
        Padding(
          padding: const EdgeInsets.all(40),
          child: Center(
            child: p.loading
                ? const CircularProgressIndicator()
                : Text(
                    p.gone
                        ? 'Komunitas tidak ditemukan'
                        : 'Gagal memuat: ${p.error}',
                  ),
          ),
        ),
      );
    } else {
      final hasAbout = c.about != null && c.about!.trim().isNotEmpty;
      final hasDesc = c.description != null && c.description!.isNotEmpty;

      children.addAll([
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: c.imageUrl != null && c.imageUrl!.isNotEmpty
              ? Image.network(
                  c.imageUrl!,
                  height: 160,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _bannerPlaceholder(),
                )
              : _bannerPlaceholder(),
        ),
        const SizedBox(height: 16),
        Text(
          c.name,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            _stat(
              Icons.people_outline,
              '${formatNumber(c.memberCount)} Anggota',
            ),
            _stat(Icons.article_outlined, '${c.postCount} Postingan'),
            _stat(Icons.event_outlined, '${c.eventCount} Event'),
          ],
        ),
        if (c.tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: InterestTags(tags: c.tags),
          ),
        if (hasAbout && hasDesc)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(c.description!),
          ),
        if (c.ownerId != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: ProfileLink(
              userId: c.ownerId!,
              username: c.ownerUsername,
              child: Text(
                'Dibuat oleh ${c.ownerUsername ?? '-'}',
                style: const TextStyle(
                  fontSize: 12,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ),
        const SizedBox(height: 16),
        // bukan anggota: tombol Gabung (tab apa pun)
        if (!c.joined)
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => _toggle(context),
              child: const Text('Gabung'),
            ),
          ),
        _aboutCard(context, c),
        const SizedBox(height: 16),
        // chip tab: Postingan / Event
        Row(
          children: [
            AppChip(
              label: 'Postingan',
              selected: p.tab == CommunityTab.posts,
              onTap: () => p.setTab(CommunityTab.posts),
            ),
            AppChip(
              label: 'Event (${p.events.length})',
              selected: p.tab == CommunityTab.events,
              onTap: () => p.setTab(CommunityTab.events),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ]);

      if (p.tab == CommunityTab.posts) {
        if (c.joined) {
          children.addAll([
            PostComposer(
              communityId: c.id,
              hint: 'Bagikan sesuatu ke ${c.name}...',
              onPosted: p.fetch,
            ),
            const SizedBox(height: 16),
          ]);
        }
        if (!c.joined) {
          children.add(
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text('Gabung komunitas ini untuk melihat postingannya'),
              ),
            ),
          );
        } else if (p.posts.isEmpty) {
          children.add(
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Belum ada postingan')),
            ),
          );
        } else {
          for (final post in p.posts) {
            children.add(
              PostCard(post: post, onChanged: p.fetch, linkCommunity: false),
            );
          }
        }
      } else {
        final events = p.sortedEvents;
        if (events.isEmpty) {
          children.add(
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Belum ada event di komunitas ini')),
            ),
          );
        } else {
          for (final e in events) {
            children.add(
              EventCard(event: e, onToggle: () => _toggleEvent(context, e)),
            );
          }
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(c?.name ?? fallbackName ?? 'Komunitas'),
        actions: [
          if (c != null)
            PopupMenuButton<_Action>(
              tooltip: 'Opsi',
              onSelected: (a) {
                switch (a) {
                  case _Action.members:
                    _members(context);
                  case _Action.edit:
                    _edit(context);
                  case _Action.delete:
                    _delete(context);
                  case _Action.report:
                    _report(context);
                  case _Action.leave:
                    _toggle(context);
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: _Action.members,
                  child: Text('Lihat anggota'),
                ),
                if (c.isOwner) ...[
                  const PopupMenuItem(
                    value: _Action.edit,
                    child: Text('Edit komunitas'),
                  ),
                  const PopupMenuItem(
                    value: _Action.delete,
                    child: Text(
                      'Hapus komunitas',
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                ] else ...[
                  const PopupMenuItem(
                    value: _Action.report,
                    child: Text('Laporkan komunitas'),
                  ),
                  if (c.joined)
                    const PopupMenuItem(
                      value: _Action.leave,
                      child: Text(
                        'Keluar dari komunitas',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                ],
              ],
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: p.fetch,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: children,
        ),
      ),
    );
  }

  Widget _bannerPlaceholder() => Container(
    height: 160,
    width: double.infinity,
    color: const Color(0xFFD9D9D9),
    child: const Icon(Icons.groups, size: 56, color: Colors.white),
  );
}

class _RuleRow extends StatelessWidget {
  final int number;
  final String text;
  const _RuleRow({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.chip,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
