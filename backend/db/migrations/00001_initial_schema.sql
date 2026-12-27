-- +goose Up
-- +goose StatementBegin
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 1. Anonymous device/browser installations (no user accounts or login)
CREATE TABLE installations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    token_hash TEXT NOT NULL UNIQUE,
    display_name TEXT CHECK (display_name IS NULL OR (char_length(btrim(display_name)) BETWEEN 1 AND 40)),
    platform TEXT NOT NULL DEFAULT 'unknown' CHECK (platform IN ('android', 'ios', 'web', 'unknown')),
    app_version TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_installations_last_seen_at ON installations (last_seen_at DESC);

-- 2. Catalog of the 10 Daily Mind mini-games
CREATE TABLE games (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug TEXT NOT NULL UNIQUE,
    name TEXT NOT NULL UNIQUE,
    category TEXT NOT NULL CHECK (category IN ('precision', 'reaction', 'memory', 'perception', 'spatial', 'rhythm')),
    description TEXT NOT NULL,
    max_score SMALLINT NOT NULL DEFAULT 20 CHECK (max_score = 20),
    config_version INTEGER NOT NULL DEFAULT 1 CHECK (config_version >= 1),
    default_config JSONB NOT NULL DEFAULT '{}'::jsonb,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    sort_order SMALLINT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- 3. Daily challenges (UTC date boundary, 5 games, 100 max points, 3 attempts)
CREATE TABLE daily_challenges (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    challenge_date DATE NOT NULL UNIQUE,
    status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'published', 'locked')),
    config_version INTEGER NOT NULL DEFAULT 1 CHECK (config_version >= 1),
    challenge_seed TEXT NOT NULL,
    total_max_score SMALLINT NOT NULL DEFAULT 100 CHECK (total_max_score = 100),
    max_attempts SMALLINT NOT NULL DEFAULT 3 CHECK (max_attempts = 3),
    published_at TIMESTAMPTZ,
    locked_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_daily_challenges_status_date ON daily_challenges (status, challenge_date ASC);

-- 4. Exactly 5 distinct games per daily challenge with fixed order and deterministic seed
CREATE TABLE daily_challenge_games (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    daily_challenge_id UUID NOT NULL REFERENCES daily_challenges(id) ON DELETE CASCADE,
    game_id UUID NOT NULL REFERENCES games(id) ON DELETE RESTRICT,
    position SMALLINT NOT NULL CHECK (position BETWEEN 1 AND 5),
    game_seed TEXT NOT NULL,
    config_version INTEGER NOT NULL DEFAULT 1 CHECK (config_version >= 1),
    config JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (daily_challenge_id, game_id),
    UNIQUE (daily_challenge_id, position)
);

CREATE INDEX idx_daily_challenge_games_challenge ON daily_challenge_games (daily_challenge_id, position ASC);

-- 5. Player attempts (max 3 per installation per daily challenge; supports offline preallocated UUID)
CREATE TABLE attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    daily_challenge_id UUID NOT NULL REFERENCES daily_challenges(id) ON DELETE CASCADE,
    installation_id UUID NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
    attempt_number SMALLINT NOT NULL CHECK (attempt_number BETWEEN 1 AND 3),
    idempotency_key TEXT NOT NULL CHECK (char_length(btrim(idempotency_key)) BETWEEN 1 AND 128),
    status TEXT NOT NULL DEFAULT 'started' CHECK (status IN ('started', 'completed', 'flagged', 'rejected')),
    total_score SMALLINT NOT NULL DEFAULT 0 CHECK (total_score BETWEEN 0 AND 100),
    client_reported_score SMALLINT CHECK (client_reported_score IS NULL OR client_reported_score BETWEEN 0 AND 100),
    total_duration_ms INTEGER NOT NULL DEFAULT 0 CHECK (total_duration_ms >= 0),
    validation_status TEXT NOT NULL DEFAULT 'pending' CHECK (validation_status IN ('pending', 'accepted', 'flagged', 'rejected')),
    validation_flags JSONB NOT NULL DEFAULT '[]'::jsonb,
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    submitted_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (daily_challenge_id, installation_id, attempt_number),
    UNIQUE (installation_id, idempotency_key)
);

CREATE INDEX idx_attempts_installation_date ON attempts (installation_id, created_at DESC);
CREATE INDEX idx_attempts_challenge_installation ON attempts (daily_challenge_id, installation_id, attempt_number ASC);
CREATE INDEX idx_attempts_validation ON attempts (daily_challenge_id, validation_status, total_score DESC);

-- 6. Individual game results (5 per completed attempt, 0..20 points each, compact JSONB evidence)
CREATE TABLE game_results (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    attempt_id UUID NOT NULL REFERENCES attempts(id) ON DELETE CASCADE,
    daily_challenge_id UUID NOT NULL REFERENCES daily_challenges(id) ON DELETE CASCADE,
    game_id UUID NOT NULL REFERENCES games(id) ON DELETE RESTRICT,
    position SMALLINT NOT NULL CHECK (position BETWEEN 1 AND 5),
    score SMALLINT NOT NULL CHECK (score BETWEEN 0 AND 20),
    computed_score SMALLINT NOT NULL CHECK (computed_score BETWEEN 0 AND 20),
    client_score SMALLINT CHECK (client_score IS NULL OR client_score BETWEEN 0 AND 20),
    duration_ms INTEGER NOT NULL DEFAULT 0 CHECK (duration_ms >= 0),
    is_valid BOOLEAN NOT NULL DEFAULT TRUE,
    validation_flags JSONB NOT NULL DEFAULT '[]'::jsonb,
    evidence JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (attempt_id, game_id),
    UNIQUE (attempt_id, position)
);

