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
	"github.com/jackc/pgx/v5/pgxpool"
)

const (
	DailyGameCount = 5
	PointsPerGame  = 20
	TotalMaxScore  = 100
	MaxAttempts    = 3
)

var ErrInsufficientGames = errors.New("not enough active mini-games to build daily challenge")

// MiniGame describes one of the 10 mini-games in the Daily Mind catalog.
type MiniGame struct {
	ID            string `json:"id"`
	Name          string `json:"name"`
	Category      string `json:"category"`
	Description   string `json:"description"`
	MaxScore      int16  `json:"max_score"`
	IsImplemented bool   `json:"is_implemented"`
	IsActive      bool   `json:"is_active"`
	SortOrder     int16  `json:"sort_order"`
}

// DailyChallengeGame represents one of the 5 selected games for a date.
type DailyChallengeGame struct {
	GameID        string          `json:"game_id"`
	SlotOrder     int16           `json:"slot_order"`
	Name          string          `json:"name"`
	Category      string          `json:"category"`
	Description   string          `json:"description"`
	MaxScore      int16           `json:"max_score"`
	IsImplemented bool            `json:"is_implemented"`
	Config        json.RawMessage `json:"config"`
}

// DailyChallenge is the full payload for a given UTC date.
type DailyChallenge struct {
	ID            uuid.UUID            `json:"id"`
	ChallengeDate string               `json:"challenge_date"`
	TotalMaxScore int16                `json:"total_max_score"`
	MaxAttempts   int16                `json:"max_attempts"`
	Games         []DailyChallengeGame `json:"games"`
}

// Service handles the mini-game catalog and deterministic daily 5-game selection.
type Service struct {
	pool *pgxpool.Pool
	q    *sqlcgen.Queries
}

func NewService(pool *pgxpool.Pool, q *sqlcgen.Queries) *Service {
	return &Service{pool: pool, q: q}
}

func (s *Service) ListCatalog(ctx context.Context) ([]MiniGame, error) {
	rows, err := s.q.ListAllMiniGames(ctx)
	if err != nil {
		return nil, fmt.Errorf("list mini-games: %w", err)
	}

	out := make([]MiniGame, 0, len(rows))
	for _, r := range rows {
		out = append(out, MiniGame{
			ID:            r.ID,
			Name:          r.Name,
			Category:      r.Category,
			Description:   r.Description,
			MaxScore:      r.MaxScore,
			IsImplemented: r.IsImplemented,
			IsActive:      r.IsActive,
			SortOrder:     r.SortOrder,
		})
	}
	return out, nil
}

// GetOrCreateDailyChallenge returns the persisted 5-game challenge for a UTC date,
// deterministically selecting 5 of the 10 active mini-games if not yet created.
func (s *Service) GetOrCreateDailyChallenge(ctx context.Context, date time.Time) (DailyChallenge, error) {
	utcDate := time.Date(date.UTC().Year(), date.UTC().Month(), date.UTC().Day(), 0, 0, 0, 0, time.UTC)

	existing, err := s.q.GetDailyChallengeByDate(ctx, utcDate)
	if err == nil {
		return s.loadChallengeWithGames(ctx, existing)
	}
	if !errors.Is(err, pgx.ErrNoRows) {
		return DailyChallenge{}, fmt.Errorf("get daily challenge: %w", err)
	}

	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("begin tx: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()

	qtx := s.q.WithTx(tx)

	activeGames, err := qtx.ListActiveMiniGames(ctx)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("list active mini-games: %w", err)
	}
	if len(activeGames) < DailyGameCount {
		return DailyChallenge{}, ErrInsufficientGames
	}

	seedBytes := sha256.Sum256([]byte("daily-mind:" + utcDate.Format("2006-01-02")))
	seedHex := hex.EncodeToString(seedBytes[:8])

	dc, err := qtx.CreateDailyChallenge(ctx, sqlcgen.CreateDailyChallengeParams{
		ChallengeDate: utcDate,
		SelectionSeed: seedHex,
	})
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("create daily challenge: %w", err)
	}

	existingGames, err := qtx.GetDailyChallengeGames(ctx, dc.ID)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("check challenge games: %w", err)
	}

	if len(existingGames) == 0 {
		selected := selectGamesDeterministically(activeGames, seedBytes, DailyGameCount)
		for idx, game := range selected {
			err = qtx.AddDailyChallengeGame(ctx, sqlcgen.AddDailyChallengeGameParams{
				ChallengeID: dc.ID,
				GameID:      game.ID,
				SlotOrder:   int16(idx + 1),
				ConfigJson:  []byte(`{}`),
			})
			if err != nil {
				return DailyChallenge{}, fmt.Errorf("add challenge game %s: %w", game.ID, err)
			}
		}
	}

	if err := tx.Commit(ctx); err != nil {
		return DailyChallenge{}, fmt.Errorf("commit daily challenge tx: %w", err)
	}

	return s.loadChallengeWithGames(ctx, dc)
}

func (s *Service) loadChallengeWithGames(ctx context.Context, dc sqlcgen.DailyChallenge) (DailyChallenge, error) {
	rows, err := s.q.GetDailyChallengeGames(ctx, dc.ID)
	if err != nil {
		return DailyChallenge{}, fmt.Errorf("get daily challenge games: %w", err)
	}

	games := make([]DailyChallengeGame, 0, len(rows))
	for _, r := range rows {
		cfg := r.ConfigJson
		if len(cfg) == 0 {
			cfg = []byte(`{}`)
		}
		games = append(games, DailyChallengeGame{
			GameID:        r.GameID,
			SlotOrder:     r.SlotOrder,
			Name:          r.Name,
			Category:      r.Category,
			Description:   r.Description,
			MaxScore:      r.MaxScore,
			IsImplemented: r.IsImplemented,
			Config:        json.RawMessage(cfg),
		})
	}

	return DailyChallenge{
		ID:            dc.ID,
		ChallengeDate: dc.ChallengeDate.UTC().Format("2006-01-02"),
		TotalMaxScore: dc.TotalMaxScore,
		MaxAttempts:   dc.MaxAttempts,
		Games:         games,
	}, nil
}

func selectGamesDeterministically(games []sqlcgen.MiniGame, seedBytes [32]byte, count int) []sqlcgen.MiniGame {
	pool := make([]sqlcgen.MiniGame, len(games))
	copy(pool, games)

	seed := int64(binary.BigEndian.Uint64(seedBytes[:8]))
	rng := rand.New(rand.NewSource(seed))
	rng.Shuffle(len(pool), func(i, j int) {
		pool[i], pool[j] = pool[j], pool[i]
	})

	return pool[:count]
}
