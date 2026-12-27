package analytics

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgtype"
)

var ErrInvalidEventName = errors.New("event_name is required and must be <= 100 characters")

// EventInput represents a client-submitted analytics event.
type EventInput struct {
	PlayerID   *uuid.UUID
	EventName  string
	Properties json.RawMessage
	Platform   string
	AppVersion string
	OccurredAt time.Time
}

// Service persists product and gameplay analytics events.
type Service struct {
	q *sqlcgen.Queries
}

func NewService(q *sqlcgen.Queries) *Service {
	return &Service{q: q}
}

func (s *Service) Record(ctx context.Context, input EventInput) (uuid.UUID, error) {
	name := strings.TrimSpace(input.EventName)
	if name == "" || len(name) > 100 {
		return uuid.Nil, ErrInvalidEventName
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

	var playerID pgtype.UUID
	if input.PlayerID != nil {
		playerID = pgtype.UUID{Bytes: *input.PlayerID, Valid: true}
	}

	row, err := s.q.InsertAnalyticsEvent(ctx, sqlcgen.InsertAnalyticsEventParams{
		PlayerID:        playerID,
		EventName:       name,
		EventProperties: props,
		Platform:        platform,
		AppVersion:      strings.TrimSpace(input.AppVersion),
		OccurredAt:      occurredAt,
	})
	if err != nil {
		return uuid.Nil, fmt.Errorf("insert analytics event: %w", err)
	}

	return row.ID, nil
}
