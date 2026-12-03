import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:timeago/timeago.dart' as timeago;

import 'core/config.dart';
import 'core/theme.dart';
import 'providers/community_provider.dart';
import 'providers/event_provider.dart';
import 'providers/friend_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/post_provider.dart';
import 'providers/profile_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/main_shell.dart';
import 'screens/onboarding/interest_picker_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: kSupabaseUrl, anonKey: kSupabaseAnonKey);
  timeago.setLocaleMessages('id', timeago.IdMessages());
  // bahasa pilihan user dimuat dulu supaya layar pertama sudah benar
  final settings = SettingsProvider(await SharedPreferences.getInstance());
  runApp(App(settings: settings));
}

class App extends StatelessWidget {
  final SettingsProvider settings;
  const App({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => CommunityProvider()),
        ChangeNotifierProvider(create: (_) => PostProvider()),
        ChangeNotifierProvider(create: (_) => EventProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => ProfileProvider()),
        ChangeNotifierProvider(create: (_) => FriendProvider()),
      ],
      child: MaterialApp(
        title: 'Kobbies',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        // di layar lebar (laptop/tablet) tampilan dibatasi 600 px di tengah,
        // di HP tidak ada efeknya
        builder: (context, child) => ColoredBox(
          color: AppColors.bg,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: child,
            ),
          ),
        ),
        home: StreamBuilder<AuthState>(
          stream: supabase.auth.onAuthStateChange,
          builder: (context, _) => supabase.auth.currentSession == null
              ? const LoginScreen()
              : const _AuthGate(),
        ),
      ),
    );
  }
}

// Gerbang setelah login: memuat profil dulu, lalu memutuskan akun ini
// langsung ke beranda atau harus melewati onboarding (pilih ketertarikan).
class _AuthGate extends StatefulWidget {
  const _AuthGate();
  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => context.read<ProfileProvider>().fetch(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pp = context.watch<ProfileProvider>();
    final uid = supabase.auth.currentUser?.id;

    // profil belum dimuat untuk akun yang sedang login
    if (pp.loadedUserId != uid) {
      if (pp.error != null && !pp.loading) {
        return Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Gagal memuat profil:\n${pp.error}',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: pp.fetch,
                    child: const Text('Coba lagi'),
                  ),
                  TextButton(
                    onPressed: () => supabase.auth.signOut(),
                    child: const Text('Keluar'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (!pp.onboarded) return const InterestPickerScreen(onboarding: true);
    return const MainShell();
  }
}
