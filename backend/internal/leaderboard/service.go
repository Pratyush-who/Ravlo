package leaderboard

import (
	"context"
	"fmt"
	"time"

	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/google/uuid"
)

const (
	DefaultLimit = 50
	MaxLimit     = 100
)

// Entry represents a player's single best completed valid attempt for a day.
type Entry struct {
	Rank            int32      `json:"rank"`
	PlayerID        uuid.UUID  `json:"player_id"`
	DisplayName     string     `json:"display_name"`
	IsAnonymous     bool       `json:"is_anonymous"`
	AttemptID       uuid.UUID  `json:"attempt_id"`
	AttemptNumber   int16      `json:"attempt_number"`
	TotalScore      int16      `json:"total_score"`
	TotalDurationMs int32      `json:"total_duration_ms"`
	CompletedAt     *time.Time `json:"completed_at"`
}

// Page holds a paginated daily leaderboard response.
type Page struct {
	ChallengeDate string  `json:"challenge_date"`
	TotalPlayers  int32   `json:"total_players"`
	Limit         int32   `json:"limit"`
	Offset        int32   `json:"offset"`
	Entries       []Entry `json:"entries"`
}

// Service queries daily leaderboard standings.
type Service struct {
	q *sqlcgen.Queries
}

func NewService(q *sqlcgen.Queries) *Service {
	return &Service{q: q}
}

func (s *Service) GetDaily(ctx context.Context, date time.Time, limit, offset int32) (Page, error) {
	utcDate := time.Date(date.UTC().Year(), date.UTC().Month(), date.UTC().Day(), 0, 0, 0, 0, time.UTC)

	if limit <= 0 {
		limit = DefaultLimit
	}
	if limit > MaxLimit {
		limit = MaxLimit
	}
	if offset < 0 {
		offset = 0
	}

	total, err := s.q.CountDailyLeaderboardPlayers(ctx, utcDate)
	if err != nil {
		return Page{}, fmt.Errorf("count leaderboard players: %w", err)
	}

	rows, err := s.q.GetDailyLeaderboard(ctx, sqlcgen.GetDailyLeaderboardParams{
		ChallengeDate: utcDate,
		Limit:         limit,
		Offset:        offset,
	})
	if err != nil {
		return Page{}, fmt.Errorf("get daily leaderboard: %w", err)
	}

	entries := make([]Entry, 0, len(rows))
	for _, r := range rows {
		displayName := "Anonymous Mind"
		isAnon := true
		if r.DisplayName != nil && *r.DisplayName != "" {
			displayName = *r.DisplayName
			isAnon = false
		}
		var completedAt *time.Time
		if r.CompletedAt.Valid {
			t := r.CompletedAt.Time
			completedAt = &t
		}
		entries = append(entries, Entry{
			Rank:            r.Rank,
			PlayerID:        r.PlayerID,
			DisplayName:     displayName,
			IsAnonymous:     isAnon,
			AttemptID:       r.AttemptID,
			AttemptNumber:   r.AttemptNumber,
			TotalScore:      r.TotalScore,
			TotalDurationMs: r.TotalDurationMs,
			CompletedAt:     completedAt,
		})
	}

	return Page{
		ChallengeDate: utcDate.Format("2006-01-02"),
		TotalPlayers:  total,
		Limit:         limit,
		Offset:        offset,
		Entries:       entries,
	}, nil
}
