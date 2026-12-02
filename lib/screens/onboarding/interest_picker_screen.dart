import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/interests.dart';
import '../../core/theme.dart';
import '../../providers/profile_provider.dart';

class InterestPickerScreen extends StatefulWidget {
  final bool onboarding; // true = layar sambutan untuk akun baru
  const InterestPickerScreen({super.key, this.onboarding = false});

  @override
  State<InterestPickerScreen> createState() => _InterestPickerScreenState();
}

class _InterestPickerScreenState extends State<InterestPickerScreen> {
  final Set<String> _selected = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected.addAll(context.read<ProfileProvider>().interests);
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _toggle(String name) {
    HapticFeedback.selectionClick();
    if (!_selected.contains(name) && _selected.length >= kMaxInterests) {
      _snack('Maksimal $kMaxInterests ketertarikan');
      return;
    }
    setState(() {
      if (!_selected.remove(name)) _selected.add(name);
    });
  }

  Future<void> _save({bool skip = false}) async {
    final pp = context.read<ProfileProvider>();
    final nav = Navigator.of(context);
    setState(() => _saving = true);
    try {
      // saveInterests juga menandai onboarding selesai, dan layar ini
      // otomatis diganti ke beranda oleh gerbang di main.dart
      await pp.saveInterests(skip ? pp.interests : _selected.toList());
      if (!widget.onboarding) nav.pop();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack('Gagal menyimpan: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = context.watch<ProfileProvider>().username;
    final onboarding = widget.onboarding;

    return Scaffold(
      appBar: onboarding ? null : AppBar(title: const Text('Ketertarikan')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (onboarding) ...[
                      Text(
                        'Selamat datang${name.isEmpty ? '' : ', $name'}! 👋',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      onboarding
                          ? 'Pilih hobi dan ketertarikan Anda. Kami pakai ini '
                                'untuk membantu Anda menemukan teman yang sefrekuensi.'
                          : 'Pilih hingga $kMaxInterests ketertarikan. Ini tampil '
                                'sebagai tagar di profil dan dipakai untuk pencarian teman.',
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1,
                ),
                itemCount: kInterests.length,
                itemBuilder: (_, i) {
                  final o = kInterests[i];
                  final on = _selected.contains(o.name);
                  return GestureDetector(
                    onTap: () => _toggle(o.name),
                    child: AnimatedScale(
                      scale: on ? 1.04 : 1,
                      duration: const Duration(milliseconds: 150),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        decoration: BoxDecoration(
                          color: on ? AppColors.chip : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: on
                                ? AppColors.chipBorder
                                : const Color(0xFFE3DFCB),
                            width: on ? 2.5 : 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(color: AppColors.shadow, blurRadius: 4),
                          ],
                        ),
                        child: Stack(
                          children: [
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    o.emoji,
                                    style: const TextStyle(fontSize: 34),
                                  ),
                                  const SizedBox(height: 6),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        o.name,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (on)
                              const Positioned(
                                right: 6,
                                top: 6,
                                child: CircleAvatar(
                                  radius: 10,
                                  backgroundColor: AppColors.accent,
                                  child: Icon(
                                    Icons.check,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              decoration: const BoxDecoration(
                color: AppColors.bg,
                boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 8)],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Dipilih ${_selected.length}/$kMaxInterests',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: (_saving || (onboarding && _selected.isEmpty))
                          ? null
                          : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(onboarding ? 'Lanjut' : 'Simpan'),
                    ),
                  ),
                  if (onboarding)
                    TextButton(
                      onPressed: _saving ? null : () => _save(skip: true),
                      child: const Text('Lewati dulu'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
