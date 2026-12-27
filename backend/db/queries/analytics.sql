-- name: InsertAnalyticsEvent :one
INSERT INTO analytics_events (player_id, event_name, event_properties, platform, app_version, occurred_at)
VALUES ($1, $2, $3, $4, $5, $6)
RETURNING id, player_id, event_name, event_properties, platform, app_version, occurred_at;
