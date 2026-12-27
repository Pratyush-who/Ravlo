-- name: InsertAnalyticsEvent :one
INSERT INTO analytics_events (installation_id, event_name, properties, platform, app_version, occurred_at)
VALUES ($1, $2, $3, $4, $5, $6)
RETURNING id, installation_id, event_name, properties, platform, app_version, occurred_at, created_at;
