package gameplay

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/dailymind/backend/internal/challenges"
	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

var (
	ErrAttemptLimitReached = errors.New("maximum of 3 daily attempts reached")
	ErrAttemptNotFound     = errors.New("attempt not found")
	ErrAttemptForbidden    = errors.New("attempt does not belong to this installation")
	ErrAttemptClosed       = errors.New("attempt is no longer in progress")
	ErrGameNotInChallenge  = errors.New("game is not part of this daily challenge")
	ErrInvalidScore        = errors.New("game score must be between 0 and 20")
	ErrInvalidDuration     = errors.New("duration_ms must be >= 0")
	ErrIncompleteAttempt   = errors.New("all 5 daily games must be submitted before completing an attempt")
)

// Attempt represents one of a player's up to 3 daily challenge attempts.
type Attempt struct {
	ID              uuid.UUID    `json:"id"`
	ChallengeID     uuid.UUID    `json:"challenge_id"`
	PlayerID        uuid.UUID    `json:"player_id"`
	AttemptNumber   int16        `json:"attempt_number"`
	Status          string       `json:"status"`
	TotalScore      int16        `json:"total_score"`
	TotalDurationMs int32        `json:"total_duration_ms"`
	IsValid         bool         `json:"is_valid"`
	StartedAt       time.Time    `json:"started_at"`
	CompletedAt     *time.Time   `json:"completed_at"`
	Results         []GameResult `json:"results,omitempty"`
}

// GameResult represents one mini-game score inside an attempt.
type GameResult struct {
	ID          uuid.UUID       `json:"id"`
	AttemptID   uuid.UUID       `json:"attempt_id"`
	GameID      string          `json:"game_id"`
	Score       int16           `json:"score"`
	DurationMs  int32           `json:"duration_ms"`
	IsValid     bool            `json:"is_valid"`
	Metadata    json.RawMessage `json:"metadata"`
	SubmittedAt time.Time       `json:"submitted_at"`
}

// Service enforces Daily Mind gameplay rules and attempt lifecycles.
type Service struct {
	pool       *pgxpool.Pool
	q          *sqlcgen.Queries
	challenges *challenges.Service
}

func NewService(pool *pgxpool.Pool, q *sqlcgen.Queries, challengesSvc *challenges.Service) *Service {
	return &Service{
		pool:       pool,
		q:          q,
		challenges: challengesSvc,
	}
}

func (s *Service) ListAttemptsForDate(ctx context.Context, playerID uuid.UUID, date time.Time) ([]Attempt, error) {
	dc, err := s.challenges.GetOrCreateDailyChallenge(ctx, date)
	if err != nil {
		return nil, err
	}

	rows, err := s.q.ListPlayerAttemptsForChallenge(ctx, sqlcgen.ListPlayerAttemptsForChallengeParams{
		ChallengeID: dc.ID,
		PlayerID:    playerID,
	})
	if err != nil {
		return nil, fmt.Errorf("list player attempts: %w", err)
	}

	out := make([]Attempt, 0, len(rows))
	for _, r := range rows {
		results, err := s.listResults(ctx, r.ID)
		if err != nil {
			return nil, err
		}
		a := fromSQLCAttempt(r)
		a.Results = results
		out = append(out, a)
	}

	return out, nil
}

func (s *Service) StartAttempt(ctx context.Context, playerID uuid.UUID, date time.Time) (Attempt, error) {
	dc, err := s.challenges.GetOrCreateDailyChallenge(ctx, date)
	if err != nil {
		return Attempt{}, err
	}

	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return Attempt{}, fmt.Errorf("begin tx: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()

	qtx := s.q.WithTx(tx)

	count, err := qtx.CountPlayerAttemptsForChallenge(ctx, sqlcgen.CountPlayerAttemptsForChallengeParams{
		ChallengeID: dc.ID,
		PlayerID:    playerID,
	})
	if err != nil {
		return Attempt{}, fmt.Errorf("count player attempts: %w", err)
	}

	if int(count) >= challenges.MaxAttempts {
		return Attempt{}, ErrAttemptLimitReached
	}

	created, err := qtx.CreateAttempt(ctx, sqlcgen.CreateAttemptParams{
		ChallengeID:   dc.ID,
		PlayerID:      playerID,
		AttemptNumber: int16(count + 1),
	})
	if err != nil {
		return Attempt{}, fmt.Errorf("create attempt: %w", err)
	}

	if err := tx.Commit(ctx); err != nil {
		return Attempt{}, fmt.Errorf("commit attempt tx: %w", err)
	}

	return fromSQLCAttempt(created), nil
}

func (s *Service) SubmitGameResult(
	ctx context.Context,
	playerID uuid.UUID,
	attemptID uuid.UUID,
	gameID string,
	score int16,
	durationMs int32,
	metadata json.RawMessage,
) (GameResult, error) {
	if score < 0 || score > challenges.PointsPerGame {
		return GameResult{}, ErrInvalidScore
	}
	if durationMs < 0 {
		return GameResult{}, ErrInvalidDuration
	}

	attempt, err := s.q.GetAttemptByID(ctx, attemptID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return GameResult{}, ErrAttemptNotFound
		}
		return GameResult{}, fmt.Errorf("get attempt: %w", err)
	}

	if attempt.PlayerID != playerID {
		return GameResult{}, ErrAttemptForbidden
	}
	if attempt.Status != "in_progress" {
		return GameResult{}, ErrAttemptClosed
	}

	inChallenge, err := s.q.IsGameInChallenge(ctx, sqlcgen.IsGameInChallengeParams{
		ChallengeID: attempt.ChallengeID,
		GameID:      gameID,
	})
	if err != nil {
		return GameResult{}, fmt.Errorf("check game in challenge: %w", err)
	}
	if !inChallenge {
		return GameResult{}, ErrGameNotInChallenge
	}

	metaBytes := []byte(`{}`)
	if len(metadata) > 0 && json.Valid(metadata) {
		metaBytes = metadata
	}

	row, err := s.q.UpsertGameResult(ctx, sqlcgen.UpsertGameResultParams{
		AttemptID:  attemptID,
		GameID:     gameID,
		Score:      score,
		DurationMs: durationMs,
		IsValid:    true,
		Metadata:   metaBytes,
	})
	if err != nil {
		return GameResult{}, fmt.Errorf("upsert game result: %w", err)
	}

	return fromSQLCResult(row), nil
}

