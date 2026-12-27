package admin

import (
	"context"
	"fmt"

	"github.com/dailymind/backend/internal/database/sqlcgen"
)

// PlatformSummary contains high-level operational counters.
type PlatformSummary struct {
	TotalPlayers           int64 `json:"total_players"`
	TotalMiniGames         int64 `json:"total_mini_games"`
	TotalDailyChallenges   int64 `json:"total_daily_challenges"`
	TotalCompletedAttempts int64 `json:"total_completed_attempts"`
}

// Service provides operational visibility for Daily Mind.
type Service struct {
	q *sqlcgen.Queries
}

func NewService(q *sqlcgen.Queries) *Service {
	return &Service{q: q}
}

func (s *Service) GetSummary(ctx context.Context) (PlatformSummary, error) {
	row, err := s.q.GetPlatformSummary(ctx)
	if err != nil {
		return PlatformSummary{}, fmt.Errorf("get platform summary: %w", err)
	}
	return PlatformSummary{
		TotalPlayers:           row.TotalPlayers,
		TotalMiniGames:         row.TotalMiniGames,
		TotalDailyChallenges:   row.TotalDailyChallenges,
		TotalCompletedAttempts: row.TotalCompletedAttempts,
	}, nil
}
