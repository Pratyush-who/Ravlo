import 'dart:convert';

import 'package:daily_mind/core/network/api_client.dart';
import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:daily_mind/core/providers/core_providers.dart';
import 'package:daily_mind/features/leaderboard/domain/leaderboard_entry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CachedLeaderboardResult {
  const CachedLeaderboardResult({
    required this.page,
    required this.cachedAtUtc,
    required this.isFromCache,
  });

  final LeaderboardPage page;
  final DateTime cachedAtUtc;
  final bool isFromCache;
}

class LeaderboardRepository {
  LeaderboardRepository({
    required this._apiClient,
    required this._localStore,
  });

  final ApiClient _apiClient;
  final LocalStore _localStore;

  static const _cacheNamespace = 'leaderboard';
  static const _cacheKey = 'daily';

  Future<LeaderboardPage> fetchDailyLeaderboard({int limit = 50}) async {
    final result = await fetchDailyWithCacheMeta(limit: limit);
    return result.page;
  }

  Future<CachedLeaderboardResult> fetchDailyWithCacheMeta({
    int limit = 50,
  }) async {
    try {
      final data = await _apiClient.get(
        '/api/v1/leaderboard/daily',
        queryParameters: {'limit': limit},
      );
      final nowUtc = DateTime.now().toUtc();
      await _localStore.cacheJson(
        _cacheNamespace,
        _cacheKey,
        jsonEncode({
          'cached_at_utc': nowUtc.toIso8601String(),
          'data': data,
        }),
      );
      return CachedLeaderboardResult(
        page: LeaderboardPage.fromJson(data),
        cachedAtUtc: nowUtc,
        isFromCache: false,
      );
    } catch (_) {
      final cached =
          await _localStore.readCachedJson(_cacheNamespace, _cacheKey);
      if (cached != null) {
        final decoded = jsonDecode(cached) as Map<String, dynamic>;
        final data = decoded['data'] as Map<String, dynamic>;
        final cachedAt =
            DateTime.tryParse(decoded['cached_at_utc'] as String? ?? '')
                    ?.toUtc() ??
                DateTime.now().toUtc();
        return CachedLeaderboardResult(
          page: LeaderboardPage.fromJson(data),
          cachedAtUtc: cachedAt,
          isFromCache: true,
        );
      }
      rethrow;
    }
  }

  Future<MyRankSummary> fetchMyRank() async {
    final data = await _apiClient.get('/api/v1/leaderboard/daily/me');
    return MyRankSummary.fromJson(data);
  }
}

final cachedLeaderboardMetaProvider =
    FutureProvider<CachedLeaderboardResult>((ref) async {
  return ref
      .watch(
        Provider<LeaderboardRepository>(
          (r) => LeaderboardRepository(
            apiClient: r.watch(apiClientProvider),
            localStore: r.watch(localStoreProvider),
          ),
        ),
      )
      .fetchDailyWithCacheMeta();
});
