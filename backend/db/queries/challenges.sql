-- name: ListActiveMiniGames :many
SELECT id, name, category, description, max_score, is_implemented, is_active, sort_order, created_at
FROM mini_games
WHERE is_active = TRUE
ORDER BY sort_order ASC;

-- name: ListAllMiniGames :many
SELECT id, name, category, description, max_score, is_implemented, is_active, sort_order, created_at
FROM mini_games
ORDER BY sort_order ASC;

-- name: GetDailyChallengeByDate :one
SELECT id, challenge_date, total_max_score, max_attempts, selection_seed, created_at
FROM daily_challenges
WHERE challenge_date = $1;

-- name: CreateDailyChallenge :one
INSERT INTO daily_challenges (challenge_date, total_max_score, max_attempts, selection_seed)
VALUES ($1, 100, 3, $2)
ON CONFLICT (challenge_date) DO UPDATE
SET selection_seed = daily_challenges.selection_seed
RETURNING id, challenge_date, total_max_score, max_attempts, selection_seed, created_at;

-- name: AddDailyChallengeGame :exec
INSERT INTO daily_challenge_games (challenge_id, game_id, slot_order, config_json)
VALUES ($1, $2, $3, $4)
ON CONFLICT (challenge_id, game_id) DO NOTHING;

-- name: GetDailyChallengeGames :many
SELECT
    dcg.challenge_id,
    dcg.game_id,
    dcg.slot_order,
    dcg.config_json,
    mg.name,
    mg.category,
    mg.description,
    mg.max_score,
    mg.is_implemented,
    mg.is_active,
    mg.sort_order
FROM daily_challenge_games dcg
INNER JOIN mini_games mg ON mg.id = dcg.game_id
WHERE dcg.challenge_id = $1
ORDER BY dcg.slot_order ASC;
