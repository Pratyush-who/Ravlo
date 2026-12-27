-- name: CountPlayerAttemptsForChallenge :one
SELECT COUNT(*)::int AS attempt_count
FROM game_attempts
WHERE challenge_id = $1 AND player_id = $2;

-- name: ListPlayerAttemptsForChallenge :many
SELECT id, challenge_id, player_id, attempt_number, status, total_score, total_duration_ms, is_valid, started_at, completed_at
FROM game_attempts
WHERE challenge_id = $1 AND player_id = $2
ORDER BY attempt_number ASC;

-- name: GetAttemptByID :one
SELECT id, challenge_id, player_id, attempt_number, status, total_score, total_duration_ms, is_valid, started_at, completed_at
FROM game_attempts
WHERE id = $1;

-- name: CreateAttempt :one
INSERT INTO game_attempts (challenge_id, player_id, attempt_number, status, is_valid)
VALUES ($1, $2, $3, 'in_progress', TRUE)
RETURNING id, challenge_id, player_id, attempt_number, status, total_score, total_duration_ms, is_valid, started_at, completed_at;

-- name: UpsertGameResult :one
INSERT INTO game_results (attempt_id, game_id, score, duration_ms, is_valid, metadata)
VALUES ($1, $2, $3, $4, $5, $6)
ON CONFLICT (attempt_id, game_id) DO UPDATE
SET
    score = EXCLUDED.score,
    duration_ms = EXCLUDED.duration_ms,
    is_valid = EXCLUDED.is_valid,
    metadata = EXCLUDED.metadata,
    submitted_at = NOW()
RETURNING id, attempt_id, game_id, score, duration_ms, is_valid, metadata, submitted_at;

-- name: ListGameResultsForAttempt :many
SELECT id, attempt_id, game_id, score, duration_ms, is_valid, metadata, submitted_at
FROM game_results
WHERE attempt_id = $1
ORDER BY submitted_at ASC;

-- name: CompleteAttempt :one
UPDATE game_attempts
SET
    status = 'completed',
    total_score = $2,
    total_duration_ms = $3,
    is_valid = $4,
    completed_at = NOW()
WHERE id = $1
RETURNING id, challenge_id, player_id, attempt_number, status, total_score, total_duration_ms, is_valid, started_at, completed_at;

-- name: IsGameInChallenge :one
SELECT EXISTS (
    SELECT 1
    FROM daily_challenge_games
    WHERE challenge_id = $1 AND game_id = $2
) AS exists;
