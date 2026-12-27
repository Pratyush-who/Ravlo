package identity

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

var (
	ErrInvalidInstallationID = errors.New("installation_id must be between 8 and 128 characters")
	ErrInvalidPlatform       = errors.New("platform must be one of android, ios, web, or unknown")
	ErrInvalidDisplayName    = errors.New("display_name must be between 1 and 40 characters when provided")
	ErrPlayerNotFound        = errors.New("player not found")
)

// Player represents an anonymous installation identity with an optional display name.
type Player struct {
	ID             uuid.UUID `json:"id"`
	InstallationID string    `json:"installation_id"`
	DisplayName    *string   `json:"display_name"`
	Platform       string    `json:"platform"`
	CreatedAt      time.Time `json:"created_at"`
	UpdatedAt      time.Time `json:"updated_at"`
	LastSeenAt     time.Time `json:"last_seen_at"`
}

// Service manages anonymous installation identities.
type Service struct {
	q *sqlcgen.Queries
}

func NewService(q *sqlcgen.Queries) *Service {
	return &Service{q: q}
}

func (s *Service) RegisterOrTouch(ctx context.Context, installationID, platform string) (Player, error) {
	installationID = strings.TrimSpace(installationID)
	if len(installationID) < 8 || len(installationID) > 128 {
		return Player{}, ErrInvalidInstallationID
	}

	platform = strings.ToLower(strings.TrimSpace(platform))
	if platform == "" {
		platform = "unknown"
	}
	switch platform {
	case "android", "ios", "web", "unknown":
	default:
		return Player{}, ErrInvalidPlatform
	}

	row, err := s.q.UpsertPlayerByInstallationID(ctx, sqlcgen.UpsertPlayerByInstallationIDParams{
		InstallationID: installationID,
		Platform:       platform,
	})
	if err != nil {
		return Player{}, fmt.Errorf("upsert player: %w", err)
	}

	return fromSQLC(row), nil
}

func (s *Service) GetByInstallationID(ctx context.Context, installationID string) (Player, error) {
	installationID = strings.TrimSpace(installationID)
	if len(installationID) < 8 || len(installationID) > 128 {
		return Player{}, ErrInvalidInstallationID
	}

	row, err := s.q.GetPlayerByInstallationID(ctx, installationID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return Player{}, ErrPlayerNotFound
		}
		return Player{}, fmt.Errorf("get player: %w", err)
	}

	return fromSQLC(row), nil
}

func (s *Service) UpdateDisplayName(ctx context.Context, installationID string, displayName *string) (Player, error) {
	installationID = strings.TrimSpace(installationID)
	if len(installationID) < 8 || len(installationID) > 128 {
		return Player{}, ErrInvalidInstallationID
	}

	var normalized *string
	if displayName != nil {
		trimmed := strings.TrimSpace(*displayName)
		if trimmed != "" {
			length := utf8.RuneCountInString(trimmed)
			if length < 1 || length > 40 {
				return Player{}, ErrInvalidDisplayName
			}
			normalized = &trimmed
		}
	}

	row, err := s.q.UpdatePlayerDisplayName(ctx, sqlcgen.UpdatePlayerDisplayNameParams{
		InstallationID: installationID,
		DisplayName:    normalized,
	})
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return Player{}, ErrPlayerNotFound
		}
		return Player{}, fmt.Errorf("update display name: %w", err)
	}

	return fromSQLC(row), nil
}

func fromSQLC(p sqlcgen.Player) Player {
	return Player{
		ID:             p.ID,
		InstallationID: p.InstallationID,
		DisplayName:    p.DisplayName,
		Platform:       p.Platform,
		CreatedAt:      p.CreatedAt,
		UpdatedAt:      p.UpdatedAt,
		LastSeenAt:     p.LastSeenAt,
	}
}