CREATE INDEX idx_game_results_attempt ON game_results (attempt_id, position ASC);

-- 7. Daily leaderboard storing the single highest accepted completed attempt per installation
CREATE TABLE leaderboard_entries (
    daily_challenge_id UUID NOT NULL REFERENCES daily_challenges(id) ON DELETE CASCADE,
    installation_id UUID NOT NULL REFERENCES installations(id) ON DELETE CASCADE,
    attempt_id UUID NOT NULL UNIQUE REFERENCES attempts(id) ON DELETE CASCADE,
    display_name_snapshot TEXT,
    score SMALLINT NOT NULL CHECK (score BETWEEN 0 AND 100),
    total_duration_ms INTEGER NOT NULL DEFAULT 0 CHECK (total_duration_ms >= 0),
    achieved_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (daily_challenge_id, installation_id)
);

CREATE INDEX idx_leaderboard_ranking
    ON leaderboard_entries (daily_challenge_id, score DESC, total_duration_ms ASC, achieved_at ASC);

-- 8. Product & gameplay analytics events
CREATE TABLE analytics_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    installation_id UUID REFERENCES installations(id) ON DELETE SET NULL,
    event_name TEXT NOT NULL CHECK (char_length(btrim(event_name)) BETWEEN 1 AND 100),
    properties JSONB NOT NULL DEFAULT '{}'::jsonb,
    platform TEXT NOT NULL DEFAULT 'unknown',
    app_version TEXT NOT NULL DEFAULT '',
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_analytics_events_name_time ON analytics_events (event_name, occurred_at DESC);
CREATE INDEX idx_analytics_events_installation ON analytics_events (installation_id, occurred_at DESC);

-- 9. Operational runtime settings
CREATE TABLE admin_settings (
    key TEXT PRIMARY KEY,
    value JSONB NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Seed the 10 Daily Mind game definitions
INSERT INTO games (slug, name, category, description, max_score, config_version, default_config, is_active, sort_order) VALUES
    ('perfect-circle',  'Perfect Circle',  'precision',  'Draw the most accurate freehand circle around the center guide.',            20, 1, '{"min_duration_ms": 800,  "max_duration_ms": 30000, "target_roundness": 1.0}'::jsonb,          TRUE, 1),
    ('reflex-tap',      'Reflex Tap',      'reaction',   'Tap immediately when the target cue flips while avoiding false starts.',     20, 1, '{"rounds": 5, "min_duration_ms": 600,  "target_ms": 220}'::jsonb,                              TRUE, 2),
    ('blind-draw',      'Blind Draw',      'memory',     'Memorize a geometric path, then redraw it once the guide disappears.',       20, 1, '{"preview_ms": 2000, "min_duration_ms": 1000, "vertices": 5}'::jsonb,                          TRUE, 3),
    ('count',           'Count',           'perception', 'Estimate the exact number of flashed items before they vanish.',             20, 1, '{"rounds": 5, "min_duration_ms": 1000, "min_items": 8, "max_items": 28}'::jsonb,               TRUE, 4),
    ('track',           'Track',           'perception', 'Keep your eyes on moving targets across collisions and pick them all.',      20, 1, '{"targets": 3, "decoys": 6, "min_duration_ms": 2500}'::jsonb,                                  TRUE, 5),
    ('angle',           'Angle',           'spatial',    'Estimate or align the angle between two intersecting vectors accurately.',   20, 1, '{"rounds": 5, "min_duration_ms": 1000, "max_error_deg": 25}'::jsonb,                           TRUE, 6),
    ('tempo',           'Tempo',           'rhythm',     'Match the target beat cadence after the metronome fades out.',               20, 1, '{"bpm_min": 72, "bpm_max": 132, "taps": 8, "min_duration_ms": 2000}'::jsonb,                   TRUE, 7),
    ('split',           'Split',           'precision',  'Divide shapes or bars into exact equal proportions on the first cut.',       20, 1, '{"rounds": 5, "min_duration_ms": 1000, "target_ratio": 0.5}'::jsonb,                           TRUE, 8),
    ('color-sequence',  'Color Sequence',  'memory',     'Watch a timed color sequence and replay it in the exact order.',             20, 1, '{"start_length": 4, "max_length": 9, "min_duration_ms": 1500}'::jsonb,                         TRUE, 9),
    ('mental-rotation', 'Mental Rotation', 'spatial',    'Select the rotated silhouette that matches the reference figure.',           20, 1, '{"rounds": 5, "min_duration_ms": 1500, "angles": [90, 180, 270]}'::jsonb,                      TRUE, 10)
ON CONFLICT (slug) DO NOTHING;

-- Seed default operational settings
INSERT INTO admin_settings (key, value, description) VALUES
    ('daily_game_count',   '5'::jsonb,  'Number of distinct games selected for each UTC daily challenge'),
    ('points_per_game',    '20'::jsonb, 'Maximum points awarded per mini-game'),
    ('max_attempts_daily', '3'::jsonb,  'Maximum complete attempts allowed per installation per UTC day'),
    ('upcoming_days_max',  '7'::jsonb,  'Maximum number of upcoming challenge days returned publicly')
ON CONFLICT (key) DO NOTHING;
-- +goose StatementEnd

-- +goose Down
-- +goose StatementBegin
DROP TABLE IF EXISTS admin_settings;
DROP TABLE IF EXISTS analytics_events;
DROP TABLE IF EXISTS leaderboard_entries;
DROP TABLE IF EXISTS game_results;
DROP TABLE IF EXISTS attempts;
DROP TABLE IF EXISTS daily_challenge_games;
DROP TABLE IF EXISTS daily_challenges;
DROP TABLE IF EXISTS games;
DROP TABLE IF EXISTS installations;
-- +goose StatementEnd
