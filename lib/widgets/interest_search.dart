import 'package:flutter/material.dart';

import '../core/interests.dart';
import '../core/theme.dart';

/// Kolom pencarian: ketertarikan/tag terpilih tampil sebagai chip di dalamnya,
/// diikuti kolom teks, dan tombol filter di kanan.
class InterestSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final Set<String> selected;
  final String hint;
  final String filterTooltip;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onRemove;
  final VoidCallback onFilter;

  const InterestSearchBar({
    super.key,
    required this.controller,
    required this.selected,
    required this.onChanged,
    required this.onRemove,
    required this.onFilter,
    this.hint = 'Cari username atau ketertarikan',
    this.filterTooltip = 'Filter ketertarikan',
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(Icons.search),
          const SizedBox(width: 8),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                // tanpa chip, kolom teks memenuhi lebar; dengan chip, ukurannya
                // tetap dan Wrap turun ke baris baru kalau chip banyak
                final fieldWidth = selected.isEmpty ? c.maxWidth : 130.0;
                return Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    for (final s in selected)
                      _SelectedChip(label: s, onTap: () => onRemove(s)),
                    SizedBox(
                      width: fieldWidth,
                      child: TextField(
                        controller: controller,
                        onChanged: onChanged,
                        decoration: InputDecoration(
                          hintText: selected.isEmpty ? hint : null,
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          Badge(
            isLabelVisible: selected.isNotEmpty,
            label: Text('${selected.length}'),
            offset: const Offset(-4, 4),
            child: IconButton(
              tooltip: filterTooltip,
              icon: const Icon(Icons.tune),
              onPressed: onFilter,
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectedChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _SelectedChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.chip,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.chipBorder, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.close, size: 14),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pop-up pilihan filter. Mengembalikan pilihan baru, atau null kalau
/// ditutup tanpa menerapkan.
Future<Set<String>?> showInterestFilterSheet(
  BuildContext context, {
  required Set<String> initial,
  required Set<String> mine,
  String title = 'Filter ketertarikan',
  String subtitle = 'Pilih ketertarikan untuk menemukan teman sehobi',
}) {
  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FilterSheet(
      initial: initial,
      mine: mine,
      title: title,
      subtitle: subtitle,
    ),
  );
}

class _FilterSheet extends StatefulWidget {
  final Set<String> initial, mine;
  final String title, subtitle;
  const _FilterSheet({
    required this.initial,
    required this.mine,
    required this.title,
    required this.subtitle,
  });

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late Set<String> _sel;

  @override
  void initState() {
    super.initState();
    _sel = {...widget.initial};
  }

  void _toggle(String name) => setState(() {
    if (!_sel.remove(name)) _sel.add(name);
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
            Text(
              widget.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(widget.subtitle, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxH),
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final i in kInterests)
                      _OptionChip(
                        label: '${i.emoji} ${i.name}',
                        on: _sel.contains(i.name),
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
                if (widget.mine.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => _sel = {...widget.mine}),
                    child: const Text('Ketertarikanku'),
                  ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _sel),
                  child: Text(
                    _sel.isEmpty ? 'Terapkan' : 'Terapkan (${_sel.length})',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;
  const _OptionChip({
    required this.label,
    required this.on,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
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
    );
  }
}
