import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme.dart';
import '../../providers/post_provider.dart';
import '../../providers/profile_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/app_card.dart';
import '../../widgets/interest_tags.dart';
import '../../widgets/user_avatar.dart';
import '../onboarding/interest_picker_screen.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _username;
  late final TextEditingController _bio;
  bool _saving = false;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    final pp = context.read<ProfileProvider>();
    _username = TextEditingController(text: pp.username);
    _bio = TextEditingController(text: pp.bio ?? '');
  }

  @override
  void dispose() {
    _username.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ---------- foto ----------
  Future<void> _photoMenu() async {
    final pp = context.read<ProfileProvider>();
    final t = context.read<SettingsProvider>().t;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(t('edit.photoGallery')),
              onTap: () => Navigator.pop(ctx, 'pick'),
            ),
            if (pp.avatarUrl != null)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(t('edit.photoRemove')),
                onTap: () => Navigator.pop(ctx, 'remove'),
              ),
          ],
        ),
      ),
    );
    if (choice == 'pick') await _pickPhoto();
    if (choice == 'remove') await _removePhoto();
  }

  Future<void> _pickPhoto() async {
    final pp = context.read<ProfileProvider>();
    final posts = context.read<PostProvider>();
    final t = context.read<SettingsProvider>().t;
    final x = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
      maxWidth: 800,
    );
    if (x == null) return;
    setState(() => _uploading = true);
    try {
      await pp.setAvatar(x);
      posts.fetch(); // supaya avatar di feed ikut berubah
    } catch (e) {
      if (mounted) _snack(t('edit.photoFailed', {'e': '$e'}));
    }
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _removePhoto() async {
    final pp = context.read<ProfileProvider>();
    final posts = context.read<PostProvider>();
    final t = context.read<SettingsProvider>().t;
    try {
      await pp.removeAvatar();
      posts.fetch();
    } catch (e) {
      if (mounted) _snack(t('edit.photoFailed', {'e': '$e'}));
    }
  }

  // ---------- username + bio ----------
  Future<void> _saveProfile() async {
    final pp = context.read<ProfileProvider>();
    final posts = context.read<PostProvider>();
    final t = context.read<SettingsProvider>().t;
    final name = _username.text.trim();
    if (!RegExp(r'^[a-zA-Z0-9_.]{3,20}$').hasMatch(name)) {
      _snack(t('auth.usernameRule'));
      return;
    }
    setState(() => _saving = true);
    try {
      if (name != pp.username) await pp.updateUsername(name);
      if (_bio.text.trim() != (pp.bio ?? '')) await pp.updateBio(_bio.text);
      posts.fetch();
      if (mounted) _snack(t('edit.saved'));
    } on PostgrestException catch (e) {
      // 23505 = unique violation (username sudah dipakai)
      if (mounted) {
        _snack(
          e.code == '23505'
              ? t('edit.usernameTaken')
              : t('edit.saveFailed', {'e': e.message}),
        );
      }
    } catch (e) {
      if (mounted) _snack(t('edit.saveFailed', {'e': '$e'}));
    }
    if (mounted) setState(() => _saving = false);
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
    final pp = context.watch<ProfileProvider>();
    final t = context.watch<SettingsProvider>().t;

    return Scaffold(
      appBar: AppBar(title: Text(t('edit.title'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: GestureDetector(
              onTap: _uploading ? null : _photoMenu,
              child: Stack(
                children: [
                  UserAvatar(
                    name: pp.username.isEmpty ? 'U' : pp.username,
                    imageUrl: pp.avatarUrl,
                    radius: 52,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: AppColors.accent,
                      child: _uploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.camera_alt,
                              size: 16,
                              color: Colors.white,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Center(
            child: TextButton(
              onPressed: _uploading ? null : _photoMenu,
              child: Text(t('edit.changePhoto')),
            ),
          ),
          _section(t('edit.profileSection')),
          AppCard(
            child: Column(
              children: [
                TextField(
                  controller: _username,
                  decoration: InputDecoration(labelText: t('edit.username')),
                ),
                TextField(
                  controller: _bio,
                  maxLines: 3,
                  maxLength: 150,
                  decoration: InputDecoration(labelText: t('edit.bio')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: _saving ? null : _saveProfile,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(t('common.save')),
            ),
          ),
          _section(t('edit.interestsSection')),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (pp.interests.isEmpty)
                  Text(t('edit.interestsEmpty'))
                else
                  InterestTags(tags: pp.interests),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const InterestPickerScreen(),
                    ),
                  ),
                  icon: Icon(
                    pp.interests.isEmpty ? Icons.add : Icons.edit_outlined,
                    size: 18,
                  ),
                  label: Text(
                    pp.interests.isEmpty
                        ? t('edit.interestsAdd')
                        : t('edit.interestsChange'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
