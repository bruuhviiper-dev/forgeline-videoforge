import 'package:go_router/go_router.dart';
import '../core/common/app_state.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/editor/editor_screen.dart';
import '../screens/result/result_screen.dart';
import '../screens/paywall/paywall_screen.dart';
import '../screens/settings/settings_screen.dart';
import '../shared/main_shell.dart';
import '../data/video_model.dart';

class AppRouter {
  static GoRouter build(AppState appState) {
    return GoRouter(
      initialLocation: '/home',
      redirect: (ctx, state) {
        if (!appState.onboardingDone &&
            !state.matchedLocation.startsWith('/onboarding')) {
          return '/onboarding';
        }
        return null;
      },
      routes: [
        GoRoute(
          path: '/onboarding',
          builder: (_, __) => const OnboardingScreen(),
        ),
        ShellRoute(
          builder: (_, __, child) => MainShell(child: child),
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
            GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          ],
        ),
        GoRoute(
          path: '/editor',
          builder: (_, s) => EditorScreen(sourcePath: s.extra as String),
        ),
        GoRoute(
          path: '/result',
          builder: (_, s) => ResultScreen(job: s.extra as VideoJob),
        ),
        GoRoute(
          path: '/paywall',
          builder: (_, __) => const PaywallScreen(),
        ),
      ],
    );
  }
}
