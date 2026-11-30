import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/routes/app_router.dart';
import 'core/utils/presence_service.dart';
import 'core/utils/push_notification_service.dart';
import 'core/utils/theme_provider.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: '.env');

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(
    const ProviderScope(
      child: TeamSyncApp(),
    ),
  );
}

class TeamSyncApp extends ConsumerStatefulWidget {
  const TeamSyncApp({super.key});

  @override
  ConsumerState<TeamSyncApp> createState() => _TeamSyncAppState();
}

class _TeamSyncAppState extends ConsumerState<TeamSyncApp> {
  @override
  void initState() {
    super.initState();
    PresenceService().init();
    PushNotificationService().initNotifications();
  }

  @override
  void dispose() {
    PresenceService().dispose();
    PushNotificationService().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(goRouterProvider);
    final themeMode = ref.watch(themeProvider);

    final lightBase = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFFFB7C5),
        brightness: Brightness.light,
      ),
      appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
      scaffoldBackgroundColor: const Color(0xFFFFF5F7),
    );

    final darkBase = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFFFB7C5),
        brightness: Brightness.dark,
      ),
      appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
      scaffoldBackgroundColor: const Color(0xFF121212),
    );

    return MaterialApp.router(
      title: 'TeamSync Mobile',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      themeMode: themeMode,
      theme: lightBase.copyWith(
        textTheme: GoogleFonts.nunitoTextTheme(lightBase.textTheme),
      ),
      darkTheme: darkBase.copyWith(
        textTheme: GoogleFonts.nunitoTextTheme(darkBase.textTheme),
      ),
    );
  }
}
