-- name: GetPlatformSummary :one
SELECT
    (SELECT COUNT(*)::bigint FROM installations) AS total_installations,
    (SELECT COUNT(*)::bigint FROM games) AS total_games,
    (SELECT COUNT(*)::bigint FROM daily_challenges) AS total_daily_challenges,
    (SELECT COUNT(*)::bigint FROM attempts WHERE status = 'completed' AND validation_status = 'accepted') AS total_accepted_attempts,
    (SELECT COUNT(*)::bigint FROM attempts WHERE status = 'flagged' OR validation_status = 'flagged') AS total_flagged_attempts;

-- name: ListAdminSettings :many
SELECT key, value, description, updated_at
FROM admin_settings
ORDER BY key ASC;
