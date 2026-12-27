import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/features/challenges/data/challenges_repository.dart';
import 'package:daily_mind/features/challenges/domain/daily_challenge.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final challengesRepositoryProvider = Provider<ChallengesRepository>((ref) {
  return ChallengesRepository(
    apiClient: ref.watch(apiClientProvider),
    localStore: ref.watch(localStoreProvider),
  );
});

final todayChallengeProvider = FutureProvider<DailyChallenge>((ref) async {
  return ref.watch(challengesRepositoryProvider).fetchTodayChallenge();
});

final gamesCatalogProvider = FutureProvider<List<MiniGame>>((ref) async {
  return ref.watch(challengesRepositoryProvider).fetchGamesCatalog();
});
