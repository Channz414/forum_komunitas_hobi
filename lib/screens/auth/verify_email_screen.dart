import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../providers/settings_provider.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;
  const VerifyEmailScreen({super.key, required this.email});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _code = TextEditingController();
  Timer? _timer;
  int _cooldown =
      60; // Supabase membatasi kirim ulang ke user yang sama (60 dtk)
  bool _verifying = false;
  bool _resending = false;

  @override
  void initState() {
    super.initState();
    _startCooldown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    setState(() => _cooldown = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (tm) {
      if (!mounted) {
        tm.cancel();
        return;
      }
      setState(() => _cooldown--);
      if (_cooldown <= 0) tm.cancel();
    });
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _verify() async {
    final t = context.read<SettingsProvider>().t;
    final code = _code.text.trim();
    if (code.length < 6) return; // kode 6 atau 8 digit, tergantung project
    setState(() => _verifying = true);
    try {
      await supabase.auth.verifyOTP(
        type: OtpType.email,
        token: code,
        email: widget.email,
      );
      if (!mounted) return;
      // sesi sudah dibuat. Tutup layar ini, lalu gerbang di main.dart
      // mengarahkan ke onboarding atau beranda
      Navigator.of(context).popUntil((r) => r.isFirst);
    } on AuthException {
      _toast(t('auth.codeInvalid'));
    } catch (_) {
      _toast(t('auth.error'));
    }
    if (mounted) setState(() => _verifying = false);
  }

  Future<void> _resend() async {
    final t = context.read<SettingsProvider>().t;
    setState(() => _resending = true);
    try {
      await supabase.auth.resend(type: OtpType.signup, email: widget.email);
      _toast(t('auth.resent'));
      if (mounted) _startCooldown();
    } on AuthException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(t('auth.error'));
    }
    if (mounted) setState(() => _resending = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<SettingsProvider>().t;

    return Scaffold(
      appBar: AppBar(title: Text(t('auth.verifyTitle'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const SizedBox(height: 16),
              const Icon(
                Icons.mark_email_unread_outlined,
                size: 64,
                color: AppColors.accent,
              ),
              const SizedBox(height: 16),
              Text(
                t('auth.verifyInfo', {'email': widget.email}),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _code,
                autofocus: true,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8),
                ],
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _verify(),
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8,
                ),
                decoration: InputDecoration(
                  hintText: t('auth.codeHint'),
                  hintStyle: const TextStyle(fontSize: 14, letterSpacing: 0),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: (_verifying || _code.text.trim().length < 6)
                      ? null
                      : _verify,
                  child: _verifying
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(t('auth.verify')),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: (_cooldown > 0 || _resending) ? null : _resend,
                child: Text(
                  _cooldown > 0
                      ? t('auth.resendIn', {'s': '$_cooldown'})
                      : t('auth.resend'),
                ),
              ),
              Text(t('auth.checkSpam'), style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(t('auth.wrongEmail')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
