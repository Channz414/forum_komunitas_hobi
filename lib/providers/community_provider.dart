import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../models/community.dart';

class CommunityProvider extends ChangeNotifier {
  List<Community> all = [];
  bool loading = false;

  // dipakai Home (chip) dan Buat Postingan/Event (dropdown)
  List<Community> get joined => all.where((c) => c.joined).toList();

  Future<void> fetch() async {
    loading = true;
    notifyListeners();
    try {
      final data = await supabase
          .from('communities_info')
          .select()
          .order('member_count', ascending: false);
      all = data.map<Community>((m) => Community.fromMap(m)).toList();
    } catch (_) {}
    loading = false;
    notifyListeners();
  }

  Future<void> toggleJoin(Community c) async {
    if (c.isOwner && c.joined) return; // pemilik tidak bisa keluar
    final uid = supabase.auth.currentUser!.id;
    final was = c.joined;
    c.joined = !was;
    c.memberCount += was ? -1 : 1;
    notifyListeners();
    try {
      if (was) {
        await supabase.from('community_members').delete().match({
          'community_id': c.id,
          'user_id': uid,
        });
      } else {
        await supabase.from('community_members').insert({
          'community_id': c.id,
          'user_id': uid,
        });
      }
    } catch (_) {
      c.joined = was;
      c.memberCount += was ? 1 : -1;
      notifyListeners();
    }
  }

  String? _nullIfEmpty(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  // pembuat = pemilik (created_by) sekaligus anggota pertama.
  // Mengembalikan ID komunitas baru.
  Future<String> create({
    required String name,
    String? description,
    String? about,
    String? rules,
    List<String> tags = const [],
    XFile? image,
  }) async {
    final uid = supabase.auth.currentUser!.id;

    String? imageUrl;
    if (image != null) {
      final ext = image.name.contains('.')
          ? image.name.split('.').last.toLowerCase()
          : 'jpg';
      final path =
          '$uid/communities/${DateTime.now().millisecondsSinceEpoch}.$ext';
      await supabase.storage
          .from('post-images')
          .uploadBinary(
            path,
            await image.readAsBytes(),
            fileOptions: FileOptions(contentType: image.mimeType),
          );
      imageUrl = supabase.storage.from('post-images').getPublicUrl(path);
    }

    final row = await supabase
        .from('communities')
        .insert({
          'name': name,
          'description': _nullIfEmpty(description),
          'about': _nullIfEmpty(about),
          'rules': _nullIfEmpty(rules),
          'tags': tags,
          'image_url': imageUrl,
          'created_by': uid,
        })
        .select('id')
        .single();
    final id = row['id'] as String;

    try {
      await supabase.from('community_members').insert({
        'community_id': id,
        'user_id': uid,
      });
    } catch (e) {
      // supaya tidak ada komunitas "yatim" tanpa anggota pertama
      await supabase.from('communities').delete().eq('id', id);
      rethrow;
    }

    await fetch();
    return id;
  }
}
