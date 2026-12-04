import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config.dart';
import '../../core/theme.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';

typedef _T = String Function(String, [Map<String, String>?]);

// panjang kode verifikasi email, harus sama dengan setelan OTP length di Supabase
const _codeLength = 8;

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with TickerProviderStateMixin {
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
  static final _usernameRe = RegExp(r'^[A-Za-z0-9._]{3,20}$');

  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _code = TextEditingController();

  // pesan error per kolom: username, email, password, confirm, code
  final Map<String, String?> _errors = {};

  bool _register = false;
  bool _loading = false;
  bool _obscure = true;
  bool _verifying = false; // true = layar masukkan kode verifikasi
  bool _logoBump = false;
  int _cooldown = 0;
  Timer? _timer;

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  late final Animation<double> _logoFade = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
  );
  late final Animation<double> _logoScale = Tween<double>(begin: 0.7, end: 1)
      .animate(
        CurvedAnimation(
          parent: _intro,
          curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
        ),
      );
  late final Animation<double> _cardFade = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.35, 0.9, curve: Curves.easeOut),
  );
  late final Animation<Offset> _cardSlide =
      Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _intro,
          curve: const Interval(0.35, 1.0, curve: Curves.easeOutCubic),
        ),
      );

  @override
  void dispose() {
    _timer?.cancel();
    _intro.dispose();
    _float.dispose();
    _shake.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _code.dispose();
    super.dispose();
  }

  _T get _t => context.read<SettingsProvider>().t;

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  void _setError(String field, String msg) {
    setState(() => _errors[field] = msg);
    _shake.forward(from: 0);
  }

  void _setMode(bool register) {
    if (register == _register) return;
    setState(() {
      _register = register;
      _errors.clear();
    });
  }

  void _bumpLogo() {
    setState(() => _logoBump = true);
    Future.delayed(const Duration(milliseconds: 170), () {
      if (mounted) setState(() => _logoBump = false);
    });
  }

  // ---------- validasi ----------
  bool _validate() {
    final t = _t;
    final e = <String, String?>{};
    if (_register && !_usernameRe.hasMatch(_username.text.trim())) {
      e['username'] = t('auth.usernameRule');
    }
    if (!_emailRe.hasMatch(_email.text.trim())) {
      e['email'] = t('auth.invalidEmail');
    }
    if (_password.text.length < 6) {
      e['password'] = t('auth.passwordMin');
    }
    if (_register && _confirm.text != _password.text) {
      e['confirm'] = t('auth.passwordMismatch');
    }
    setState(() {
      _errors
        ..clear()
        ..addAll(e);
    });
    if (e.isNotEmpty) _shake.forward(from: 0);
    return e.isEmpty;
  }

  // ---------- masuk / daftar ----------
  Future<void> _submit() async {
    if (_loading || !_validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    final t = _t;
    final email = _email.text.trim();
    try {
      if (_register) {
        final res = await supabase.auth.signUp(
          email: email,
          password: _password.text,
          data: {'username': _username.text.trim()},
        );
        // email yang sudah terdaftar: Supabase tidak error, tapi identities kosong
        final taken = res.user?.identities?.isEmpty ?? false;
        if (taken) {
          _setError('email', t('auth.emailTaken'));
        } else if (res.session == null) {
          _goVerify();
        }
        // kalau sesi langsung ada (konfirmasi email dimatikan), main.dart
        // otomatis memindahkan ke beranda
      } else {
        await supabase.auth.signInWithPassword(
          email: email,
          password: _password.text,
        );
      }
    } on AuthException catch (e) {
      await _handleAuthError(e);
    } catch (_) {
      _toast(t('auth.error'));
      _shake.forward(from: 0);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _handleAuthError(AuthException e) async {
    final t = _t;
    final m = e.message.toLowerCase();
    debugPrint('auth error: ${e.message}');
    if (m.contains('not confirmed')) {
      // akun ada tapi belum diverifikasi: kirim kode baru dan buka layar kode
      try {
        await supabase.auth.resend(
          type: OtpType.signup,
          email: _email.text.trim(),
        );
      } catch (_) {}
      if (mounted) _goVerify();
    } else if (m.contains('invalid login') ||
        m.contains('invalid credentials')) {
      _setError('password', t('auth.wrongCredentials'));
    } else if (m.contains('already registered') ||
        m.contains('already exists')) {
      _setError('email', t('auth.emailTaken'));
    } else if (m.contains('database error') || m.contains('username')) {
      _setError('username', t('auth.usernameTaken'));
    } else if (m.contains('rate limit') || e.statusCode == '429') {
      _toast(t('auth.tooMany'));
      _shake.forward(from: 0);
    } else {
      _toast(t('auth.error'));
      _shake.forward(from: 0);
    }
  }

  // ---------- verifikasi kode ----------
  void _goVerify() {
    setState(() {
      _verifying = true;
      _errors.clear();
      _code.clear();
    });
    _startCooldown();
  }

  void _backToForm() {
    _timer?.cancel();
    setState(() {
      _verifying = false;
      _cooldown = 0;
      _errors.clear();
    });
  }

  void _startCooldown([int seconds = 60]) {
    _timer?.cancel();
    setState(() => _cooldown = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (tm) {
      if (!mounted) {
        tm.cancel();
        return;
      }
      setState(() => _cooldown--);
      if (_cooldown <= 0) tm.cancel();
    });
  }

  Future<void> _verifyCode() async {
    final code = _code.text.trim();
    if (code.length != _codeLength || _loading) return;
    setState(() {
      _loading = true;
      _errors.remove('code');
    });
    try {
      await supabase.auth.verifyOTP(
        type: OtpType.signup,
        email: _email.text.trim(),
        token: code,
      );
      // berhasil: sesi terbentuk dan main.dart pindah ke beranda
    } on AuthException {
      if (mounted) _setError('code', _t('auth.codeInvalid'));
    } catch (_) {
      if (mounted) _toast(_t('auth.error'));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _resend() async {
    if (_cooldown > 0) return;
    final t = _t;
    try {
      await supabase.auth.resend(
        type: OtpType.signup,
        email: _email.text.trim(),
      );
      if (!mounted) return;
      _toast(t('auth.resent'));
      _startCooldown();
    } on AuthException catch (e) {
      debugPrint('resend error: ${e.message}');
      if (mounted) _toast(t('auth.tooMany'));
    } catch (_) {
      if (mounted) _toast(t('auth.error'));
    }
  }

  // ---------- tampilan ----------
  InputDecoration _decoration({
    String? label,
    IconData? icon,
    String? error,
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(30),
      borderSide: BorderSide(color: c, width: w),
    );
    return InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 2,
      prefixIcon: icon == null ? null : Icon(icon),
      suffixIcon: suffix,
      filled: true,
      fillColor: AppColors.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: border(const Color(0x1F3D3512), 1),
      enabledBorder: border(const Color(0x1F3D3512), 1),
      focusedBorder: border(AppColors.chipBorder, 2),
      errorBorder: border(Colors.red.shade400, 1.5),
      focusedErrorBorder: border(Colors.red.shade400, 2),
    );
  }

  Widget _field(
    String id, {
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffix,
    TextInputAction? action,
    ValueChanged<String>? onSubmitted,
    List<TextInputFormatter>? formatters,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      textInputAction: action,
      onSubmitted: onSubmitted,
      inputFormatters: formatters,
      autocorrect: false,
      enableSuggestions: !obscure,
      onChanged: (_) {
        if (_errors[id] != null) setState(() => _errors.remove(id));
      },
      decoration: _decoration(
        label: label,
        icon: icon,
        error: _errors[id],
        suffix: suffix,
      ),
    );
  }

  Widget _buildForm(_T t) {
    return Column(
      key: const ValueKey('form'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Text(
            _register ? t('auth.joinTitle') : t('auth.welcomeBack'),
            key: ValueKey(_register),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 16),
        _ModeToggle(
          register: _register,
          loginLabel: t('auth.login'),
          registerLabel: t('auth.register'),
          onChanged: _setMode,
        ),
        const SizedBox(height: 18),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_register) ...[
                _field(
                  'username',
                  controller: _username,
                  label: t('auth.username'),
                  icon: Icons.alternate_email,
                  action: TextInputAction.next,
                  formatters: [LengthLimitingTextInputFormatter(20)],
                ),
                const SizedBox(height: 12),
              ],
              _field(
                'email',
                controller: _email,
                label: t('auth.email'),
                icon: Icons.mail_outline,
                keyboardType: TextInputType.emailAddress,
                action: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              _field(
                'password',
                controller: _password,
                label: t('auth.password'),
                icon: Icons.lock_outline,
                obscure: _obscure,
                action: _register ? TextInputAction.next : TextInputAction.done,
                onSubmitted: _register ? null : (_) => _submit(),
                suffix: IconButton(
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              if (_register) ...[
                const SizedBox(height: 12),
                _field(
                  'confirm',
                  controller: _confirm,
                  label: t('auth.confirmPassword'),
                  icon: Icons.lock_outline,
                  obscure: _obscure,
                  action: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 20),
        _PrimaryButton(
          label: _register ? t('auth.register') : t('auth.login'),
          loading: _loading,
          onPressed: _submit,
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: () => _setMode(!_register),
          style: TextButton.styleFrom(foregroundColor: AppColors.ink),
          child: Text(
            _register ? t('auth.haveAccount') : t('auth.noAccount'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildVerify(_T t) {
    return Column(
      key: const ValueKey('verify'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.chip,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.chipBorder, width: 2),
            ),
            child: const Icon(
              Icons.mark_email_read_outlined,
              size: 30,
              color: AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          t('auth.verifyTitle'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          t('auth.verifyInfo', {'email': _email.text.trim()}),
          textAlign: TextAlign.center,
          style: const TextStyle(height: 1.4),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _code,
          autofocus: true,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          maxLength: _codeLength,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: const TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: 8,
          ),
          onChanged: (v) {
            if (_errors['code'] != null) setState(() => _errors.remove('code'));
            if (v.length == _codeLength) _verifyCode();
          },
          decoration: _decoration(error: _errors['code']).copyWith(
            hintText: t('auth.codeHint'),
            hintStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
            ),
            counterText: '',
          ),
        ),
        const SizedBox(height: 16),
        _PrimaryButton(
          label: t('auth.verify'),
          loading: _loading,
          onPressed: _verifyCode,
        ),
        const SizedBox(height: 4),
        TextButton(
          onPressed: _cooldown > 0 ? null : _resend,
          style: TextButton.styleFrom(foregroundColor: AppColors.ink),
          child: Text(
            _cooldown > 0
                ? t('auth.resendIn', {'s': '$_cooldown'})
                : t('auth.resend'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          t('auth.checkSpam'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12),
        ),
        TextButton(
          onPressed: _backToForm,
          style: TextButton.styleFrom(foregroundColor: AppColors.ink),
          child: Text(
            t('auth.wrongEmail'),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.watch<SettingsProvider>().t;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(child: _FloatingHobbies(animation: _float)),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FadeTransition(
                        opacity: _logoFade,
                        child: ScaleTransition(
                          scale: _logoScale,
                          child: GestureDetector(
                            onTap: _bumpLogo,
                            child: AnimatedScale(
                              scale: _logoBump ? 1.12 : 1,
                              duration: const Duration(milliseconds: 160),
                              curve: Curves.easeOut,
                              child: Image.asset(
                                'assets/images/kobbies-logo.png',
                                width: 230,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FadeTransition(
                        opacity: _logoFade,
                        child: Text(
                          t('auth.tagline'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      FadeTransition(
                        opacity: _cardFade,
                        child: SlideTransition(
                          position: _cardSlide,
                          child: AnimatedBuilder(
                            animation: _shake,
                            builder: (_, child) => Transform.translate(
                              offset: Offset(
                                math.sin(_shake.value * math.pi * 6) *
                                    8 *
                                    (1 - _shake.value),
                                0,
                              ),
                              child: child,
                            ),
                            child: AppCard(
                              padding: const EdgeInsets.all(20),
                              child: AnimatedSize(
                                duration: const Duration(milliseconds: 250),
                                curve: Curves.easeOut,
                                alignment: Alignment.topCenter,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 250),
                                  child: _verifying
                                      ? _buildVerify(t)
                                      : _buildForm(t),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Pilihan Masuk / Daftar: pil krem yang bergeser mengikuti pilihan
class _ModeToggle extends StatelessWidget {
  final bool register;
  final String loginLabel, registerLabel;
  final ValueChanged<bool> onChanged;
  const _ModeToggle({
    required this.register,
    required this.loginLabel,
    required this.registerLabel,
    required this.onChanged,
  });

  Widget _segment(String label, bool selected, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: AppColors.ink,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: const Color(0x1F3D3512)),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            alignment: register ? Alignment.centerRight : Alignment.centerLeft,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.chip,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: AppColors.chipBorder, width: 2),
                ),
              ),
            ),
          ),
          Row(
            children: [
              _segment(loginLabel, !register, () => onChanged(false)),
              _segment(registerLabel, register, () => onChanged(true)),
            ],
          ),
        ],
      ),
    );
  }
}

// Tombol utama bergaya chip: mengecil sedikit saat ditekan, spinner saat loading
class _PrimaryButton extends StatefulWidget {
  final String label;
  final bool loading;
  final VoidCallback onPressed;
  const _PrimaryButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });
  @override
  State<_PrimaryButton> createState() => _PrimaryButtonState();
}

class _PrimaryButtonState extends State<_PrimaryButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        if (!widget.loading) widget.onPressed();
      },
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 100),
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.chip,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: AppColors.chipBorder, width: 2),
          ),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: widget.loading
                ? const SizedBox(
                    key: ValueKey('loading'),
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.ink,
                    ),
                  )
                : Text(
                    widget.label,
                    key: const ValueKey('label'),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Colors.black,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

// Ikon hobi yang melayang pelan di latar belakang
class _Float {
  final IconData icon;
  final double x, y, size, phase;
  const _Float(this.icon, this.x, this.y, this.size, this.phase);
}

class _FloatingHobbies extends StatelessWidget {
  final Animation<double> animation;
  const _FloatingHobbies({required this.animation});

  static const _items = <_Float>[
    _Float(Icons.hiking, 0.06, 0.05, 46, 0.0),
    _Float(Icons.menu_book_rounded, 0.80, 0.04, 40, 0.2),
    _Float(Icons.sports_basketball_outlined, 0.88, 0.17, 40, 0.7),
    _Float(Icons.palette_outlined, 0.03, 0.16, 44, 0.45),
    _Float(Icons.camera_alt_outlined, 0.07, 0.88, 44, 0.3),
    _Float(Icons.music_note_rounded, 0.84, 0.90, 42, 0.6),
    _Float(Icons.rocket_launch_outlined, 0.45, 0.93, 38, 0.85),
  ];

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, c) => AnimatedBuilder(
          animation: animation,
          builder: (_, __) => Stack(
            children: [
              for (final i in _items)
                Positioned(
                  left:
                      c.maxWidth * i.x +
                      math.sin(2 * math.pi * (animation.value + i.phase)) * 8,
                  top:
                      c.maxHeight * i.y +
                      math.cos(2 * math.pi * (animation.value + i.phase)) * 10,
                  child: Container(
                    width: i.size,
                    height: i.size,
                    decoration: const BoxDecoration(
                      color: Color(0x99F7E1B5),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      i.icon,
                      size: i.size * 0.5,
                      color: const Color(0xAA4A3F1A),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