func (s *Service) CompleteAttempt(ctx context.Context, playerID, attemptID uuid.UUID) (Attempt, error) {
	attempt, err := s.q.GetAttemptByID(ctx, attemptID)
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return Attempt{}, ErrAttemptNotFound
		}
		return Attempt{}, fmt.Errorf("get attempt: %w", err)
	}

	if attempt.PlayerID != playerID {
		return Attempt{}, ErrAttemptForbidden
	}
	if attempt.Status != "in_progress" {
		return Attempt{}, ErrAttemptClosed
	}

	results, err := s.q.ListGameResultsForAttempt(ctx, attemptID)
	if err != nil {
		return Attempt{}, fmt.Errorf("list attempt results: %w", err)
	}

	if len(results) != challenges.DailyGameCount {
		return Attempt{}, ErrIncompleteAttempt
	}

	var totalScore int16
	var totalDuration int32
	allValid := true

	for _, res := range results {
		totalScore += res.Score
		totalDuration += res.DurationMs
		if !res.IsValid {
			allValid = false
		}
	}

	if totalScore > challenges.TotalMaxScore {
		allValid = false
	}

	completed, err := s.q.CompleteAttempt(ctx, sqlcgen.CompleteAttemptParams{
		ID:              attemptID,
		TotalScore:      totalScore,
		TotalDurationMs: totalDuration,
		IsValid:         allValid,
	})
	if err != nil {
		return Attempt{}, fmt.Errorf("complete attempt: %w", err)
	}

	out := fromSQLCAttempt(completed)
	out.Results = make([]GameResult, 0, len(results))
	for _, r := range results {
		out.Results = append(out.Results, fromSQLCResult(r))
	}
	return out, nil
}

func (s *Service) listResults(ctx context.Context, attemptID uuid.UUID) ([]GameResult, error) {
	rows, err := s.q.ListGameResultsForAttempt(ctx, attemptID)
	if err != nil {
		return nil, fmt.Errorf("list game results: %w", err)
	}
	out := make([]GameResult, 0, len(rows))
	for _, r := range rows {
		out = append(out, fromSQLCResult(r))
	}
	return out, nil
}

func fromSQLCAttempt(a sqlcgen.GameAttempt) Attempt {
	var completedAt *time.Time
	if a.CompletedAt.Valid {
		t := a.CompletedAt.Time
		completedAt = &t
	}
	return Attempt{
		ID:              a.ID,
		ChallengeID:     a.ChallengeID,
		PlayerID:        a.PlayerID,
		AttemptNumber:   a.AttemptNumber,
		Status:          a.Status,
		TotalScore:      a.TotalScore,
		TotalDurationMs: a.TotalDurationMs,
		IsValid:         a.IsValid,
		StartedAt:       a.StartedAt,
		CompletedAt:     completedAt,
	}
}

func fromSQLCResult(r sqlcgen.GameResult) GameResult {
	meta := r.Metadata
	if len(meta) == 0 {
		meta = []byte(`{}`)
	}
	return GameResult{
		ID:          r.ID,
		AttemptID:   r.AttemptID,
		GameID:      r.GameID,
		Score:       r.Score,
		DurationMs:  r.DurationMs,
		IsValid:     r.IsValid,
		Metadata:    json.RawMessage(meta),
		SubmittedAt: r.SubmittedAt,
	}
}
