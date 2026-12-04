import 'package:flutter/material.dart';

import '../core/interests.dart';
import '../core/theme.dart';
import 'interest_tags.dart';

const kMaxCommunityTags = 5;

/// Bagian form untuk memilih tag komunitas (taruh di dalam AppCard).
class TagPickerField extends StatelessWidget {
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  const TagPickerField({
    super.key,
    required this.tags,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tag komunitas',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        const Text(
          'Pilih hingga $kMaxCommunityTags tag agar komunitas mudah ditemukan '
          'lewat pencarian',
          style: TextStyle(fontSize: 12),
        ),
        const SizedBox(height: 12),
        if (tags.isEmpty)
          const Text('Belum ada tag')
        else
          InterestTags(tags: tags),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final r = await showTagPickerSheet(context, initial: tags);
            if (r != null) onChanged(r);
          },
          icon: Icon(tags.isEmpty ? Icons.add : Icons.edit_outlined, size: 18),
          label: Text(tags.isEmpty ? 'Pilih tag' : 'Ubah tag'),
        ),
      ],
    );
  }
}

/// Pop-up pilih tag (maksimal [kMaxCommunityTags]).
/// Mengembalikan daftar tag, atau null kalau ditutup tanpa selesai.
Future<List<String>?> showTagPickerSheet(
  BuildContext context, {
  required List<String> initial,
}) {
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _TagSheet(initial: initial),
  );
}

class _TagSheet extends StatefulWidget {
  final List<String> initial;
  const _TagSheet({required this.initial});

  @override
  State<_TagSheet> createState() => _TagSheetState();
}

class _TagSheetState extends State<_TagSheet> {
  late Set<String> _sel;

  @override
  void initState() {
    super.initState();
    _sel = {...widget.initial};
  }

  bool get _full => _sel.length >= kMaxCommunityTags;

  void _toggle(String name) => setState(() {
    // kalau sudah terpilih -> dilepas; kalau belum dan belum penuh -> ditambah
    if (!_sel.remove(name) && !_full) _sel.add(name);
  });

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.5;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pilih tag komunitas',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Dipilih ${_sel.length}/$kMaxCommunityTags',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxH),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in kInterests)
                      _Opt(
                        label: '${i.emoji} ${i.name}',
                        on: _sel.contains(i.name),
                        // sudah penuh: yang belum dipilih tidak bisa diketuk
                        disabled: !_sel.contains(i.name) && _full,
                        onTap: () => _toggle(i.name),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: _sel.isEmpty
                      ? null
                      : () => setState(() => _sel = {}),
                  child: const Text('Reset'),
                ),
                const Spacer(),
                FilledButton(
                  // urutan mengikuti daftar baku, bukan urutan ketukan
                  onPressed: () => Navigator.pop(
                    context,
                    kInterests.map((i) => i.name).where(_sel.contains).toList(),
                  ),
                  child: const Text('Selesai'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Opt extends StatelessWidget {
  final String label;
  final bool on, disabled;
  final VoidCallback onTap;
  const _Opt({
    required this.label,
    required this.on,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: disabled ? 0.4 : 1,
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: on ? AppColors.chip : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: on ? AppColors.chipBorder : const Color(0xFFE3DFCB),
              width: on ? 2 : 1.5,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
