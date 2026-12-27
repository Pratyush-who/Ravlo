-- +goose Up
-- +goose StatementBegin
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Anonymous installation identities (no email, password, OTP, or social login)
CREATE TABLE players (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    installation_id TEXT NOT NULL UNIQUE,
    display_name TEXT,
    platform TEXT NOT NULL DEFAULT 'unknown' CHECK (platform IN ('android', 'ios', 'web', 'unknown')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_players_last_seen_at ON players (last_seen_at DESC);

-- Catalog of the 10 Daily Mind mini-games (5 are selected each day, 20 points each)
CREATE TABLE mini_games (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    category TEXT NOT NULL CHECK (category IN ('perception', 'memory', 'logic', 'reaction', 'spatial')),
    description TEXT NOT NULL,
    max_score SMALLINT NOT NULL DEFAULT 20 CHECK (max_score = 20),
    is_implemented BOOLEAN NOT NULL DEFAULT FALSE,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    sort_order SMALLINT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Daily challenge definition (one row per UTC date)
CREATE TABLE daily_challenges (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    challenge_date DATE NOT NULL UNIQUE,
    total_max_score SMALLINT NOT NULL DEFAULT 100 CHECK (total_max_score = 100),
    max_attempts SMALLINT NOT NULL DEFAULT 3 CHECK (max_attempts = 3),
    selection_seed TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- The 5 mini-games assigned to a given day
CREATE TABLE daily_challenge_games (
    challenge_id UUID NOT NULL REFERENCES daily_challenges(id) ON DELETE CASCADE,
    game_id TEXT NOT NULL REFERENCES mini_games(id),
    slot_order SMALLINT NOT NULL CHECK (slot_order BETWEEN 1 AND 5),
    config_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    PRIMARY KEY (challenge_id, game_id),
    UNIQUE (challenge_id, slot_order)
);

-- Player daily attempts (maximum 3 per player per daily challenge)
CREATE TABLE game_attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    challenge_id UUID NOT NULL REFERENCES daily_challenges(id) ON DELETE CASCADE,
    player_id UUID NOT NULL REFERENCES players(id) ON DELETE CASCADE,
    attempt_number SMALLINT NOT NULL CHECK (attempt_number BETWEEN 1 AND 3),
    status TEXT NOT NULL DEFAULT 'in_progress' CHECK (status IN ('in_progress', 'completed', 'abandoned', 'invalid')),
    total_score SMALLINT NOT NULL DEFAULT 0 CHECK (total_score BETWEEN 0 AND 100),
    total_duration_ms INTEGER NOT NULL DEFAULT 0 CHECK (total_duration_ms >= 0),
    is_valid BOOLEAN NOT NULL DEFAULT TRUE,
    started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,
    UNIQUE (challenge_id, player_id, attempt_number)
);

CREATE INDEX idx_game_attempts_leaderboard
    ON game_attempts (challenge_id, player_id, total_score DESC, total_duration_ms ASC, completed_at ASC)
    WHERE status = 'completed' AND is_valid = TRUE;

-- Individual mini-game result within an attempt (0..20 points each)
CREATE TABLE game_results (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    attempt_id UUID NOT NULL REFERENCES game_attempts(id) ON DELETE CASCADE,
    game_id TEXT NOT NULL REFERENCES mini_games(id),
    score SMALLINT NOT NULL CHECK (score BETWEEN 0 AND 20),
    duration_ms INTEGER NOT NULL DEFAULT 0 CHECK (duration_ms >= 0),
    is_valid BOOLEAN NOT NULL DEFAULT TRUE,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (attempt_id, game_id)
);

-- Product and gameplay analytics events
CREATE TABLE analytics_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    player_id UUID REFERENCES players(id) ON DELETE SET NULL,
    event_name TEXT NOT NULL,
    event_properties JSONB NOT NULL DEFAULT '{}'::jsonb,
    platform TEXT NOT NULL DEFAULT 'unknown',
    app_version TEXT NOT NULL DEFAULT '',
    occurred_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_analytics_events_name_time ON analytics_events (event_name, occurred_at DESC);

-- Seed the 10 mini-games catalog
INSERT INTO mini_games (id, name, category, description, max_score, is_implemented, is_active, sort_order) VALUES
    ('hue-match',       'Hue Match',       'perception', 'Spot the subtle color tint shift before the timer fades.',         20, FALSE, TRUE, 1),
    ('pattern-echo',    'Pattern Echo',    'memory',     'Memorize a flashing visual grid and replay the exact sequence.',   20, FALSE, TRUE, 2),
    ('shape-rotate',    'Shape Rotate',    'spatial',    'Identify the correctly rotated silhouette among distractors.',     20, FALSE, TRUE, 3),
    ('pulse-tap',       'Pulse Tap',       'reaction',   'React only when the target signal appears while ignoring decoys.', 20, FALSE, TRUE, 4),
    ('number-drift',    'Number Drift',    'logic',      'Track moving values and pick the matching sequence total.',        20, FALSE, TRUE, 5),
    ('odd-glyph',       'Odd Glyph',       'perception', 'Scan a dense matrix of symbols and tap the single anomaly.',       20, FALSE, TRUE, 6),
    ('mirror-path',     'Mirror Path',     'spatial',    'Trace the reflected path across a divided grid under pressure.',   20, FALSE, TRUE, 7),
    ('stroop-shift',    'Stroop Shift',    'reaction',   'Match ink color or word meaning based on the active rule cue.',    20, FALSE, TRUE, 8),
    ('memory-pairs',    'Memory Pairs',    'memory',     'Recall hidden symbol locations with minimal flips.',               20, FALSE, TRUE, 9),
    ('rule-breaker',    'Rule Breaker',    'logic',      'Deduce the hidden sorting rule from a short stream of cards.',     20, FALSE, TRUE, 10)
ON CONFLICT (id) DO NOTHING;
-- +goose StatementEnd

-- +goose Down
-- +goose StatementBegin
DROP TABLE IF EXISTS analytics_events;
DROP TABLE IF EXISTS game_results;
DROP TABLE IF EXISTS game_attempts;
DROP TABLE IF EXISTS daily_challenge_games;
DROP TABLE IF EXISTS daily_challenges;
DROP TABLE IF EXISTS mini_games;
DROP TABLE IF EXISTS players;
-- +goose StatementEnd
