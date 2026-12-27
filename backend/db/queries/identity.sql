-- name: UpsertPlayerByInstallationID :one
INSERT INTO players (installation_id, platform, last_seen_at)
VALUES ($1, $2, NOW())
ON CONFLICT (installation_id) DO UPDATE
SET
    platform = EXCLUDED.platform,
    last_seen_at = NOW(),
    updated_at = NOW()
RETURNING id, installation_id, display_name, platform, created_at, updated_at, last_seen_at;

-- name: GetPlayerByInstallationID :one
SELECT id, installation_id, display_name, platform, created_at, updated_at, last_seen_at
FROM players
WHERE installation_id = $1;

-- name: GetPlayerByID :one
SELECT id, installation_id, display_name, platform, created_at, updated_at, last_seen_at
FROM players
WHERE id = $1;

-- name: UpdatePlayerDisplayName :one
UPDATE players
SET
    display_name = $2,
    updated_at = NOW(),
    last_seen_at = NOW()
WHERE installation_id = $1
RETURNING id, installation_id, display_name, platform, created_at, updated_at, last_seen_at;
