package identity

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"errors"
	"fmt"
	"regexp"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

var (
	ErrInvalidPlatform    = errors.New("platform must be one of android, ios, web, or unknown")
	ErrInvalidDisplayName = errors.New("display_name must be between 1 and 40 characters when provided")
	ErrInvalidToken       = errors.New("valid X-Installation-Token header is required")
	ErrNotFound           = errors.New("installation not found")
)

// Installation represents an anonymous device/browser installation.
type Installation struct {
	ID          uuid.UUID `json:"id"`
	DisplayName *string   `json:"display_name"`
	Platform    string    `json:"platform"`
	AppVersion  string    `json:"app_version"`
	CreatedAt   time.Time `json:"created_at"`
	UpdatedAt   time.Time `json:"updated_at"`
	LastSeenAt  time.Time `json:"last_seen_at"`
}

// RegistrationResult returns the newly created installation and its plaintext token once.
// Only the SHA-256 hash of the token is persisted in PostgreSQL.
type RegistrationResult struct {
	Installation      Installation `json:"installation"`
	InstallationToken string       `json:"installation_token"`
}

type Service struct {
	q *sqlcgen.Queries
}

func NewService(q *sqlcgen.Queries) *Service {
	return &Service{q: q}
}

func (s *Service) Register(ctx context.Context, platform, appVersion string, displayName *string) (RegistrationResult, error) {
	platform = strings.ToLower(strings.TrimSpace(platform))
	if platform == "" {
		platform = "unknown"
	}
	switch platform {
	case "android", "ios", "web", "unknown":
	default:
		return RegistrationResult{}, ErrInvalidPlatform
	}

	normalizedName, err := normalizeDisplayName(displayName)
	if err != nil {
		return RegistrationResult{}, err
	}

	rawToken, tokenHash, err := generateToken()
	if err != nil {
		return RegistrationResult{}, fmt.Errorf("generate installation token: %w", err)
	}

	row, err := s.q.CreateInstallation(ctx, sqlcgen.CreateInstallationParams{
		TokenHash:   tokenHash,
		DisplayName: normalizedName,
		Platform:    platform,
		AppVersion:  strings.TrimSpace(appVersion),
	})
	if err != nil {
		return RegistrationResult{}, fmt.Errorf("create installation: %w", err)
	}

	return RegistrationResult{
		Installation:      fromSQLC(row),
		InstallationToken: rawToken,
	}, nil
}

func (s *Service) ResolveByToken(ctx context.Context, rawToken string) (Installation, error) {
	rawToken = strings.TrimSpace(rawToken)
	if len(rawToken) < 20 {
		return Installation{}, ErrInvalidToken
	}

	hash := HashToken(rawToken)
	row, err := s.q.GetInstallationByTokenHash(ctx, hash)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return Installation{}, ErrNotFound
		}
		return Installation{}, fmt.Errorf("get installation by token hash: %w", err)
	}

	_ = s.q.TouchInstallation(ctx, row.ID)
	return fromSQLC(row), nil
}

func (s *Service) UpdateDisplayName(ctx context.Context, installationID uuid.UUID, displayName *string) (Installation, error) {
	normalizedName, err := normalizeDisplayName(displayName)
	if err != nil {
		return Installation{}, err
	}

	row, err := s.q.UpdateInstallationDisplayName(ctx, sqlcgen.UpdateInstallationDisplayNameParams{
		ID:          installationID,
		DisplayName: normalizedName,
	})
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return Installation{}, ErrNotFound
		}
		return Installation{}, fmt.Errorf("update display name: %w", err)
	}

	_ = s.q.SyncLeaderboardDisplayName(ctx, sqlcgen.SyncLeaderboardDisplayNameParams{
		InstallationID:      installationID,
		DisplayNameSnapshot: normalizedName,
	})

	return fromSQLC(row), nil
}

func HashToken(rawToken string) string {
	sum := sha256.Sum256([]byte(rawToken))
	return hex.EncodeToString(sum[:])
}

func generateToken() (raw string, hash string, err error) {
	buf := make([]byte, 32)
	if _, err := rand.Read(buf); err != nil {
		return "", "", err
	}
	raw = "dm_" + base64.RawURLEncoding.EncodeToString(buf)
	return raw, HashToken(raw), nil
}

var (
	allowedNamePattern = regexp.MustCompile(`^[\p{L}\p{N} _.\-]+$`)
	blockedNameTerms   = []string{
		"fuck", "shit", "bitch", "asshole", "bastard", "dick", "cunt", "nigger", "faggot", "slut", "whore",
	}
)

func normalizeDisplayName(raw *string) (*string, error) {
	if raw == nil {
		return nil, nil
	}
	trimmed := strings.TrimSpace(*raw)
	if trimmed == "" {
		return nil, nil
	}
	length := utf8.RuneCountInString(trimmed)
	if length < 1 || length > 40 {
		return nil, ErrInvalidDisplayName
	}
	if !allowedNamePattern.MatchString(trimmed) {
		return nil, errors.New("display_name may only contain letters, numbers, spaces, hyphens, underscores, and periods")
	}
	lower := strings.ToLower(trimmed)
	for _, term := range blockedNameTerms {
		if strings.Contains(lower, term) {
			return nil, errors.New("display_name contains disallowed language")
		}
	}
	return &trimmed, nil
}

func fromSQLC(i sqlcgen.Installation) Installation {
	return Installation{
		ID:          i.ID,
		DisplayName: i.DisplayName,
		Platform:    i.Platform,
		AppVersion:  i.AppVersion,
		CreatedAt:   i.CreatedAt.UTC(),
		UpdatedAt:   i.UpdatedAt.UTC(),
		LastSeenAt:  i.LastSeenAt.UTC(),
	}
}
