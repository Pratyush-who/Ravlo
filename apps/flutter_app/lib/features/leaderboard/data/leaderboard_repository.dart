import 'package:daily_mind/core/network/api_client.dart';
import 'package:daily_mind/features/leaderboard/domain/leaderboard_entry.dart';

class LeaderboardRepository {
  LeaderboardRepository({required this._apiClient});

  final ApiClient _apiClient;

  Future<LeaderboardPage> fetchDailyLeaderboard({int limit = 50}) async {
    final data = await _apiClient.get(
      '/api/v1/leaderboard/daily',
      queryParameters: {'limit': limit},
    );
    return LeaderboardPage.fromJson(data);
  }

  Future<MyRankSummary> fetchMyRank() async {
    final data = await _apiClient.get('/api/v1/leaderboard/daily/me');
    return MyRankSummary.fromJson(data);
  }
}
