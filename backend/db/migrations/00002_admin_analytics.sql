-- +goose Up
-- +goose StatementBegin
-- Deduplication & richer foreign-key context on analytics_events
ALTER TABLE analytics_events
    ADD COLUMN IF NOT EXISTS event_id TEXT,
    ADD COLUMN IF NOT EXISTS daily_challenge_id UUID REFERENCES daily_challenges(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS game_id UUID REFERENCES games(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS received_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE UNIQUE INDEX IF NOT EXISTS idx_analytics_events_event_id
    ON analytics_events (event_id)
    WHERE event_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_analytics_events_type_occurred
    ON analytics_events (event_name, occurred_at DESC);

-- Moderation support on public leaderboard_entries
ALTER TABLE leaderboard_entries
    ADD COLUMN IF NOT EXISTS is_hidden BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS hidden_reason TEXT;

CREATE INDEX IF NOT EXISTS idx_leaderboard_visible_ranking
    ON leaderboard_entries (daily_challenge_id, score DESC, total_duration_ms ASC, achieved_at ASC)
    WHERE is_hidden = FALSE;

-- Pre-aggregated daily metrics table for fast dashboard queries
CREATE TABLE IF NOT EXISTS daily_metric_aggregates (
    metric_date DATE PRIMARY KEY,
    active_installations INTEGER NOT NULL DEFAULT 0,
    challenges_started INTEGER NOT NULL DEFAULT 0,
    challenges_completed INTEGER NOT NULL DEFAULT 0,
    attempts_started INTEGER NOT NULL DEFAULT 0,
    attempts_completed INTEGER NOT NULL DEFAULT 0,
    games_played INTEGER NOT NULL DEFAULT 0,
    avg_score NUMERIC(5,2) NOT NULL DEFAULT 0,
    shares_initiated INTEGER NOT NULL DEFAULT 0,
    offline_submissions INTEGER NOT NULL DEFAULT 0,
    sync_failures INTEGER NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Private server-side admin dashboard sessions (never exposed to players)
CREATE TABLE IF NOT EXISTS admin_sessions (
    token_hash TEXT PRIMARY KEY,
    actor TEXT NOT NULL DEFAULT 'admin',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_admin_sessions_expires
    ON admin_sessions (expires_at);

-- Immutable audit trail for administrative actions
CREATE TABLE IF NOT EXISTS admin_audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    actor TEXT NOT NULL,
    action TEXT NOT NULL,
    target_type TEXT NOT NULL,
    target_id TEXT NOT NULL,
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_admin_audit_logs_created
    ON admin_audit_logs (created_at DESC);
-- +goose StatementEnd

-- +goose Down
-- +goose StatementBegin
DROP TABLE IF EXISTS admin_audit_logs;
DROP TABLE IF EXISTS admin_sessions;
DROP TABLE IF EXISTS daily_metric_aggregates;
DROP INDEX IF EXISTS idx_leaderboard_visible_ranking;
ALTER TABLE leaderboard_entries
    DROP COLUMN IF EXISTS hidden_reason,
    DROP COLUMN IF EXISTS is_hidden;
DROP INDEX IF EXISTS idx_analytics_events_type_occurred;
DROP INDEX IF EXISTS idx_analytics_events_event_id;
ALTER TABLE analytics_events
    DROP COLUMN IF EXISTS received_at,
    DROP COLUMN IF EXISTS game_id,
    DROP COLUMN IF EXISTS daily_challenge_id,
    DROP COLUMN IF EXISTS event_id;
-- +goose StatementEnd
