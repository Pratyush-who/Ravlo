-- name: GetDailyLeaderboard :many
WITH best_attempts AS (
    SELECT DISTINCT ON (ga.player_id)
        ga.id AS attempt_id,
        ga.player_id,
        ga.attempt_number,
        ga.total_score,
        ga.total_duration_ms,
        ga.completed_at
    FROM game_attempts ga
    INNER JOIN daily_challenges dc ON dc.id = ga.challenge_id
    WHERE dc.challenge_date = $1
      AND ga.status = 'completed'
      AND ga.is_valid = TRUE
    ORDER BY
        ga.player_id,
        ga.total_score DESC,
        ga.total_duration_ms ASC,
        ga.completed_at ASC
)
SELECT
    ROW_NUMBER() OVER (
        ORDER BY ba.total_score DESC, ba.total_duration_ms ASC, ba.completed_at ASC
    )::int AS rank,
    ba.player_id,
    p.display_name,
    ba.attempt_id,
    ba.attempt_number,
    ba.total_score,
    ba.total_duration_ms,
    ba.completed_at
FROM best_attempts ba
INNER JOIN players p ON p.id = ba.player_id
ORDER BY ba.total_score DESC, ba.total_duration_ms ASC, ba.completed_at ASC
LIMIT $2 OFFSET $3;

-- name: CountDailyLeaderboardPlayers :one
SELECT COUNT(DISTINCT ga.player_id)::int AS player_count
FROM game_attempts ga
INNER JOIN daily_challenges dc ON dc.id = ga.challenge_id
WHERE dc.challenge_date = $1
  AND ga.status = 'completed'
  AND ga.is_valid = TRUE;
