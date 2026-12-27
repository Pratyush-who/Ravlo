import 'package:daily_mind/app/responsive_shell.dart';
import 'package:daily_mind/features/challenges/presentation/game_shell_screen.dart';
import 'package:daily_mind/features/challenges/presentation/today_screen.dart';
import 'package:daily_mind/features/games_catalog/presentation/games_catalog_screen.dart';
import 'package:daily_mind/features/identity/presentation/profile_screen.dart';
import 'package:daily_mind/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/today',
    routes: [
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
                routes: [
                  GoRoute(
                    path: ':gameId',
                    name: 'game-shell',
                    builder: (context, state) {
                      final gameId = state.pathParameters['gameId']!;
                      return GameShellScreen(gameId: gameId);
                    },
                  ),
                ],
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
