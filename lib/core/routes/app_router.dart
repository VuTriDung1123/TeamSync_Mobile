import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/data/auth_repository.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/home_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/signup_screen.dart';
import '../../features/chat/presentation/screens/search_user_screen.dart';
import '../../features/profile/presentation/screens/settings_screen.dart';
import '../../features/projects/data/models/project_model.dart';
import '../../features/projects/presentation/screens/project_detail_screen.dart';
import '../../features/search/presentation/screens/global_search_screen.dart';

class _GoRouterRefreshStream extends ChangeNotifier {
  late final StreamSubscription<dynamic> _subscription;

  _GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

final goRouterProvider = Provider<GoRouter>((ref) {
  final authRepository = ref.read(authRepositoryProvider);
  final refreshListenable = _GoRouterRefreshStream(authRepository.authStateChanges);
  ref.onDispose(refreshListenable.dispose);

  return GoRouter(
    initialLocation: FirebaseAuth.instance.currentUser != null ? '/home' : '/login',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final isAuthenticated = FirebaseAuth.instance.currentUser != null;
      final location = state.matchedLocation;
      final isAuthPage = location == '/login' ||
          location == '/signup' ||
          location == '/forgot-password';

      // 1. Chưa đăng nhập mà vào trang bên trong -> Đuổi về Login
      if (!isAuthenticated && !isAuthPage) {
        return '/login';
      }

      // 2. Đã đăng nhập mà ở các trang Auth -> Vào Home
      if (isAuthenticated && isAuthPage) {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchUserScreen(),
      ),
      GoRoute(
        path: '/global-search',
        builder: (context, state) => const GlobalSearchScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/project-detail',
        redirect: (context, state) {
          if (state.extra is! ProjectModel) return '/home';
          return null;
        },
        builder: (context, state) {
          final project = state.extra as ProjectModel;
          return ProjectDetailScreen(project: project);
        },
      ),
    ],
  );
});
