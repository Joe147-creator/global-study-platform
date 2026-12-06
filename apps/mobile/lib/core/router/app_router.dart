import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_strings.dart';
import '../../features/auth/application/auth_controller.dart';
import '../../features/auth/presentation/auth_screens.dart';
import '../../features/auth/presentation/onboarding_screen.dart';
import '../../features/auth/presentation/profile_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/home/presentation/splash_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh();
  ref.listen<AuthState>(authControllerProvider, (previous, next) {
    if (previous?.user?.id != next.user?.id ||
        previous?.user?.role != next.user?.role ||
        previous?.user?.locale != next.user?.locale ||
        previous?.isLoading != next.isLoading ||
        previous?.failure?.code != next.failure?.code) {
      refresh.refresh();
    }
  });

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;
      final isPublicAuthRoute = const {
        '/onboarding',
        '/login',
        '/register',
        '/forgot-password',
      }.contains(location);

      if (location == '/splash') {
        return auth.isAuthenticated ? '/home' : '/onboarding';
      }
      if (!auth.isAuthenticated &&
          (location == '/home' || location == '/profile')) {
        return '/login?from=${Uri.encodeComponent(state.uri.toString())}';
      }
      if (location == '/moderation' &&
          !const {'moderator', 'admin'}.contains(auth.user?.role)) {
        return auth.isAuthenticated ? '/home' : '/login';
      }
      if (auth.isAuthenticated && isPublicAuthRoute) {
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegistrationScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const PasswordRecoveryScreen(),
      ),
      GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/moderation',
        builder: (context, state) => const _ModerationPlaceholder(),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

class _RouterRefresh extends ChangeNotifier {
  void refresh() => notifyListeners();
}

class _ModerationPlaceholder extends StatelessWidget {
  const _ModerationPlaceholder();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.moderation)),
      body: Center(child: Text(strings.comingSoon)),
    );
  }
}
