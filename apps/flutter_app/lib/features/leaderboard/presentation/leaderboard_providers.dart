import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/features/leaderboard/data/leaderboard_repository.dart';
import 'package:daily_mind/features/leaderboard/domain/leaderboard_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final leaderboardRepositoryProvider = Provider<LeaderboardRepository>((ref) {
  return LeaderboardRepository(apiClient: ref.watch(apiClientProvider));
});

final dailyLeaderboardProvider = FutureProvider<LeaderboardPage>((ref) async {
  return ref.watch(leaderboardRepositoryProvider).fetchDailyLeaderboard();
});
