import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config.dart';
import '../../core/l10n.dart';
import '../../core/theme.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/confirm_dialog.dart';

const kAppVersion = '1.0.0';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');

  String Function(String, [Map<String, String>?]) get _t =>
      context.read<SettingsProvider>().t;

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ---------- bahasa ----------
  Future<void> _pickLanguage() async {
    final settings = context.read<SettingsProvider>();
    final code = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                settings.t('settings.language'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final e in kLanguageNames.entries)
              ListTile(
                title: Text(e.value),
                trailing: settings.lang == e.key
                    ? const Icon(Icons.check, color: AppColors.accent)
                    : null,
                onTap: () => Navigator.pop(ctx, e.key),
              ),
          ],
        ),
      ),
    );
    if (code != null) settings.setLang(code);
  }

  // ---------- email ----------
  Future<void> _changeEmail() async {
    final t = _t;
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('settings.changeEmail')),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: t('settings.newEmail')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('common.save')),
          ),
        ],
      ),
    );
    final email = c.text.trim().toLowerCase();
    if (ok != true || !mounted) return;
    if (!_emailRe.hasMatch(email)) {
      _snack(t('auth.invalidEmail'));
      return;
    }
    try {
      await supabase.auth.updateUser(UserAttributes(email: email));
      if (mounted) _snack(t('settings.emailRequested'));
    } on AuthException catch (e) {
      if (mounted) _snack(e.message);
    } catch (e) {
      if (mounted) _snack('$e');
    }
  }

  // ---------- password ----------
  Future<void> _changePassword() async {
    final t = _t;
    final cur = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t('settings.changePassword')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: cur,
              obscureText: true,
              decoration: InputDecoration(labelText: t('settings.oldPassword')),
            ),
            TextField(
              controller: next,
              obscureText: true,
              decoration: InputDecoration(labelText: t('settings.newPassword')),
            ),
            TextField(
              controller: confirm,
              obscureText: true,
              decoration: InputDecoration(labelText: t('auth.confirmPassword')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t('common.cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t('common.save')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (next.text.length < 6) {
      _snack(t('auth.passwordMin'));
      return;
    }
    if (next.text != confirm.text) {
      _snack(t('auth.passwordMismatch'));
      return;
    }
    try {
      final email = supabase.auth.currentUser?.email;
      if (email == null) throw 'Email tidak ditemukan';
      // verifikasi password lama dengan login ulang
      await supabase.auth.signInWithPassword(email: email, password: cur.text);
      await supabase.auth.updateUser(UserAttributes(password: next.text));
      if (mounted) _snack(t('settings.passwordChanged'));
    } on AuthException catch (e) {
      if (mounted) {
        _snack(
          e.message.toLowerCase().contains('invalid login')
              ? t('settings.oldPasswordWrong')
              : e.message,
        );
      }
    } catch (e) {
      if (mounted) _snack('$e');
    }
  }

  // ---------- keluar ----------
  Future<void> _logout() async {
    final t = _t;
    final nav = Navigator.of(context);
    final ok = await confirmDialog(
      context,
      title: t('settings.logoutTitle'),
      message: t('settings.logoutMsg'),
      confirmLabel: t('settings.logout'),
    );
    if (!ok) return;
    // tutup layar yang numpuk dulu, kalau tidak layar ini tetap tampil
    // di atas halaman login
    nav.popUntil((r) => r.isFirst);
    await supabase.auth.signOut();
  }

  // ---------- hapus akun ----------
  Future<void> _deleteAccount() async {
    final t = _t;
    final nav = Navigator.of(context);
    final word = t('settings.deleteWord');
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(t('settings.deleteTitle')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('settings.deleteMsg', {'word': word})),
              const SizedBox(height: 12),
              TextField(
                controller: c,
                onChanged: (_) => setS(() {}),
                decoration: InputDecoration(hintText: word),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('common.cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: c.text == word ? () => Navigator.pop(ctx, true) : null,
              child: Text(t('settings.deleteAccount')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await supabase.rpc('delete_my_account');
      try {
        await supabase.auth.signOut(scope: SignOutScope.local);
      } catch (_) {}
      nav.popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) _snack(t('settings.deleteFailed', {'e': '$e'}));
    }
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
    child: Text(
      title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final t = settings.t;
    final email = supabase.auth.currentUser?.email ?? '';

    return Scaffold(
      appBar: AppBar(title: Text(t('settings.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          _section(t('settings.account')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.email_outlined),
                  title: Text(t('settings.email')),
                  subtitle: Text(email),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _changeEmail,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: Text(t('settings.changePassword')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _changePassword,
                ),
              ],
            ),
          ),
          _section(t('settings.preferences')),
          AppCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.language),
              title: Text(t('settings.language')),
              subtitle: Text(kLanguageNames[settings.lang] ?? settings.lang),
              trailing: const Icon(Icons.chevron_right),
              onTap: _pickLanguage,
            ),
          ),
          _section(t('settings.about')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(t('settings.aboutApp')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'Kobbies',
                    applicationVersion: kAppVersion,
                    applicationLegalese: t('settings.legalese'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.tag),
                  title: Text(t('settings.version')),
                  trailing: const Text(kAppVersion),
                ),
              ],
            ),
          ),
          _section(t('settings.session')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(t('settings.logout')),
                  onTap: _logout,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_forever, color: Colors.red),
                  title: Text(
                    t('settings.deleteAccount'),
                    style: const TextStyle(color: Colors.red),
                  ),
                  onTap: _deleteAccount,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
