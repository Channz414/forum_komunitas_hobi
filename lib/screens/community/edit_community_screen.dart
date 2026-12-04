import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../providers/community_detail_provider.dart';
import '../../providers/community_provider.dart';
import '../../providers/post_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/tag_picker.dart';

const _maxRules = 10;
const _maxRuleLength = 140;

class EditCommunityScreen extends StatefulWidget {
  const EditCommunityScreen({super.key});
  @override
  State<EditCommunityScreen> createState() => _EditCommunityScreenState();
}

class _EditCommunityScreenState extends State<EditCommunityScreen> {
  late final TextEditingController _name;
  late final TextEditingController _desc;
  late final TextEditingController _about;
  late final TextEditingController _rules;
  late List<String> _tags;
  String? _imageUrl;
  XFile? _image;
  Uint8List? _bytes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = context.read<CommunityDetailProvider>().info!;
    _name = TextEditingController(text: c.name);
    _desc = TextEditingController(text: c.description ?? '');
    _about = TextEditingController(text: c.about ?? '');
    _rules = TextEditingController(text: c.rules ?? '');
    _tags = [...c.tags];
    _imageUrl = c.imageUrl;
  }

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    _about.dispose();
    _rules.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pick() async {
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 1200,
    );
    if (x == null) return;
    final b = await x.readAsBytes();
    setState(() {
      _image = x;
      _bytes = b;
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      _snack('Nama komunitas wajib diisi');
      return;
    }
    // satu aturan per baris, baris kosong dibuang
    final lines = _rules.text
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (lines.length > _maxRules) {
      _snack('Maksimal $_maxRules aturan');
      return;
    }
    if (lines.any((l) => l.length > _maxRuleLength)) {
      _snack('Satu aturan maksimal $_maxRuleLength karakter');
      return;
    }

    final p = context.read<CommunityDetailProvider>();
    final cp = context.read<CommunityProvider>();
    final pp = context.read<PostProvider>();
    setState(() => _saving = true);
    try {
      await p.update(
        name: name,
        description: _desc.text,
        about: _about.text,
        rules: lines.join('\n'),
        tags: _tags,
        image: _image,
      );
      cp.fetch();
      pp.fetch(); // nama komunitas di kartu postingan ikut berubah
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack('Gagal menyimpan: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Komunitas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: _pick,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 160,
                color: const Color(0xFFB8D4F8),
                child: _bytes != null
                    ? Image.memory(
                        _bytes!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                      )
                    : (_imageUrl != null && _imageUrl!.isNotEmpty
                          ? Image.network(
                              _imageUrl!,
                              fit: BoxFit.cover,
                              width: double.infinity,
                            )
                          : const Center(
                              child: Text('Ketuk untuk pilih gambar komunitas'),
                            )),
              ),
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'Nama komunitas',
                  ),
                ),
                TextField(
                  controller: _desc,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Deskripsi singkat',
                    helperText: 'Satu kalimat, tampil di daftar komunitas',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: TagPickerField(
              tags: _tags,
              onChanged: (t) => setState(() => _tags = t),
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: TextField(
              controller: _about,
              maxLines: 6,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Perkenalan komunitas',
                alignLabelWithHint: true,
                helperText: 'Ceritakan isi komunitas ini dan apa yang membuatnya menarik',
                helperMaxLines: 2,
              ),
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: TextField(
              controller: _rules,
              maxLines: 8,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                labelText: 'Aturan komunitas',
                alignLabelWithHint: true,
                helperText:
                    'Satu aturan per baris (maksimal $_maxRules aturan)',
                hintText: 'Saling menghormati\nDilarang spam',
              ),
            ),
          ),
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.chip,
                foregroundColor: Colors.black,
                side: const BorderSide(color: AppColors.chipBorder),
              ),
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'Simpan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
