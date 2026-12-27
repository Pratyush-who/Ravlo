import 'package:daily_mind/app/responsive_shell.dart';
import 'package:daily_mind/features/challenges/presentation/today_screen.dart';
import 'package:daily_mind/features/games_catalog/presentation/games_catalog_screen.dart';
import 'package:daily_mind/features/identity/presentation/profile_screen.dart';
import 'package:daily_mind/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:daily_mind/features/onboarding/presentation/intro_screen.dart';
import 'package:daily_mind/features/onboarding/presentation/splash_screen.dart';
import 'package:daily_mind/features/session/presentation/challenge_results_screen.dart';
import 'package:daily_mind/features/session/presentation/game_play_screen.dart';
import 'package:daily_mind/features/session/presentation/game_result_screen.dart';
import 'package:daily_mind/features/session/presentation/instructions_screen.dart';
import 'package:daily_mind/features/settings/presentation/settings_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/intro',
        name: 'intro',
        builder: (context, state) => const IntroScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/session/instructions',
        name: 'session-instructions',
        builder: (context, state) => const InstructionsScreen(),
      ),
      GoRoute(
        path: '/session/play',
        name: 'session-play',
        builder: (context, state) => const GamePlayScreen(),
      ),
      GoRoute(
        path: '/session/game-result',
        name: 'session-game-result',
        builder: (context, state) => const GameResultScreen(),
      ),
      GoRoute(
        path: '/session/results',
        name: 'session-results',
        builder: (context, state) => const ChallengeResultsScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ResponsiveShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/today',
                name: 'today',
                builder: (context, state) => const TodayScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/games',
                name: 'games',
                builder: (context, state) => const GamesCatalogScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/leaderboard',
                name: 'leaderboard',
                builder: (context, state) => const LeaderboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
