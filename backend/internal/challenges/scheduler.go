package challenges

import (
	"context"
	"log/slog"
	"time"
)

// RunScheduler keeps today's challenge and the next `daysAhead` UTC days generated
// and published using idempotent, transaction-safe queries. On-demand generation
// remains active if any scheduled execution is missed.
func (s *Service) RunScheduler(ctx context.Context, logger *slog.Logger, interval time.Duration, daysAhead int) {
	if interval <= 0 {
		interval = 6 * time.Hour
	}
	if daysAhead <= 0 {
		daysAhead = 7
	}

	s.ensureUpcoming(ctx, logger, daysAhead)

	ticker := time.NewTicker(interval)
	defer ticker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			s.ensureUpcoming(ctx, logger, daysAhead)
		}
	}
}

func (s *Service) ensureUpcoming(ctx context.Context, logger *slog.Logger, daysAhead int) {
	today := NormalizeUTCDate(time.Now().UTC())
	for i := 0; i <= daysAhead; i++ {
		target := today.AddDate(0, 0, i)
		if _, err := s.GetOrCreatePublished(ctx, target); err != nil {
			logger.Warn("scheduler_challenge_ensure_failed",
				slog.String("date", target.Format("2006-01-02")),
				slog.String("error", err.Error()),
			)
		}
	}
}
