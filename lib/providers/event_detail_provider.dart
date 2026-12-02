import 'package:flutter/material.dart';

import '../core/config.dart';
import '../models/event.dart';

class EventParticipant {
  final String userId, username;
  final String? avatarUrl;
  EventParticipant({
    required this.userId,
    required this.username,
    this.avatarUrl,
  });
}

class EventDetailProvider extends ChangeNotifier {
  final String eventId;
  EventDetailProvider(this.eventId);

  Event? event;
  List<EventParticipant> participants = [];
  bool loading = false;
  bool gone = false; // event sudah dihapus
  String? error;

  Future<void> fetch() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final row = await supabase
          .from('events_feed')
          .select()
          .eq('id', eventId)
          .maybeSingle();
      if (row == null) {
        gone = true;
        event = null;
        participants = [];
      } else {
        gone = false;
        event = Event.fromMap(row);
        final data = await supabase
            .from('event_participants')
            .select('user_id, profiles(username, avatar_url)')
            .eq('event_id', eventId);
        final list = data
            .map<EventParticipant>(
              (m) => EventParticipant(
                userId: m['user_id'],
                username: m['profiles']['username'],
                avatarUrl: m['profiles']['avatar_url'],
              ),
            )
            .toList();
        // penyelenggara di urutan pertama, sisanya urut abjad
        list.sort((a, b) {
          final aHost = a.userId == event!.createdBy;
          final bHost = b.userId == event!.createdBy;
          if (aHost != bHost) return aHost ? -1 : 1;
          return a.username.toLowerCase().compareTo(b.username.toLowerCase());
        });
        participants = list;
      }
    } catch (e) {
      error = e.toString();
    }
    loading = false;
    notifyListeners();
  }

  // optimistic update, rollback kalau gagal, lalu daftar peserta di-refresh
  Future<void> toggleAttend() async {
    final e = event;
    if (e == null || e.isPast) return;
    final uid = supabase.auth.currentUser!.id;
    final was = e.joinedByMe;
    e.joinedByMe = !was;
    e.attendeeCount += was ? -1 : 1;
    notifyListeners();
    try {
      if (was) {
        await supabase.from('event_participants').delete().match({
          'event_id': e.id,
          'user_id': uid,
        });
      } else {
        await supabase.from('event_participants').insert({
          'event_id': e.id,
          'user_id': uid,
        });
      }
    } catch (_) {
      e.joinedByMe = was;
      e.attendeeCount += was ? 1 : -1;
      notifyListeners();
      rethrow;
    }
    await fetch();
  }
}
