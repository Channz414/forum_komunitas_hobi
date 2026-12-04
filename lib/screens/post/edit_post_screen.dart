import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/post.dart';
import '../../providers/post_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';

class EditPostScreen extends StatefulWidget {
  final Post post;
  const EditPostScreen({super.key, required this.post});

  @override
  State<EditPostScreen> createState() => _EditPostScreenState();
}

class _EditPostScreenState extends State<EditPostScreen> {
  late final TextEditingController _text;
  XFile? _newImage; // foto pengganti yang baru dipilih
  Uint8List? _newBytes;
  bool _removeImage = false; // foto lama dihapus
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.post.content);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _hasImage =>
      _newBytes != null || (!_removeImage && widget.post.imageUrl != null);

  bool get _dirty =>
      _text.text.trim() != widget.post.content ||
      _newImage != null ||
      _removeImage;

  bool get _canSave => _dirty && _text.text.trim().isNotEmpty && !_saving;

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickImage() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1600,
    );
    if (x == null) return;
    final b = await x.readAsBytes();
    if (!mounted) return;
    setState(() {
      _newImage = x;
      _newBytes = b;
      _removeImage = false;
    });
  }

  void _removePhoto() => setState(() {
    _newImage = null;
    _newBytes = null;
    // hanya perlu menandai hapus kalau memang ada foto lama di server
    _removeImage = widget.post.imageUrl != null;
  });

  Future<void> _save() async {
    final pp = context.read<PostProvider>();
    final nav = Navigator.of(context);
    setState(() => _saving = true);
    try {
      await pp.updatePost(
        widget.post,
        content: _text.text.trim(),
        newImage: _newImage,
        removeImage: _removeImage,
      );
      nav.pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack('Gagal menyimpan: $e');
      }
    }
  }

  Widget _roundButton(IconData icon, String tooltip, VoidCallback onTap) =>
      Material(
        color: Colors.black54,
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          icon: Icon(icon, color: Colors.white, size: 20),
          onPressed: onTap,
        ),
      );

  Widget _photoSection() {
    if (!_hasImage) {
      return GestureDetector(
        onTap: _pickImage,
        child: Container(
          height: 140,
          decoration: BoxDecoration(
            color: const Color(0xFFB8D4F8),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.accent),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_photo_alternate_outlined, size: 36),
              SizedBox(height: 6),
              Text('Tambah foto'),
            ],
          ),
        ),
      );
    }

    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: _newBytes != null
              ? Image.memory(
                  _newBytes!,
                  width: double.infinity,
                  height: 220,
                  fit: BoxFit.cover,
                )
              : Image.network(
                  widget.post.imageUrl!,
                  width: double.infinity,
                  height: 220,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 220,
                    child: Center(child: Icon(Icons.broken_image)),
                  ),
                ),
        ),
        Positioned(
          right: 8,
          top: 8,
          child: Row(
            children: [
              _roundButton(Icons.edit, 'Ganti foto', _pickImage),
              const SizedBox(width: 8),
              _roundButton(Icons.delete_outline, 'Hapus foto', _removePhoto),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // ada perubahan yang belum disimpan -> tanya dulu sebelum keluar
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await confirmDialog(
          context,
          title: 'Buang perubahan?',
          message: 'Perubahan yang belum disimpan akan hilang.',
          confirmLabel: 'Buang',
        );
        if (ok && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Edit Postingan'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton(
                onPressed: _canSave ? _save : null,
                child: const Text('Simpan'),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(Icons.groups_outlined, size: 20),
                  const SizedBox(width: 10),
                  const Text('Dibagikan ke '),
                  Flexible(
                    child: Text(
                      widget.post.communityName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              child: TextField(
                controller: _text,
                autofocus: true,
                minLines: 4,
                maxLines: 10,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Tuliskan sesuatu...',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            _photoSection(),
            const SizedBox(height: 12),
            const Text(
              'Postingan yang diedit akan diberi tanda "diedit".',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _canSave ? _save : null,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Simpan perubahan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
