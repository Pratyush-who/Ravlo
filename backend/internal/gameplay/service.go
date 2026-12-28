package gameplay

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"strings"
	"time"

	"github.com/dailymind/backend/internal/challenges"
	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/dailymind/backend/internal/identity"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
	"github.com/jackc/pgx/v5/pgxpool"
)

var (
	ErrAttemptLimitReached  = errors.New("maximum of 3 attempts reached for this daily challenge")
	ErrAttemptConflict      = errors.New("attempt identifier already belongs to another installation or challenge")
	ErrInvalidIdempotency   = errors.New("idempotency_key is required and must be <= 128 characters")
	ErrInvalidResultCount   = errors.New("submitted attempt must contain exactly 5 distinct game results")
	ErrGameNotInChallenge   = errors.New("game_id is not part of this daily challenge")
	ErrDuplicateGameResult  = errors.New("duplicate game_id in submission")
	ErrInvalidDuration      = errors.New("duration_ms must be >= 0")
	ErrChallengeNotPlayable = errors.New("challenge is not open for gameplay")
	ErrFutureChallenge      = errors.New("cannot submit attempts for a future UTC challenge date")
	ErrChallengeExpired     = errors.New("late submission window (48 hours) has expired for this challenge date")
)

const (
	// LateSubmissionWindow allows previously cached offline attempts to sync
	// up to 48 hours after the end of their UTC challenge date.
	LateSubmissionWindow = 48 * time.Hour

	// MaxClockSkewAhead flags client timestamps reported significantly in the future.
	MaxClockSkewAhead = 10 * time.Minute
)

type GameResultInput struct {
	GameID      uuid.UUID       `json:"game_id"`
	ClientScore *int16          `json:"client_score"`
	DurationMs  int32           `json:"duration_ms"`
	Evidence    json.RawMessage `json:"evidence"`
}

type SubmitAttemptInput struct {
	AttemptID           *uuid.UUID
	ChallengeDate       time.Time
	IdempotencyKey      string
	ClientReportedScore *int16
	StartedAt           *time.Time
	Results             []GameResultInput
}

type GameResult struct {
	ID              uuid.UUID       `json:"id"`
	GameID          uuid.UUID       `json:"game_id"`
	GameSlug        string          `json:"game_slug,omitempty"`
	GameName        string          `json:"game_name,omitempty"`
	Position        int16           `json:"position"`
	Score           int16           `json:"score"`
	ComputedScore   int16           `json:"computed_score"`
	ClientScore     *int16          `json:"client_score,omitempty"`
	DurationMs      int32           `json:"duration_ms"`
	IsValid         bool            `json:"is_valid"`
	ValidationFlags []string        `json:"validation_flags"`
	Evidence        json.RawMessage `json:"evidence"`
	CreatedAt       time.Time       `json:"created_at"`
}

type Attempt struct {
	ID                  uuid.UUID    `json:"id"`
	DailyChallengeID    uuid.UUID    `json:"daily_challenge_id"`
	ChallengeDate       string       `json:"challenge_date,omitempty"`
	InstallationID      uuid.UUID    `json:"installation_id"`
	AttemptNumber       int16        `json:"attempt_number"`
	IdempotencyKey      string       `json:"idempotency_key"`
	Status              string       `json:"status"`
	TotalScore          int16        `json:"total_score"`
	ClientReportedScore *int16       `json:"client_reported_score,omitempty"`
	TotalDurationMs     int32        `json:"total_duration_ms"`
	ValidationStatus    string       `json:"validation_status"`
	ValidationFlags     []string     `json:"validation_flags"`
	StartedAt           time.Time    `json:"started_at"`
	SubmittedAt         *time.Time   `json:"submitted_at,omitempty"`
	CompletedAt         *time.Time   `json:"completed_at,omitempty"`
	Results             []GameResult `json:"results,omitempty"`
}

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

