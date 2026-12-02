import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/map_utils.dart';
import '../../core/theme.dart';
import '../../models/event.dart';
import '../../providers/event_detail_provider.dart';
import '../../providers/event_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/profile_link.dart';
import '../../widgets/user_avatar.dart';
import '../community/community_detail_screen.dart';
import '../profile/user_profile_screen.dart';
import 'location_picker_screen.dart';

class EventDetailScreen extends StatelessWidget {
  final Event event; // data awal, ditampilkan selagi versi terbaru dimuat
  const EventDetailScreen({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => EventDetailProvider(event.id)..fetch(),
      child: _EventDetailView(initial: event),
    );
  }
}

class _EventDetailView extends StatelessWidget {
  final Event initial;
  const _EventDetailView({required this.initial});

  Future<void> _toggle(BuildContext context) async {
    final p = context.read<EventDetailProvider>();
    final ep = context.read<EventProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await p.toggleAttend();
      ep.fetch(); // sinkronkan layar Event utama
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  Widget _infoRow(IconData icon, Widget child) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 12),
        Expanded(child: child),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.watch<EventDetailProvider>();
    final e = p.event ?? initial;
    final myId = supabase.auth.currentUser?.id;
    final d = e.startsAt;

    if (p.gone) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail Event')),
        body: const Center(child: Text('Event tidak ditemukan')),
      );
    }

    final hasLocationText = e.location != null && e.location!.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Event')),
      body: RefreshIndicator(
        onRefresh: p.fetch,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            // chip komunitas -> layar komunitas
            Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CommunityDetailScreen(
                      communityId: e.communityId,
                      name: e.communityName,
                    ),
                  ),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.chip,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.chipBorder),
                  ),
                  child: Text(
                    e.communityName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              e.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                children: [
                  _infoRow(
                    Icons.calendar_today_outlined,
                    Text(formatTanggal(d)),
                  ),
                  _infoRow(Icons.schedule, Text('${formatJam(d)} WIB')),
                  if (hasLocationText)
                    _infoRow(Icons.place_outlined, Text(e.location!)),
                  if (e.createdBy.isNotEmpty && e.creatorUsername != null)
                    _infoRow(
                      Icons.person_outline,
                      ProfileLink(
                        userId: e.createdBy,
                        username: e.creatorUsername,
                        child: Row(
                          children: [
                            UserAvatar(
                              name: e.creatorUsername!,
                              imageUrl: e.creatorAvatar,
                              radius: 12,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Dibuat oleh ${e.creatorUsername}',
                                style: const TextStyle(
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  _infoRow(
                    Icons.people_outline,
                    Text('${e.attendeeCount} peserta'),
                  ),
                ],
              ),
            ),
            // pratinjau peta, hanya kalau event punya koordinat
            if (e.hasCoordinates) ...[
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => LocationPickerScreen(
                      initialLat: e.latitude,
                      initialLng: e.longitude,
                      initialAddress: e.location,
                      readOnly: true,
                    ),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: 180,
                    // IgnorePointer: peta tidak menangkap gestur, jadi ketukan
                    // diteruskan ke GestureDetector di atasnya
                    child: IgnorePointer(
                      child: FlutterMap(
                        options: MapOptions(
                          initialCenter: LatLng(e.latitude!, e.longitude!),
                          initialZoom: 15,
                          interactionOptions: const InteractionOptions(
                            flags: InteractiveFlag.none,
                          ),
                        ),
                        children: [
                          TileLayer(
                            urlTemplate: kTileUrl,
                            userAgentPackageName: kMapPackage,
                          ),
                          MarkerLayer(
                            markers: [
                              Marker(
                                point: LatLng(e.latitude!, e.longitude!),
                                width: 48,
                                height: 48,
                                alignment: Alignment.topCenter,
                                child: const Icon(
                                  Icons.location_on,
                                  size: 44,
                                  color: Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  'Ketuk peta untuk memperbesar · © OpenStreetMap',
                  style: TextStyle(fontSize: 11),
                ),
              ),
            ],
            if (e.description != null && e.description!.isNotEmpty) ...[
              const SizedBox(height: 16),
              const Text(
                'Deskripsi',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(e.description!),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: e.isPast
                  ? const FilledButton(
                      onPressed: null,
                      child: Text('Event sudah selesai'),
                    )
                  : e.joinedByMe
                  ? OutlinedButton(
                      onPressed: p.event == null
                          ? null
                          : () => _toggle(context),
                      child: const Text('Terdaftar ✓ (ketuk untuk batal)'),
                    )
                  : FilledButton(
                      onPressed: p.event == null
                          ? null
                          : () => _toggle(context),
                      child: const Text('Ikut event'),
                    ),
            ),
            const SizedBox(height: 24),
            Text(
              'Peserta (${p.participants.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (p.loading && p.participants.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (p.error != null && p.participants.isEmpty)
              Text('Gagal memuat peserta: ${p.error}')
            else if (p.participants.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: Text('Belum ada peserta')),
              )
            else
              for (final u in p.participants)
                AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => UserProfileScreen(
                          userId: u.userId,
                          username: u.username,
                        ),
                      ),
                    ),
                    leading: UserAvatar(
                      name: u.username,
                      imageUrl: u.avatarUrl,
                      radius: 22,
                    ),
                    title: Text(
                      u.userId == myId ? '${u.username} (Anda)' : u.username,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    trailing: u.userId == e.createdBy
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.teal,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Penyelenggara',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.tealText,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
