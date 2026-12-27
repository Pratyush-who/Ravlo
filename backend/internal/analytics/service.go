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

type EventInput struct {
	InstallationID *uuid.UUID
	EventName      string
	Properties     json.RawMessage
	Platform       string
	AppVersion     string
	OccurredAt     time.Time
}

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

	var instID pgtype.UUID
	if input.InstallationID != nil {
		instID = pgtype.UUID{Bytes: *input.InstallationID, Valid: true}
	}

	row, err := s.q.InsertAnalyticsEvent(ctx, sqlcgen.InsertAnalyticsEventParams{
		InstallationID: instID,
		EventName:      name,
		Properties:     props,
		Platform:       platform,
		AppVersion:     strings.TrimSpace(input.AppVersion),
		OccurredAt:     occurredAt.UTC(),
	})
	if err != nil {
		return uuid.Nil, fmt.Errorf("insert analytics event: %w", err)
	}

	return row.ID, nil
}
