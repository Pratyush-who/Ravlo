-- name: CreateInstallation :one
INSERT INTO installations (token_hash, display_name, platform, app_version, last_seen_at)
VALUES ($1, $2, $3, $4, NOW())
RETURNING id, token_hash, display_name, platform, app_version, created_at, updated_at, last_seen_at;

-- name: GetInstallationByTokenHash :one
SELECT id, token_hash, display_name, platform, app_version, created_at, updated_at, last_seen_at
FROM installations
WHERE token_hash = $1;

-- name: GetInstallationByID :one
SELECT id, token_hash, display_name, platform, app_version, created_at, updated_at, last_seen_at
FROM installations
WHERE id = $1;

-- name: TouchInstallation :exec
UPDATE installations
SET last_seen_at = NOW(), updated_at = NOW()
WHERE id = $1;

-- name: UpdateInstallationDisplayName :one
UPDATE installations
SET
    display_name = $2,
    updated_at = NOW(),
    last_seen_at = NOW()
WHERE id = $1
RETURNING id, token_hash, display_name, platform, app_version, created_at, updated_at, last_seen_at;