// StartAttempt allocates a transaction-safe attempt slot (1..3) and locks the challenge
// so its 5 games and configs become immutable once gameplay begins.
func (s *Service) StartAttempt(ctx context.Context, inst identity.Installation, date time.Time, preallocatedID *uuid.UUID, idempotencyKey string) (Attempt, bool, error) {
	idempotencyKey = strings.TrimSpace(idempotencyKey)
	if idempotencyKey == "" || len(idempotencyKey) > 128 {
		return Attempt{}, false, ErrInvalidIdempotency
	}

	dc, err := s.challenges.GetOrCreatePublished(ctx, date)
	if err != nil {
		return Attempt{}, false, err
	}

	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return Attempt{}, false, fmt.Errorf("begin tx: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()

	qtx := s.q.WithTx(tx)

	if err := qtx.AcquireAttemptLock(ctx, sqlcgen.AcquireAttemptLockParams{
		Column1: dc.ID.String(),
		Column2: inst.ID.String(),
	}); err != nil {
		return Attempt{}, false, fmt.Errorf("acquire attempt lock: %w", err)
	}

	// Idempotent lookup first.
	if existing, err := qtx.GetAttemptByIdempotencyKey(ctx, sqlcgen.GetAttemptByIdempotencyKeyParams{
		InstallationID: inst.ID,
		IdempotencyKey: idempotencyKey,
	}); err == nil {
		if err := tx.Commit(ctx); err != nil {
			return Attempt{}, false, err
		}
		out := fromSQLCAttempt(existing, dc.ChallengeDate)
		out.Results, _ = s.loadResults(ctx, existing.ID)
		return out, true, nil
	} else if !errors.Is(err, pgx.ErrNoRows) {
		return Attempt{}, false, fmt.Errorf("lookup idempotency key: %w", err)
	}

	attemptID := uuid.New()
	if preallocatedID != nil && *preallocatedID != uuid.Nil {
		attemptID = *preallocatedID
		if existing, err := qtx.GetAttemptByID(ctx, attemptID); err == nil {
			if existing.InstallationID != inst.ID || existing.DailyChallengeID != dc.ID {
				return Attempt{}, false, ErrAttemptConflict
			}
			if err := tx.Commit(ctx); err != nil {
				return Attempt{}, false, err
			}
			out := fromSQLCAttempt(existing, dc.ChallengeDate)
			out.Results, _ = s.loadResults(ctx, existing.ID)
			return out, true, nil
		}
	}

	count, err := qtx.CountAttemptsForChallenge(ctx, sqlcgen.CountAttemptsForChallengeParams{
		DailyChallengeID: dc.ID,
		InstallationID:   inst.ID,
	})
	if err != nil {
		return Attempt{}, false, fmt.Errorf("count attempts: %w", err)
	}
	if int(count) >= challenges.MaxAttemptsPerDay {
		return Attempt{}, false, ErrAttemptLimitReached
	}

	if err := qtx.LockDailyChallenge(ctx, dc.ID); err != nil {
		return Attempt{}, false, fmt.Errorf("lock daily challenge: %w", err)
	}

	created, err := qtx.CreateAttempt(ctx, sqlcgen.CreateAttemptParams{
		ID:               attemptID,
		DailyChallengeID: dc.ID,
		InstallationID:   inst.ID,
		AttemptNumber:    int16(count + 1),
		IdempotencyKey:   idempotencyKey,
		StartedAt:        time.Now().UTC(),
	})
	if err != nil {
		return Attempt{}, false, fmt.Errorf("create attempt: %w", err)
	}

	if err := tx.Commit(ctx); err != nil {
		return Attempt{}, false, fmt.Errorf("commit attempt tx: %w", err)
	}

	return fromSQLCAttempt(created, dc.ChallengeDate), false, nil
}

// SubmitAttempt atomically validates all 5 game results, recomputes scores from evidence,
// prevents duplicates/idempotent replays, locks the challenge, and updates leaderboard_entries
// when the attempt is accepted and strictly better than the installation's previous best.
func (s *Service) SubmitAttempt(ctx context.Context, inst identity.Installation, input SubmitAttemptInput) (Attempt, bool, error) {
	idempotencyKey := strings.TrimSpace(input.IdempotencyKey)
	if idempotencyKey == "" || len(idempotencyKey) > 128 {
		return Attempt{}, false, ErrInvalidIdempotency
	}
	if len(input.Results) != challenges.DailyGameCount {
		return Attempt{}, false, ErrInvalidResultCount
	}

	nowUTC := time.Now().UTC()
	challengeDay := challenges.NormalizeUTCDate(input.ChallengeDate)
	todayUTC := challenges.NormalizeUTCDate(nowUTC)
	if challengeDay.After(todayUTC) {
		return Attempt{}, false, ErrFutureChallenge
	}
	deadline := challengeDay.Add(24*time.Hour + LateSubmissionWindow)
	if nowUTC.After(deadline) {
		return Attempt{}, false, ErrChallengeExpired
	}

	dc, err := s.challenges.GetOrCreatePublished(ctx, challengeDay)
	if err != nil {
		return Attempt{}, false, err
	}

	challengeGameByID := make(map[uuid.UUID]challenges.ChallengeGame, len(dc.Games))
	for _, g := range dc.Games {
		challengeGameByID[g.GameID] = g
	}

	seenGames := make(map[uuid.UUID]bool, len(input.Results))
	for _, r := range input.Results {
		if r.DurationMs < 0 {
			return Attempt{}, false, ErrInvalidDuration
		}
		if _, ok := challengeGameByID[r.GameID]; !ok {
			return Attempt{}, false, ErrGameNotInChallenge
		}
		if seenGames[r.GameID] {
			return Attempt{}, false, ErrDuplicateGameResult
		}
		seenGames[r.GameID] = true
	}

	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return Attempt{}, false, fmt.Errorf("begin tx: %w", err)
	}
	defer func() { _ = tx.Rollback(ctx) }()

	qtx := s.q.WithTx(tx)

	if err := qtx.AcquireAttemptLock(ctx, sqlcgen.AcquireAttemptLockParams{
		Column1: dc.ID.String(),
		Column2: inst.ID.String(),
	}); err != nil {
		return Attempt{}, false, fmt.Errorf("acquire attempt lock: %w", err)
	}

	// Idempotent replay check.
	var target sqlcgen.Attempt
	haveExisting := false

	if existing, err := qtx.GetAttemptByIdempotencyKey(ctx, sqlcgen.GetAttemptByIdempotencyKeyParams{
		InstallationID: inst.ID,
		IdempotencyKey: idempotencyKey,
	}); err == nil {
		if existing.Status != "started" {
			if err := tx.Commit(ctx); err != nil {
				return Attempt{}, false, err
			}
			out := fromSQLCAttempt(existing, dc.ChallengeDate)
			out.Results, _ = s.loadResults(ctx, existing.ID)
			return out, true, nil
		}
		target = existing
		haveExisting = true
	} else if !errors.Is(err, pgx.ErrNoRows) {
		return Attempt{}, false, fmt.Errorf("lookup idempotency key: %w", err)
	}

	if !haveExisting && input.AttemptID != nil && *input.AttemptID != uuid.Nil {
		if existing, err := qtx.GetAttemptByID(ctx, *input.AttemptID); err == nil {
			if existing.InstallationID != inst.ID || existing.DailyChallengeID != dc.ID {
				return Attempt{}, false, ErrAttemptConflict
			}
			if existing.Status != "started" {
				if err := tx.Commit(ctx); err != nil {
					return Attempt{}, false, err
				}
				out := fromSQLCAttempt(existing, dc.ChallengeDate)
				out.Results, _ = s.loadResults(ctx, existing.ID)
				return out, true, nil
			}
			target = existing
			haveExisting = true
		} else if !errors.Is(err, pgx.ErrNoRows) {
			return Attempt{}, false, fmt.Errorf("lookup attempt id: %w", err)
		}
	}

	if err := qtx.LockDailyChallenge(ctx, dc.ID); err != nil {
		return Attempt{}, false, fmt.Errorf("lock daily challenge: %w", err)
	}

	if !haveExisting {
		count, err := qtx.CountAttemptsForChallenge(ctx, sqlcgen.CountAttemptsForChallengeParams{
			DailyChallengeID: dc.ID,
			InstallationID:   inst.ID,
		})
		if err != nil {
			return Attempt{}, false, fmt.Errorf("count attempts: %w", err)
		}
		if int(count) >= challenges.MaxAttemptsPerDay {
			return Attempt{}, false, ErrAttemptLimitReached
		}

		attemptID := uuid.New()
		if input.AttemptID != nil && *input.AttemptID != uuid.Nil {
			attemptID = *input.AttemptID
		}

		startedAt := time.Now().UTC()
		if input.StartedAt != nil && !input.StartedAt.IsZero() {
			startedAt = input.StartedAt.UTC()
		}

		target, err = qtx.CreateAttempt(ctx, sqlcgen.CreateAttemptParams{
			ID:               attemptID,
			DailyChallengeID: dc.ID,
			InstallationID:   inst.ID,
			AttemptNumber:    int16(count + 1),
			IdempotencyKey:   idempotencyKey,
			StartedAt:        startedAt,
		})
		if err != nil {
			return Attempt{}, false, fmt.Errorf("create attempt: %w", err)
		}
	}

	var totalScore int16
	var totalDuration int32
	attemptFlags := []string{}
	savedResults := make([]GameResult, 0, len(input.Results))

	for _, resInput := range input.Results {
		cg := challengeGameByID[resInput.GameID]
		eval := EvaluateGameResult(cg.Slug, resInput.ClientScore, resInput.DurationMs, resInput.Evidence, cg.Config)

		evBytes := []byte(`{}`)
		if len(resInput.Evidence) > 0 && json.Valid(resInput.Evidence) {
			evBytes = resInput.Evidence
		}
		flagsJSON, _ := json.Marshal(nonNilSlice(eval.Flags))

		row, err := qtx.InsertGameResult(ctx, sqlcgen.InsertGameResultParams{
			AttemptID:        target.ID,
			DailyChallengeID: dc.ID,
			GameID:           resInput.GameID,
			Position:         cg.Position,
			Score:            eval.ComputedScore,
			ComputedScore:    eval.ComputedScore,
			ClientScore:      resInput.ClientScore,
			DurationMs:       resInput.DurationMs,
			IsValid:          eval.IsValid,
			ValidationFlags:  flagsJSON,
			Evidence:         evBytes,
		})
		if err != nil {
			return Attempt{}, false, fmt.Errorf("insert game result (%s): %w", cg.Slug, err)
		}

		totalScore += eval.ComputedScore
		totalDuration += resInput.DurationMs
		for _, f := range eval.Flags {
			attemptFlags = append(attemptFlags, fmt.Sprintf("%s:%s", cg.Slug, f))
		}

		savedResults = append(savedResults, GameResult{
			ID:              row.ID,
			GameID:          row.GameID,
			GameSlug:        cg.Slug,
			GameName:        cg.Name,
			Position:        row.Position,
			Score:           row.Score,
			ComputedScore:   row.ComputedScore,
			ClientScore:     row.ClientScore,
			DurationMs:      row.DurationMs,
			IsValid:         row.IsValid,
			ValidationFlags: nonNilSlice(eval.Flags),
			Evidence:        json.RawMessage(evBytes),
			CreatedAt:       row.CreatedAt.UTC(),
		})
	}

	if totalScore > challenges.TotalMaxScore {
		totalScore = challenges.TotalMaxScore
		attemptFlags = append(attemptFlags, "total_score_clamped")
	}

	if input.ClientReportedScore != nil && *input.ClientReportedScore != totalScore {
		attemptFlags = append(attemptFlags, "client_total_mismatch")
	}

	if input.StartedAt != nil {
		startedUTC := input.StartedAt.UTC()
		if startedUTC.After(nowUTC.Add(MaxClockSkewAhead)) || startedUTC.Before(challengeDay.Add(-MaxClockSkewAhead)) {
			attemptFlags = append(attemptFlags, "clock_skew_detected")
		}
	}

	status := "completed"
	validationStatus := "accepted"
	if len(attemptFlags) > 0 {
		status = "flagged"
		validationStatus = "flagged"
	}

	attemptFlagsJSON, _ := json.Marshal(nonNilSlice(attemptFlags))
	finalized, err := qtx.FinalizeAttempt(ctx, sqlcgen.FinalizeAttemptParams{
		ID:                  target.ID,
		Status:              status,
		TotalScore:          totalScore,
		ClientReportedScore: input.ClientReportedScore,
		TotalDurationMs:     totalDuration,
		ValidationStatus:    validationStatus,
		ValidationFlags:     attemptFlagsJSON,
	})
	if err != nil {
		return Attempt{}, false, fmt.Errorf("finalize attempt: %w", err)
	}

	if validationStatus == "accepted" {
		achievedAt := time.Now().UTC()
		if finalized.CompletedAt.Valid {
			achievedAt = finalized.CompletedAt.Time.UTC()
		}
		if err := qtx.UpsertLeaderboardEntryIfBetter(ctx, sqlcgen.UpsertLeaderboardEntryIfBetterParams{
			DailyChallengeID:    dc.ID,
			InstallationID:      inst.ID,
			AttemptID:           finalized.ID,
			DisplayNameSnapshot: inst.DisplayName,
			Score:               finalized.TotalScore,
			TotalDurationMs:     finalized.TotalDurationMs,
			AchievedAt:          achievedAt,
		}); err != nil {
			return Attempt{}, false, fmt.Errorf("update leaderboard entry: %w", err)
		}
	}

	if err := tx.Commit(ctx); err != nil {
		return Attempt{}, false, fmt.Errorf("commit submit tx: %w", err)
	}

	out := fromSQLCAttempt(finalized, dc.ChallengeDate)
	out.Results = savedResults
	return out, false, nil
}

