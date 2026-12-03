import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Tombol ikon bulat; saat di-hover (laptop/web) melebar ke kiri dan
/// menampilkan label. Di layar sentuh, tekan lama menampilkan label sebentar.
class HoverActionButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const HoverActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  State<HoverActionButton> createState() => _HoverActionButtonState();
}

class _HoverActionButtonState extends State<HoverActionButton> {
  bool _expanded = false;

  void _set(bool v) {
    if (mounted) setState(() => _expanded = v);
  }

  Future<void> _peek() async {
    _set(true);
    await Future.delayed(const Duration(milliseconds: 1800));
    _set(false);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => _set(true),
        onExit: (_) => _set(false),
        child: GestureDetector(
          onTap: widget.onTap,
          onLongPress: _peek,
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: AppColors.shadow,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // label di kiri ikon, jadi ikon tetap menempel di tepi kanan
                AnimatedSize(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                  alignment: Alignment.centerRight,
                  child: _expanded
                      ? Padding(
                          padding: const EdgeInsets.only(left: 4, right: 8),
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.clip,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                Icon(widget.icon, size: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
