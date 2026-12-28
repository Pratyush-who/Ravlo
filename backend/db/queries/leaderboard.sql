-- name: UpsertLeaderboardEntryIfBetter :exec
INSERT INTO leaderboard_entries (
    daily_challenge_id,
    installation_id,
    attempt_id,
    display_name_snapshot,
    score,
    total_duration_ms,
    achieved_at,
    updated_at
)
VALUES ($1, $2, $3, $4, $5, $6, $7, NOW())
ON CONFLICT (daily_challenge_id, installation_id) DO UPDATE
SET
    attempt_id = EXCLUDED.attempt_id,
    display_name_snapshot = EXCLUDED.display_name_snapshot,
    score = EXCLUDED.score,
    total_duration_ms = EXCLUDED.total_duration_ms,
    achieved_at = EXCLUDED.achieved_at,
    updated_at = NOW()
WHERE EXCLUDED.score > leaderboard_entries.score
   OR (EXCLUDED.score = leaderboard_entries.score AND EXCLUDED.total_duration_ms < leaderboard_entries.total_duration_ms);

-- name: SyncLeaderboardDisplayName :exec
UPDATE leaderboard_entries
SET display_name_snapshot = $2, updated_at = NOW()
WHERE installation_id = $1;

-- name: GetDailyLeaderboard :many
SELECT
    RANK() OVER (ORDER BY le.score DESC)::int AS rank,
    le.installation_id,
    COALESCE(NULLIF(btrim(i.display_name), ''), le.display_name_snapshot) AS display_name,
    le.attempt_id,
    le.score,
    le.total_duration_ms,
    le.achieved_at
FROM leaderboard_entries le
INNER JOIN daily_challenges dc ON dc.id = le.daily_challenge_id
INNER JOIN installations i ON i.id = le.installation_id
WHERE dc.challenge_date = $1 AND le.is_hidden = FALSE
ORDER BY le.score DESC, le.total_duration_ms ASC, le.achieved_at ASC
LIMIT $2 OFFSET $3;

-- name: CountDailyLeaderboardEntries :one
SELECT COUNT(*)::int AS total_players
FROM leaderboard_entries le
INNER JOIN daily_challenges dc ON dc.id = le.daily_challenge_id
WHERE dc.challenge_date = $1 AND le.is_hidden = FALSE;

-- name: GetInstallationDailyRank :one
WITH ranked AS (
    SELECT
        RANK() OVER (ORDER BY le.score DESC)::int AS rank,
        le.installation_id,
        COALESCE(NULLIF(btrim(i.display_name), ''), le.display_name_snapshot) AS display_name,
        le.attempt_id,
        le.score,
        le.total_duration_ms,
        le.achieved_at
    FROM leaderboard_entries le
    INNER JOIN daily_challenges dc ON dc.id = le.daily_challenge_id
    INNER JOIN installations i ON i.id = le.installation_id
    WHERE dc.challenge_date = $1 AND le.is_hidden = FALSE
)
SELECT rank, installation_id, display_name, attempt_id, score, total_duration_ms, achieved_at
FROM ranked
WHERE installation_id = $2;