func (s *Service) ListHistory(ctx context.Context, installationID uuid.UUID, date *time.Time, limit, offset int32) ([]Attempt, error) {
	if limit <= 0 {
		limit = 20
	}
	if limit > 100 {
		limit = 100
	}
	if offset < 0 {
		offset = 0
	}

	if date != nil {
		rows, err := s.q.ListAttemptsForInstallationDate(ctx, sqlcgen.ListAttemptsForInstallationDateParams{
			InstallationID: installationID,
			ChallengeDate:  challenges.NormalizeUTCDate(*date),
		})
		if err != nil {
			return nil, fmt.Errorf("list attempts for date: %w", err)
		}
		out := make([]Attempt, 0, len(rows))
		for _, r := range rows {
			a := fromSQLCHistoryDateRow(r)
			a.Results, _ = s.loadResults(ctx, r.ID)
			out = append(out, a)
		}
		return out, nil
	}

	rows, err := s.q.ListAttemptHistory(ctx, sqlcgen.ListAttemptHistoryParams{
		InstallationID: installationID,
		Limit:          limit,
		Offset:         offset,
	})
	if err != nil {
		return nil, fmt.Errorf("list attempt history: %w", err)
	}
	out := make([]Attempt, 0, len(rows))
	for _, r := range rows {
		a := fromSQLCHistoryRow(r)
		a.Results, _ = s.loadResults(ctx, r.ID)
		out = append(out, a)
	}
	return out, nil
}

