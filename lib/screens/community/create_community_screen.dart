import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../providers/community_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/tag_picker.dart';
import 'community_detail_screen.dart';

const _maxRules = 10;
const _maxRuleLength = 140;

class CreateCommunityScreen extends StatefulWidget {
  const CreateCommunityScreen({super.key});
  @override
  State<CreateCommunityScreen> createState() => _CreateCommunityScreenState();
}

class _CreateCommunityScreenState extends State<CreateCommunityScreen> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _about = TextEditingController();
  final _rules = TextEditingController();
  List<String> _tags = [];
  XFile? _image;
  Uint8List? _bytes;
  bool _saving = false;

  // satu aturan per baris, baris kosong dibuang
  List<String> get _ruleLines => _rules.text
      .split('\n')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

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

  Future<void> _submit() async {
    final name = _name.text.trim();
    if (name.length < 3) {
      _snack('Nama komunitas minimal 3 karakter');
      return;
    }
    final cp = context.read<CommunityProvider>();
    // cek nama kembar di komunitas yang sudah dimuat
    if (cp.all.any((c) => c.name.toLowerCase() == name.toLowerCase())) {
      _snack('Sudah ada komunitas dengan nama ini');
      return;
    }
    final lines = _ruleLines;
    if (lines.length > _maxRules) {
      _snack('Maksimal $_maxRules aturan');
      return;
    }
    if (lines.any((l) => l.length > _maxRuleLength)) {
      _snack('Satu aturan maksimal $_maxRuleLength karakter');
      return;
    }

    final nav = Navigator.of(context);
    setState(() => _saving = true);
    try {
      final id = await cp.create(
        name: name,
        description: _desc.text,
        about: _about.text,
        rules: lines.join('\n'),
        tags: _tags,
        image: _image,
      );
      // ganti layar ini dengan halaman komunitas barunya,
      // jadi tombol back kembali ke daftar komunitas
      nav.pushReplacement(
        MaterialPageRoute(
          builder: (_) => CommunityDetailScreen(communityId: id, name: name),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack('Gagal membuat komunitas: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buat Komunitas')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GestureDetector(
            onTap: _pick,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                height: 160,
                width: double.infinity,
                color: const Color(0xFFB8D4F8),
                child: _bytes != null
                    ? Image.memory(
                        _bytes!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                      )
                    : const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_photo_alternate_outlined, size: 40),
                          SizedBox(height: 8),
                          Text('Ketuk untuk pilih gambar komunitas (opsional)'),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: 'Nama komunitas',
                  ),
                ),
                TextField(
                  controller: _desc,
                  maxLines: 2,
                  maxLength: 100,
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
              onChanged: (_) => setState(() {}), // memperbarui hitungan aturan
              decoration: InputDecoration(
                labelText: 'Aturan komunitas',
                alignLabelWithHint: true,
                helperText: 'Satu aturan per baris',
                hintText: 'Saling menghormati\nDilarang spam',
                counterText: '${_ruleLines.length}/$_maxRules aturan',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4DA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Anda otomatis menjadi pemilik komunitas ini, dan nantinya bisa '
              'menambah moderator lewat menu Lihat anggota. Tag, perkenalan, dan '
              'aturan bisa diubah kapan saja.',
              style: TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.chip,
                foregroundColor: Colors.black,
                side: const BorderSide(color: AppColors.chipBorder),
              ),
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(
                      'Buat Komunitas',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
