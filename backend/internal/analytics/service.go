package analytics

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"
)

var (
	ErrInvalidEventName = errors.New("event_name is required and must be a recognized analytics event")
	ErrBatchTooLarge    = errors.New("analytics batch cannot exceed 100 events")
)

const MaxBatchSize = 100

// AllowedEventTypes enumerates the 13 first-party Daily Mind analytics events.
var AllowedEventTypes = map[string]bool{
	"installation_registered":   true,
	"app_opened":                true,
	"challenge_started":         true,
	"game_started":              true,
	"game_completed":            true,
	"attempt_completed":         true,
	"challenge_completed":       true,
	"leaderboard_viewed":        true,
	"share_initiated":           true,
	"shared_link_opened":        true,
	"public_landing_visit":      true, // backward-compatible alias for shared_link_opened
	"offline_attempt_completed": true,
	"sync_completed":            true,
	"sync_failed":               true,
}

type EventInput struct {
	EventID          string
	InstallationID   *uuid.UUID
	DailyChallengeID *uuid.UUID
	GameID           *uuid.UUID
	EventName        string
	Properties       json.RawMessage
	Platform         string
	AppVersion       string
	OccurredAt       time.Time
}

type BatchResult struct {
	Accepted    int `json:"accepted"`
	Deduplicated int `json:"deduplicated"`
	Rejected    int `json:"rejected"`
}

type Service struct {
	pool *pgxpool.Pool
}

func NewService(pool *pgxpool.Pool) *Service {
	return &Service{pool: pool}
}

func (s *Service) RecordBatch(ctx context.Context, events []EventInput) (BatchResult, error) {
	if len(events) > MaxBatchSize {
		return BatchResult{}, ErrBatchTooLarge
	}
	res := BatchResult{}
	for _, ev := range events {
		inserted, err := s.insertOne(ctx, ev)
		if err != nil {
			res.Rejected++
			continue
		}
		if inserted {
			res.Accepted++
		} else {
			res.Deduplicated++
		}
	}
	return res, nil
}

func (s *Service) Record(ctx context.Context, input EventInput) (uuid.UUID, error) {
	if input.EventID == "" {
		input.EventID = uuid.NewString()
	}
	_, err := s.insertOne(ctx, input)
	if err != nil {
		return uuid.Nil, err
	}
	id, err := uuid.Parse(input.EventID)
	if err != nil {
		return uuid.New(), nil
	}
	return id, nil
}

func (s *Service) insertOne(ctx context.Context, input EventInput) (bool, error) {
	name := strings.ToLower(strings.TrimSpace(input.EventName))
	if name == "public_landing_visit" {
		name = "shared_link_opened"
	}
	if !AllowedEventTypes[name] {
		return false, ErrInvalidEventName
	}

	eventID := strings.TrimSpace(input.EventID)
	if eventID == "" {
		eventID = uuid.NewString()
	}

	props := []byte(`{}`)
	if len(input.Properties) > 0 && json.Valid(input.Properties) {
		props = input.Properties
	}

	platform := strings.ToLower(strings.TrimSpace(input.Platform))
	if platform == "" {
		platform = "unknown"
	}

	occurredAt := input.OccurredAt
	if occurredAt.IsZero() {
		occurredAt = time.Now().UTC()
	}

	const q = `
		INSERT INTO analytics_events (
			event_id, installation_id, daily_challenge_id, game_id,
			event_name, properties, platform, app_version, occurred_at, received_at
		)
		VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, NOW())
		ON CONFLICT (event_id) WHERE event_id IS NOT NULL DO NOTHING
	`
	tag, err := s.pool.Exec(ctx, q,
		eventID,
		input.InstallationID,
		input.DailyChallengeID,
		input.GameID,
		name,
		props,
		platform,
		strings.TrimSpace(input.AppVersion),
		occurredAt.UTC(),
	)
	if err != nil {
		return false, fmt.Errorf("insert analytics event: %w", err)
	}
	return tag.RowsAffected() > 0, nil
}