func (s *Service) loadResults(ctx context.Context, attemptID uuid.UUID) ([]GameResult, error) {
	rows, err := s.q.ListGameResultsForAttempt(ctx, attemptID)
	if err != nil {
		return nil, err
	}
	out := make([]GameResult, 0, len(rows))
	for _, r := range rows {
		out = append(out, GameResult{
			ID:              r.ID,
			GameID:          r.GameID,
			GameSlug:        r.GameSlug,
			GameName:        r.GameName,
			Position:        r.Position,
			Score:           r.Score,
			ComputedScore:   r.ComputedScore,
			ClientScore:     r.ClientScore,
			DurationMs:      r.DurationMs,
			IsValid:         r.IsValid,
			ValidationFlags: decodeFlags(r.ValidationFlags),
			Evidence:        json.RawMessage(r.Evidence),
			CreatedAt:       r.CreatedAt.UTC(),
		})
	}
	return out, nil
}

func fromSQLCAttempt(a sqlcgen.Attempt, challengeDate string) Attempt {
	return Attempt{
		ID:                  a.ID,
		DailyChallengeID:    a.DailyChallengeID,
		ChallengeDate:       challengeDate,
		InstallationID:      a.InstallationID,
		AttemptNumber:       a.AttemptNumber,
		IdempotencyKey:      a.IdempotencyKey,
		Status:              a.Status,
		TotalScore:          a.TotalScore,
		ClientReportedScore: a.ClientReportedScore,
		TotalDurationMs:     a.TotalDurationMs,
		ValidationStatus:    a.ValidationStatus,
		ValidationFlags:     decodeFlags(a.ValidationFlags),
		StartedAt:           a.StartedAt.UTC(),
		SubmittedAt:         toTimePtr(a.SubmittedAt),
		CompletedAt:         toTimePtr(a.CompletedAt),
	}
}

