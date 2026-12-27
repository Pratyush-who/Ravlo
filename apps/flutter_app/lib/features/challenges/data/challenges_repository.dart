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

  Future<DailyChallenge> fetchTodayChallenge() async {
    try {
      final data = await _apiClient.get('/api/v1/challenges/today');
      await _localStore.cacheJson(_cacheNamespace, 'today', jsonEncode(data));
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
