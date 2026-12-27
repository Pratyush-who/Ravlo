-- name: AcquireAttemptLock :exec
SELECT pg_advisory_xact_lock(hashtextextended($1::text || ':' || $2::text, 0));

-- name: GetAttemptByID :one
SELECT id, daily_challenge_id, installation_id, attempt_number, idempotency_key, status, total_score, client_reported_score, total_duration_ms, validation_status, validation_flags, started_at, submitted_at, completed_at, created_at, updated_at
FROM attempts
WHERE id = $1;

-- name: GetAttemptByIdempotencyKey :one
SELECT id, daily_challenge_id, installation_id, attempt_number, idempotency_key, status, total_score, client_reported_score, total_duration_ms, validation_status, validation_flags, started_at, submitted_at, completed_at, created_at, updated_at
FROM attempts
WHERE installation_id = $1 AND idempotency_key = $2;

-- name: CountAttemptsForChallenge :one
SELECT COUNT(*)::int AS attempt_count
FROM attempts
WHERE daily_challenge_id = $1 AND installation_id = $2;

-- name: CountCompletedAttemptsForChallenge :one
SELECT COUNT(*)::int AS completed_count
FROM attempts
WHERE daily_challenge_id = $1 AND installation_id = $2 AND status IN ('completed', 'flagged');

-- name: CreateAttempt :one
INSERT INTO attempts (id, daily_challenge_id, installation_id, attempt_number, idempotency_key, status, validation_status, started_at)
VALUES ($1, $2, $3, $4, $5, 'started', 'pending', $6)
RETURNING id, daily_challenge_id, installation_id, attempt_number, idempotency_key, status, total_score, client_reported_score, total_duration_ms, validation_status, validation_flags, started_at, submitted_at, completed_at, created_at, updated_at;

-- name: FinalizeAttempt :one
UPDATE attempts
SET
    status = $2,
    total_score = $3,
    client_reported_score = $4,
    total_duration_ms = $5,
    validation_status = $6,
    validation_flags = $7,
    submitted_at = NOW(),
    completed_at = NOW(),
    updated_at = NOW()
WHERE id = $1
RETURNING id, daily_challenge_id, installation_id, attempt_number, idempotency_key, status, total_score, client_reported_score, total_duration_ms, validation_status, validation_flags, started_at, submitted_at, completed_at, created_at, updated_at;

-- name: InsertGameResult :one
INSERT INTO game_results (
    attempt_id, daily_challenge_id, game_id, position,
    score, computed_score, client_score, duration_ms,
    is_valid, validation_flags, evidence
)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11)
ON CONFLICT (attempt_id, game_id) DO NOTHING
RETURNING id, attempt_id, daily_challenge_id, game_id, position, score, computed_score, client_score, duration_ms, is_valid, validation_flags, evidence, created_at;

-- name: ListGameResultsForAttempt :many
SELECT
    gr.id,
    gr.attempt_id,
    gr.daily_challenge_id,
    gr.game_id,
    gr.position,
    gr.score,
    gr.computed_score,
    gr.client_score,
    gr.duration_ms,
    gr.is_valid,
    gr.validation_flags,
    gr.evidence,
    gr.created_at,
    g.slug AS game_slug,
    g.name AS game_name
FROM game_results gr
INNER JOIN games g ON g.id = gr.game_id
WHERE gr.attempt_id = $1
ORDER BY gr.position ASC;

-- name: ListAttemptHistory :many
SELECT
    a.id,
    a.daily_challenge_id,
    dc.challenge_date,
    a.installation_id,
    a.attempt_number,
    a.idempotency_key,
    a.status,
    a.total_score,
    a.client_reported_score,
    a.total_duration_ms,
    a.validation_status,
    a.validation_flags,
    a.started_at,
    a.submitted_at,
    a.completed_at,
    a.created_at,
    a.updated_at
FROM attempts a
INNER JOIN daily_challenges dc ON dc.id = a.daily_challenge_id
WHERE a.installation_id = $1
ORDER BY dc.challenge_date DESC, a.attempt_number DESC
LIMIT $2 OFFSET $3;

-- name: ListAttemptsForInstallationDate :many
SELECT
    a.id,
    a.daily_challenge_id,
    dc.challenge_date,
    a.installation_id,
    a.attempt_number,
    a.idempotency_key,
    a.status,
    a.total_score,
    a.client_reported_score,
    a.total_duration_ms,
    a.validation_status,
    a.validation_flags,
    a.started_at,
    a.submitted_at,
    a.completed_at,
    a.created_at,
    a.updated_at
FROM attempts a
INNER JOIN daily_challenges dc ON dc.id = a.daily_challenge_id
WHERE a.installation_id = $1 AND dc.challenge_date = $2
ORDER BY a.attempt_number ASC;
