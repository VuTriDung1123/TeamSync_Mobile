import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/routes/app_router.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/utils/presence_service.dart';
import 'core/utils/push_notification_service.dart';
import 'core/utils/theme_provider.dart';

void main() async {
  // Bắt buộc phải có dòng này trước khi gọi các native code (như Firebase)
  WidgetsFlutterBinding.ensureInitialized();

  await dotenv.load(fileName: ".env");

  // Khởi tạo Firebase dựa trên nền tảng đang chạy (Android/iOS/Web)
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(
    // Bọc toàn bộ app bằng ProviderScope để Riverpod hoạt động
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

    return MaterialApp.router(
      title: 'TeamSync Mobile',
      debugShowCheckedModeBanner: false,
      routerConfig: router,
      themeMode: themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFFB7C5),
          brightness: Brightness.light,
        ),
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        scaffoldBackgroundColor: const Color(0xFFFFF5F7),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFFB7C5),
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 0),
        scaffoldBackgroundColor: const Color(0xFF121212),
      ),
    );
  }
}