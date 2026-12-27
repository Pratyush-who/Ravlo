-- name: ListAllGames :many
SELECT id, slug, name, category, description, max_score, config_version, default_config, is_active, sort_order, created_at, updated_at
FROM games
ORDER BY sort_order ASC;

-- name: ListActiveGames :many
SELECT id, slug, name, category, description, max_score, config_version, default_config, is_active, sort_order, created_at, updated_at
FROM games
WHERE is_active = TRUE
ORDER BY sort_order ASC;

-- name: GetDailyChallengeByDate :one
SELECT id, challenge_date, status, config_version, challenge_seed, total_max_score, max_attempts, published_at, locked_at, created_at, updated_at
FROM daily_challenges
WHERE challenge_date = $1;

-- name: GetDailyChallengeByID :one
SELECT id, challenge_date, status, config_version, challenge_seed, total_max_score, max_attempts, published_at, locked_at, created_at, updated_at
FROM daily_challenges
WHERE id = $1;

-- name: GetDailyChallengeByIDForUpdate :one
SELECT id, challenge_date, status, config_version, challenge_seed, total_max_score, max_attempts, published_at, locked_at, created_at, updated_at
FROM daily_challenges
WHERE id = $1
FOR UPDATE;

-- name: CreateDailyChallenge :one
INSERT INTO daily_challenges (challenge_date, status, config_version, challenge_seed, total_max_score, max_attempts, published_at)
VALUES ($1, $2, $3, $4, 100, 3, $5)
ON CONFLICT (challenge_date) DO UPDATE
SET updated_at = daily_challenges.updated_at
RETURNING id, challenge_date, status, config_version, challenge_seed, total_max_score, max_attempts, published_at, locked_at, created_at, updated_at;

-- name: PublishDailyChallenge :one
UPDATE daily_challenges
SET
    status = 'published',
    published_at = COALESCE(published_at, NOW()),
    updated_at = NOW()
WHERE challenge_date = $1 AND status = 'draft'
RETURNING id, challenge_date, status, config_version, challenge_seed, total_max_score, max_attempts, published_at, locked_at, created_at, updated_at;

-- name: LockDailyChallenge :exec
UPDATE daily_challenges
SET
    status = 'locked',
    locked_at = COALESCE(locked_at, NOW()),
    updated_at = NOW()
WHERE id = $1 AND status IN ('draft', 'published');

-- name: AddDailyChallengeGame :exec
INSERT INTO daily_challenge_games (daily_challenge_id, game_id, position, game_seed, config_version, config)
VALUES ($1, $2, $3, $4, $5, $6)
ON CONFLICT (daily_challenge_id, game_id) DO NOTHING;

-- name: GetDailyChallengeGames :many
SELECT
    dcg.id,
    dcg.daily_challenge_id,
    dcg.game_id,
    dcg.position,
    dcg.game_seed,
    dcg.config_version,
    dcg.config,
    g.slug,
    g.name,
    g.category,
    g.description,
    g.max_score,
    g.sort_order
FROM daily_challenge_games dcg
INNER JOIN games g ON g.id = dcg.game_id
WHERE dcg.daily_challenge_id = $1
ORDER BY dcg.position ASC;

-- name: ListUpcomingChallenges :many
SELECT id, challenge_date, status, config_version, challenge_seed, total_max_score, max_attempts, published_at, locked_at, created_at, updated_at
FROM daily_challenges
WHERE challenge_date > $1 AND challenge_date <= $2 AND status IN ('published', 'locked')
ORDER BY challenge_date ASC;
