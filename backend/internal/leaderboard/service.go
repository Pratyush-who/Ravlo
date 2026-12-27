package leaderboard

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/dailymind/backend/internal/challenges"
	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5"
)

const (
	DefaultLimit = 50
	MaxLimit     = 100
)

var ErrNotRanked = errors.New("installation has no accepted attempt for this date")

// Entry represents a ranked installation on the daily leaderboard.
// Equal scores share the same rank.
type Entry struct {
	Rank            int32     `json:"rank"`
	InstallationID  uuid.UUID `json:"installation_id"`
	DisplayName     string    `json:"display_name"`
	IsAnonymous     bool      `json:"is_anonymous"`
	AttemptID       uuid.UUID `json:"attempt_id"`
	Score           int16     `json:"score"`
	TotalDurationMs int32     `json:"total_duration_ms"`
	AchievedAt      time.Time `json:"achieved_at"`
}

type Page struct {
	ChallengeDate string  `json:"challenge_date"`
	TotalPlayers  int32   `json:"total_players"`
	Limit         int32   `json:"limit"`
	Offset        int32   `json:"offset"`
	Entries       []Entry `json:"entries"`
}

type RankResponse struct {
	ChallengeDate string `json:"challenge_date"`
	TotalPlayers  int32  `json:"total_players"`
	Entry         *Entry `json:"entry"`
}

type Service struct {
	q *sqlcgen.Queries
}

func NewService(q *sqlcgen.Queries) *Service {
	return &Service{q: q}
}

func (s *Service) GetDaily(ctx context.Context, date time.Time, limit, offset int32) (Page, error) {
	utcDate := challenges.NormalizeUTCDate(date)

	if limit <= 0 {
		limit = DefaultLimit
	}
	if limit > MaxLimit {
		limit = MaxLimit
	}
	if offset < 0 {
		offset = 0
	}

	total, err := s.q.CountDailyLeaderboardEntries(ctx, utcDate)
	if err != nil {
		return Page{}, fmt.Errorf("count leaderboard entries: %w", err)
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
		name, isAnon := formatDisplayName(r.DisplayName)
		entries = append(entries, Entry{
			Rank:            r.Rank,
			InstallationID:  r.InstallationID,
			DisplayName:     name,
			IsAnonymous:     isAnon,
			AttemptID:       r.AttemptID,
			Score:           r.Score,
			TotalDurationMs: r.TotalDurationMs,
			AchievedAt:      r.AchievedAt.UTC(),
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

func (s *Service) GetInstallationRank(ctx context.Context, date time.Time, installationID uuid.UUID) (RankResponse, error) {
	utcDate := challenges.NormalizeUTCDate(date)

	total, err := s.q.CountDailyLeaderboardEntries(ctx, utcDate)
	if err != nil {
		return RankResponse{}, fmt.Errorf("count leaderboard entries: %w", err)
	}

	row, err := s.q.GetInstallationDailyRank(ctx, sqlcgen.GetInstallationDailyRankParams{
		ChallengeDate:  utcDate,
		InstallationID: installationID,
	})
	if err != nil {
		if errors.Is(err, pgx.ErrNoRows) {
			return RankResponse{
				ChallengeDate: utcDate.Format("2006-01-02"),
				TotalPlayers:  total,
				Entry:         nil,
			}, ErrNotRanked
		}
		return RankResponse{}, fmt.Errorf("get installation rank: %w", err)
	}

	name, isAnon := formatDisplayName(row.DisplayName)
	entry := &Entry{
		Rank:            row.Rank,
		InstallationID:  row.InstallationID,
		DisplayName:     name,
		IsAnonymous:     isAnon,
		AttemptID:       row.AttemptID,
		Score:           row.Score,
		TotalDurationMs: row.TotalDurationMs,
		AchievedAt:      row.AchievedAt.UTC(),
	}

	return RankResponse{
		ChallengeDate: utcDate.Format("2006-01-02"),
		TotalPlayers:  total,
		Entry:         entry,
	}, nil
}

func formatDisplayName(raw *string) (string, bool) {
	if raw == nil || *raw == "" {
		return "Anonymous Mind", true
	}
	return *raw, false
}
