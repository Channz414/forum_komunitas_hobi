import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config.dart';
import '../../providers/settings_provider.dart';
import 'verify_email_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
  static final _usernameRe = RegExp(r'^[a-zA-Z0-9_.]{3,20}$');

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _username = TextEditingController();
  bool _register = false;
  bool _loading = false;
  bool _hidePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _username.dispose();
    super.dispose();
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _openVerify(String email) async {
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VerifyEmailScreen(email: email)),
    );
  }

  Future<void> _submit() async {
    final t = context.read<SettingsProvider>().t;
    final email = _email.text.trim().toLowerCase();
    final password = _password.text;
    final username = _username.text.trim();

    if (!_emailRe.hasMatch(email)) {
      _toast(t('auth.invalidEmail'));
      return;
    }
    if (_register) {
      if (!_usernameRe.hasMatch(username)) {
        _toast(t('auth.usernameRule'));
        return;
      }
      if (password.length < 6) {
        _toast(t('auth.passwordMin'));
        return;
      }
      if (password != _confirm.text) {
        _toast(t('auth.passwordMismatch'));
        return;
      }
    }

    setState(() => _loading = true);
    try {
      if (_register) {
        final res = await supabase.auth.signUp(
          email: email,
          password: password,
          data: {'username': username},
        );
        // session == null berarti Supabase menunggu email diverifikasi.
        // (kalau "Confirm email" dimatikan, sesi langsung ada dan gerbang
        // di main.dart yang mengambil alih)
        if (res.session == null) {
          if (res.user?.identities?.isEmpty ?? false) {
            // Supabase menyamarkan email yang sudah terdaftar dengan
            // user tanpa identitas
            _toast(t('auth.emailTaken'));
          } else {
            await _openVerify(email);
          }
        }
      } else {
        await supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );
      }
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      if (!_register && m.contains('not confirmed')) {
        // akun belum diverifikasi: kirim ulang kode lalu buka layar verifikasi
        try {
          await supabase.auth.resend(type: OtpType.signup, email: email);
        } catch (_) {}
        await _openVerify(email);
      } else if (m.contains('database error')) {
        // trigger pembuat profil gagal, biasanya karena username kembar
        _toast(t('auth.usernameTaken'));
      } else if (m.contains('invalid login')) {
        _toast(t('auth.wrongCredentials'));
      } else {
        _toast(e.message);
      }
    } catch (_) {
      _toast(t('auth.error'));
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final t = settings.t;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Text(
                      'Kobbies',
                      style: TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(t('auth.tagline'), textAlign: TextAlign.center),
                    const SizedBox(height: 32),
                    if (_register) ...[
                      TextField(
                        controller: _username,
                        decoration: InputDecoration(
                          labelText: t('auth.username'),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      decoration: InputDecoration(labelText: t('auth.email')),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: _hidePassword,
                      decoration: InputDecoration(
                        labelText: t('auth.password'),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _hidePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _hidePassword = !_hidePassword),
                        ),
                      ),
                    ),
                    if (_register) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirm,
                        obscureText: _hidePassword,
                        decoration: InputDecoration(
                          labelText: t('auth.confirmPassword'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _loading ? null : _submit,
                        child: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                t(_register ? 'auth.register' : 'auth.login'),
                              ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _register = !_register),
                      child: Text(
                        t(_register ? 'auth.haveAccount' : 'auth.noAccount'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // ganti bahasa langsung dari halaman login
            Positioned(
              top: 8,
              right: 8,
              child: TextButton.icon(
                onPressed: () =>
                    settings.setLang(settings.lang == 'id' ? 'en' : 'id'),
                icon: const Icon(Icons.language, size: 18),
                label: Text(settings.lang.toUpperCase()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
