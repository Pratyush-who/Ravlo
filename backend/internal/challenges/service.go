package challenges

import (
	"context"
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"math/rand"
	"time"

	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/pgxpool"
)

const (
	DailyGameCount       = 5
	PointsPerGame        = 20
	TotalMaxScore        = 100
	MaxAttemptsPerDay    = 3
	DefaultConfigVersion = 1
	MaxUpcomingDays      = 14
)

var (
	ErrInsufficientGames = errors.New("not enough active games to generate a daily challenge")
	ErrChallengeNotFound = errors.New("daily challenge not found")
	ErrChallengeLocked   = errors.New("daily challenge is locked and immutable")
)

type Game struct {
	ID            uuid.UUID       `json:"id"`
	Slug          string          `json:"slug"`
	Name          string          `json:"name"`
	Category      string          `json:"category"`
	Description   string          `json:"description"`
	MaxScore      int16           `json:"max_score"`
	ConfigVersion int32           `json:"config_version"`
	DefaultConfig json.RawMessage `json:"default_config"`
	IsActive      bool            `json:"is_active"`
	SortOrder     int16           `json:"sort_order"`
}

type ChallengeGame struct {
	ID            uuid.UUID       `json:"id"`
	GameID        uuid.UUID       `json:"game_id"`
	Slug          string          `json:"slug"`
	Name          string          `json:"name"`
	Category      string          `json:"category"`
	Description   string          `json:"description"`
	Position      int16           `json:"position"`
	MaxScore      int16           `json:"max_score"`
	GameSeed      string          `json:"game_seed"`
	ConfigVersion int32           `json:"config_version"`
	Config        json.RawMessage `json:"config"`
}

type DailyChallenge struct {
	ID            uuid.UUID       `json:"id"`
	ChallengeDate string          `json:"challenge_date"`
	Status        string          `json:"status"`
	ConfigVersion int32           `json:"config_version"`
	ChallengeSeed string          `json:"challenge_seed"`
	TotalMaxScore int16           `json:"total_max_score"`
	MaxAttempts   int16           `json:"max_attempts"`
	PublishedAt   *time.Time      `json:"published_at"`
	LockedAt      *time.Time      `json:"locked_at"`
	Games         []ChallengeGame `json:"games"`
}

type Service struct {
	pool *pgxpool.Pool
	q    *sqlcgen.Queries
}

func NewService(pool *pgxpool.Pool, q *sqlcgen.Queries) *Service {
	return &Service{pool: pool, q: q}
}

func NormalizeUTCDate(t time.Time) time.Time {
	u := t.UTC()
	return time.Date(u.Year(), u.Month(), u.Day(), 0, 0, 0, 0, time.UTC)
}

func (s *Service) ListGames(ctx context.Context) ([]Game, error) {
	rows, err := s.q.ListAllGames(ctx)
	if err != nil {
		return nil, fmt.Errorf("list games: %w", err)
	}
	out := make([]Game, 0, len(rows))
	for _, r := range rows {
		cfg := r.DefaultConfig
		if len(cfg) == 0 {
			cfg = []byte(`{}`)
		}
		out = append(out, Game{
			ID:            r.ID,
			Slug:          r.Slug,
			Name:          r.Name,
			Category:      r.Category,
			Description:   r.Description,
			MaxScore:      r.MaxScore,
			ConfigVersion: r.ConfigVersion,
			DefaultConfig: json.RawMessage(cfg),
			IsActive:      r.IsActive,
			SortOrder:     r.SortOrder,
		})
	}
	return out, nil
}

// GetOrCreatePublished returns a published/locked challenge for a UTC date,
// deterministically generating and publishing it if missing.
func (s *Service) GetOrCreatePublished(ctx context.Context, date time.Time) (DailyChallenge, error) {
	utcDate := NormalizeUTCDate(date)

	existing, err := s.q.GetDailyChallengeByDate(ctx, utcDate)
	if err == nil {
		return s.loadChallenge(ctx, existing)
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return DailyChallenge{}, fmt.Errorf("get daily challenge: %w", err)
	}

	return s.GenerateChallenge(ctx, utcDate, true)
}

func (s *Service) GetByDate(ctx context.Context, date time.Time) (DailyChallenge, error) {
	utcDate := NormalizeUTCDate(date)
	row, err := s.q.GetDailyChallengeByDate(ctx, utcDate)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return DailyChallenge{}, ErrChallengeNotFound
		}
		return DailyChallenge{}, fmt.Errorf("get daily challenge: %w", err)
	}
	return s.loadChallenge(ctx, row)
}

