import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/features/leaderboard/data/leaderboard_repository.dart';
import 'package:daily_mind/features/leaderboard/domain/leaderboard_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final leaderboardRepositoryProvider = Provider<LeaderboardRepository>((ref) {
  return LeaderboardRepository(
    apiClient: ref.watch(apiClientProvider),
    localStore: ref.watch(localStoreProvider),
  );
});

final dailyLeaderboardProvider = FutureProvider<CachedLeaderboardResult>((ref) async {
  return ref.watch(leaderboardRepositoryProvider).fetchDailyWithCacheMeta();
});

final myDailyRankProvider = FutureProvider<MyRankSummary?>((ref) async {
  final token = ref.watch(installationTokenHolderProvider);
  if (token == null || token.isEmpty) return null;
  try {
    return await ref.watch(leaderboardRepositoryProvider).fetchMyRank();
  } catch (_) {
    return null;
  }
});
