-- name: GetPlatformSummary :one
SELECT
    (SELECT COUNT(*)::bigint FROM players) AS total_players,
    (SELECT COUNT(*)::bigint FROM mini_games) AS total_mini_games,
    (SELECT COUNT(*)::bigint FROM daily_challenges) AS total_daily_challenges,
    (SELECT COUNT(*)::bigint FROM game_attempts WHERE status = 'completed' AND is_valid = TRUE) AS total_completed_attempts;