// GenerateChallenge deterministically creates a 5-game daily challenge for a UTC date.
// Existing challenges are returned unchanged to guarantee immutability.
func (s *Service) GenerateChallenge(ctx context.Context, date time.Time, publish bool) (DailyChallenge, error) {
	utcDate := NormalizeUTCDate(date)

	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("begin tx: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()

	qtx := s.q.WithTx(tx)

	activeGames, err := qtx.ListActiveGames(ctx)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("list active games: %w", err)
	}
	if len(activeGames) < DailyGameCount {
		return DailyChallenge{}, ErrInsufficientGames
	}

	dateStr := utcDate.Format("2006-01-02")
	seedSum := sha256.Sum256([]byte("daily-mind:v1:" + dateStr))
	challengeSeed := hex.EncodeToString(seedSum[:16])

	status := "draft"
	var publishedAt pgtype.Timestamptz
	if publish {
		status = "published"
		publishedAt = pgtype.Timestamptz{Time: time.Now().UTC(), Valid: true}
	}

	dc, err := qtx.CreateDailyChallenge(ctx, sqlcgen.CreateDailyChallengeParams{
		ChallengeDate: utcDate,
		Status:        status,
		ConfigVersion: DefaultConfigVersion,
		ChallengeSeed: challengeSeed,
		PublishedAt:   publishedAt,
	})
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("create daily challenge: %w", err)
	}

	existingGames, err := qtx.GetDailyChallengeGames(ctx, dc.ID)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("check challenge games: %w", err)
	}

	if len(existingGames) == 0 {
		selected := selectDeterministic(activeGames, seedSum, DailyGameCount)
		for idx, g := range selected {
			gameSum := sha256.Sum256([]byte(fmt.Sprintf("%s:%d:%s", challengeSeed, idx+1, g.Slug)))
			gameSeed := hex.EncodeToString(gameSum[:12])
			cfg := g.DefaultConfig
			if len(cfg) == 0 {
				cfg = []byte(`{}`)
			}
			if err := qtx.AddDailyChallengeGame(ctx, sqlcgen.AddDailyChallengeGameParams{
				DailyChallengeID: dc.ID,
				GameID:           g.ID,
				Position:         int16(idx + 1),
				GameSeed:         gameSeed,
				ConfigVersion:    g.ConfigVersion,
				Config:           cfg,
			}); err != nil {
				return DailyChallenge{}, fmt.Errorf("add challenge game %s: %w", g.Slug, err)
			}
		}
	}

	if err := tx.Commit(ctx); err != nil {
		return DailyChallenge{}, fmt.Errorf("commit challenge tx: %w", err)
	}

	return s.loadChallenge(ctx, dc)
}

func (s *Service) PublishChallenge(ctx context.Context, date time.Time) (DailyChallenge, error) {
	utcDate := NormalizeUTCDate(date)
	existing, err := s.q.GetDailyChallengeByDate(ctx, utcDate)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return s.GenerateChallenge(ctx, utcDate, true)
		}
		return DailyChallenge{}, fmt.Errorf("get challenge for publish: %w", err)
	}
	if existing.Status == "locked" {
		return DailyChallenge{}, ErrChallengeLocked
	}
	if existing.Status == "published" {
		return s.loadChallenge(ctx, existing)
	}

	published, err := s.q.PublishDailyChallenge(ctx, utcDate)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("publish challenge: %w", err)
	}
	return s.loadChallenge(ctx, published)
}

func (s *Service) ListUpcoming(ctx context.Context, fromDate time.Time, days int) ([]DailyChallenge, error) {
	if days <= 0 {
		days = 3
	}
	if days > MaxUpcomingDays {
		days = MaxUpcomingDays
	}

	start := NormalizeUTCDate(fromDate)
	end := start.AddDate(0, 0, days)

	rows, err := s.q.ListUpcomingChallenges(ctx, sqlcgen.ListUpcomingChallengesParams{
		ChallengeDate:   start,
		ChallengeDate_2: end,
	})
	if err != nil {
		return nil, fmt.Errorf("list upcoming challenges: %w", err)
	}

	out := make([]DailyChallenge, 0, len(rows))
	for _, r := range rows {
		ch, err := s.loadChallenge(ctx, r)
		if err != nil {
			return nil, err
		}
		out = append(out, ch)
	}
	return out, nil
}

func (s *Service) loadChallenge(ctx context.Context, dc sqlcgen.DailyChallenge) (DailyChallenge, error) {
	rows, err := s.q.GetDailyChallengeGames(ctx, dc.ID)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("load challenge games: %w", err)
	}

	games := make([]ChallengeGame, 0, len(rows))
	for _, r := range rows {
		cfg := r.Config
		if len(cfg) == 0 {
			cfg = []byte(`{}`)
		}
		games = append(games, ChallengeGame{
			ID:            r.ID,
			GameID:        r.GameID,
			Slug:          r.Slug,
			Name:          r.Name,
			Category:      r.Category,
			Description:   r.Description,
			Position:      r.Position,
			MaxScore:      r.MaxScore,
			GameSeed:      r.GameSeed,
			ConfigVersion: r.ConfigVersion,
			Config:        json.RawMessage(cfg),
		})
	}

	var publishedAt *time.Time
	if dc.PublishedAt.Valid {
		t := dc.PublishedAt.Time.UTC()
		publishedAt = &t
	}
	var lockedAt *time.Time
	if dc.LockedAt.Valid {
		t := dc.LockedAt.Time.UTC()
		lockedAt = &t
	}

	return DailyChallenge{
		ID:            dc.ID,
		ChallengeDate: dc.ChallengeDate.UTC().Format("2006-01-02"),
		Status:        dc.Status,
		ConfigVersion: dc.ConfigVersion,
		ChallengeSeed: dc.ChallengeSeed,
		TotalMaxScore: dc.TotalMaxScore,
		MaxAttempts:   dc.MaxAttempts,
		PublishedAt:   publishedAt,
		LockedAt:      lockedAt,
		Games:         games,
	}, nil
}

func selectDeterministic(games []sqlcgen.Game, seedBytes [32]byte, count int) []sqlcgen.Game {
	pool := make([]sqlcgen.Game, len(games))
	copy(pool, games)

	seed := int64(binary.BigEndian.Uint64(seedBytes[:8]))
	rng := rand.New(rand.NewSource(seed))
	rng.Shuffle(len(pool), func(i, j int) {
		pool[i], pool[j] = pool[j], pool[i]
	})
	return pool[:count]
}
