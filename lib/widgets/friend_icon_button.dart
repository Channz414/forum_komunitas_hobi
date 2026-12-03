import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/theme.dart';
import '../providers/friend_provider.dart';
import 'confirm_dialog.dart';

/// Versi ikon dari FriendButton, untuk ditaruh di header (AppBar).
class FriendIconButton extends StatelessWidget {
  final String userId;
  final String username;
  const FriendIconButton({
    super.key,
    required this.userId,
    required this.username,
  });

  Future<void> _run(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final fp = context.read<FriendProvider>();
    try {
      await action();
    } on PostgrestException catch (e) {
      // 23505 = relasi sudah ada (misalnya dia lebih dulu mengirim permintaan)
      if (e.code == '23505') {
        await fp.fetch();
        messenger.showSnackBar(
          const SnackBar(content: Text('Relasi pertemanan sudah ada')),
        );
      } else {
        messenger.showSnackBar(SnackBar(content: Text('Gagal: ${e.message}')));
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final fp = context.watch<FriendProvider>();
    final rel = fp.relationWith(userId);

    // belum ada relasi
    if (rel == null) {
      return IconButton(
        tooltip: 'Tambah teman',
        icon: const Icon(Icons.person_add_alt_1),
        onPressed: () => _run(context, () => fp.sendRequest(userId)),
      );
    }

    // sudah berteman
    if (rel.isAccepted) {
      return IconButton(
        tooltip: 'Berteman (ketuk untuk menghapus)',
        icon: const Icon(Icons.how_to_reg, color: AppColors.accent),
        onPressed: () => _run(context, () async {
          final ok = await confirmDialog(
            context,
            title: 'Hapus teman?',
            message: '$username akan dihapus dari daftar teman Anda.',
            confirmLabel: 'Hapus',
          );
          if (ok) await fp.remove(rel);
        }),
      );
    }

    // saya yang mengajak, belum diterima
    if (rel.iAmRequester) {
      return IconButton(
        tooltip: 'Permintaan terkirim (ketuk untuk membatalkan)',
        icon: const Icon(Icons.hourglass_top),
        onPressed: () => _run(context, () async {
          final ok = await confirmDialog(
            context,
            title: 'Batalkan permintaan?',
            message: 'Permintaan pertemanan ke $username akan dibatalkan.',
            confirmLabel: 'Batalkan',
          );
          if (ok) await fp.remove(rel);
        }),
      );
    }

    // dia yang mengajak: menu Terima / Tolak
    return PopupMenuButton<bool>(
      tooltip: '$username mengajak berteman',
      icon: const Icon(Icons.person_add_alt_1, color: AppColors.accent),
      onSelected: (accept) =>
          _run(context, () => accept ? fp.accept(rel) : fp.remove(rel)),
      itemBuilder: (_) => const [
        PopupMenuItem(value: true, child: Text('Terima')),
        PopupMenuItem(value: false, child: Text('Tolak')),
      ],
    );
  }
}
