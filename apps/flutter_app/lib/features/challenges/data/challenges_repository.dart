import 'dart:convert';

import 'package:daily_mind/core/network/api_client.dart';
import 'package:daily_mind/core/persistence/local_store.dart';
import 'package:daily_mind/features/challenges/domain/daily_challenge.dart';
import 'package:daily_mind/features/challenges/domain/mini_game.dart';

class ChallengesRepository {
  ChallengesRepository({
    required this._apiClient,
    required this._localStore,
  });

  final ApiClient _apiClient;
  final LocalStore _localStore;

  static const _cacheNamespace = 'challenges';

  /// Fetches today's challenge and opportunistically caches upcoming challenges.
  Future<DailyChallenge> fetchTodayChallenge() async {
    try {
      final data = await _apiClient.get('/api/v1/challenges/today');
      await _localStore.cacheJson(_cacheNamespace, 'today', jsonEncode(data));
      // Best-effort cache of upcoming challenges for offline play.
      _cacheUpcomingQuietly();
      return DailyChallenge.fromJson(data);
    } catch (_) {
      final cached = await _localStore.readCachedJson(_cacheNamespace, 'today');
      if (cached != null) {
        final decoded = jsonDecode(cached) as Map<String, dynamic>;
        return DailyChallenge.fromJson(decoded, isFromCache: true);
      }
      rethrow;
    }
  }

  Future<void> _cacheUpcomingQuietly() async {
    try {
      final upcoming = await _apiClient.get(
        '/api/v1/challenges/upcoming',
        queryParameters: const {'days': 3},
      );
      await _localStore.cacheJson(
        _cacheNamespace,
        'upcoming',
        jsonEncode(upcoming),
      );
    } catch (_) {
      // Non-fatal offline cache warm-up.
    }
  }

  Future<List<DailyChallenge>> readCachedUpcoming() async {
    final raw = await _localStore.readCachedJson(_cacheNamespace, 'upcoming');
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = decoded['challenges'] as List<dynamic>? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map((c) => DailyChallenge.fromJson(c, isFromCache: true))
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<List<MiniGame>> fetchGamesCatalog() async {
    try {
      final data = await _apiClient.get('/api/v1/games');
      await _localStore.cacheJson(_cacheNamespace, 'catalog', jsonEncode(data));
      return _parseCatalog(data);
    } catch (_) {
      final cached =
          await _localStore.readCachedJson(_cacheNamespace, 'catalog');
      if (cached != null) {
        final decoded = jsonDecode(cached) as Map<String, dynamic>;
        return _parseCatalog(decoded);
      }
      rethrow;
    }
  }

  List<MiniGame> _parseCatalog(Map<String, dynamic> data) {
    final rawGames = data['games'] as List<dynamic>? ?? const [];
    return rawGames
        .whereType<Map<String, dynamic>>()
        .map(MiniGame.fromJson)
        .toList(growable: false);
  }
}