func fromSQLCHistoryRow(r sqlcgen.ListAttemptHistoryRow) Attempt {
	return Attempt{
		ID:                  r.ID,
		DailyChallengeID:    r.DailyChallengeID,
		ChallengeDate:       r.ChallengeDate.UTC().Format("2006-01-02"),
		InstallationID:      r.InstallationID,
		AttemptNumber:       r.AttemptNumber,
		IdempotencyKey:      r.IdempotencyKey,
		Status:              r.Status,
		TotalScore:          r.TotalScore,
		ClientReportedScore: r.ClientReportedScore,
		TotalDurationMs:     r.TotalDurationMs,
		ValidationStatus:    r.ValidationStatus,
		ValidationFlags:     decodeFlags(r.ValidationFlags),
		StartedAt:           r.StartedAt.UTC(),
		SubmittedAt:         toTimePtr(r.SubmittedAt),
		CompletedAt:         toTimePtr(r.CompletedAt),
	}
}

func fromSQLCHistoryDateRow(r sqlcgen.ListAttemptsForInstallationDateRow) Attempt {
	return Attempt{
		ID:                  r.ID,
		DailyChallengeID:    r.DailyChallengeID,
		ChallengeDate:       r.ChallengeDate.UTC().Format("2006-01-02"),
		InstallationID:      r.InstallationID,
		AttemptNumber:       r.AttemptNumber,
		IdempotencyKey:      r.IdempotencyKey,
		Status:              r.Status,
		TotalScore:          r.TotalScore,
		ClientReportedScore: r.ClientReportedScore,
		TotalDurationMs:     r.TotalDurationMs,
		ValidationStatus:    r.ValidationStatus,
		ValidationFlags:     decodeFlags(r.ValidationFlags),
		StartedAt:           r.StartedAt.UTC(),
		SubmittedAt:         toTimePtr(r.SubmittedAt),
		CompletedAt:         toTimePtr(r.CompletedAt),
	}
}

func toTimePtr(ts pgtype.Timestamptz) *time.Time {
	if !ts.Valid {
		return nil
	}
	t := ts.Time.UTC()
	return &t
}

func decodeFlags(raw []byte) []string {
	if len(raw) == 0 {
		return []string{}
	}
	var out []string
	if err := json.Unmarshal(raw, &out); err != nil {
		return []string{}
	}
	return nonNilSlice(out)
}

func nonNilSlice(in []string) []string {
	if in == nil {
		return []string{}
	}
	return in
}
