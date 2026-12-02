import 'package:flutter/material.dart';

import '../core/theme.dart';

class InterestTags extends StatelessWidget {
  final List<String> tags;
  final Set<String> highlight; // tagar yang sama dengan pencari, diberi warna
  final int? maxShown;
  final WrapAlignment alignment;

  const InterestTags({
    super.key,
    required this.tags,
    this.highlight = const {},
    this.maxShown,
    this.alignment = WrapAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    // tagar yang sama ditaruh paling depan
    final sorted = [
      ...tags.where(highlight.contains),
      ...tags.where((t) => !highlight.contains(t)),
    ];
    final shown = maxShown == null ? sorted : sorted.take(maxShown!).toList();
    final extra = sorted.length - shown.length;

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: alignment,
      children: [
        for (final t in shown) _Tag('#$t', highlight.contains(t)),
        if (extra > 0) _Tag('+$extra', false),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final bool highlighted;
  const _Tag(this.text, this.highlighted);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted ? AppColors.teal : AppColors.chip,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: highlighted ? AppColors.tealText : AppColors.ink,
        ),
      ),
    );
  }
}
