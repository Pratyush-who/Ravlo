package admin

import (
	"context"
	"fmt"

	"github.com/dailymind/backend/internal/database/sqlcgen"
)

type PlatformSummary struct {
	TotalInstallations    int64 `json:"total_installations"`
	TotalGames            int64 `json:"total_games"`
	TotalDailyChallenges  int64 `json:"total_daily_challenges"`
	TotalAcceptedAttempts int64 `json:"total_accepted_attempts"`
	TotalFlaggedAttempts  int64 `json:"total_flagged_attempts"`
}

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
		TotalInstallations:    row.TotalInstallations,
		TotalGames:            row.TotalGames,
		TotalDailyChallenges:  row.TotalDailyChallenges,
		TotalAcceptedAttempts: row.TotalAcceptedAttempts,
		TotalFlaggedAttempts:  row.TotalFlaggedAttempts,
	}, nil
}
