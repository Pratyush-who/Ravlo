package admindash

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/base64"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"time"

	"github.com/dailymind/backend/internal/challenges"
	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"
)

type OverviewMetrics struct {
	FromDate            string
	ToDate              string
	TotalInstallations  int64
	DAU                 int64
	WAU                 int64
	MAU                 int64
	ReturningInst       int64
	TotalGamesPlayed    int64
	ChallengesStarted   int64
	ChallengesCompleted int64
	AttemptsStarted     int64
	AttemptsCompleted   int64
	AvgScore            float64
	AvgAttemptsPerInst  float64
	CompletionRate      float64
	AbandonmentRate     float64
	OfflineSubmissions  int64
	SyncFailures        int64
	Day1Retention       float64
	Day7Retention       float64
	Day30Retention      float64
	GamesByType         []GameStat
	Platforms           []LabelCount
	ShareChannels       []LabelCount
	ScoreBuckets        []LabelCount
}

type GameStat struct {
	Name   string
	Slug   string
	Plays  int64
	AvgPts float64
}

type LabelCount struct {
	Label string
	Count int64
}

type ModerationItem struct {
	AttemptID        uuid.UUID
	ChallengeDate    string
	DisplayName      string
	InstallationID   uuid.UUID
	TotalScore       int16
	ValidationStatus string
	Flags            string
	IsHidden         bool
}

type AuditLogRow struct {
	Actor      string
	Action     string
	TargetType string
	TargetID   string
	Details    string
	CreatedAt  string
}

type Service struct {
	pool          *pgxpool.Pool
	challengesSvc *challenges.Service
}

func NewService(pool *pgxpool.Pool, challengesSvc *challenges.Service) *Service {
	return &Service{pool: pool, challengesSvc: challengesSvc}
}

func (s *Service) CreateSession(ctx context.Context, actor string, ttl time.Duration) (string, error) {
	buf := make([]byte, 32)
	if _, err := rand.Read(buf); err != nil {
		return "", err
	}
	raw := base64.RawURLEncoding.EncodeToString(buf)
	sum := sha256.Sum256([]byte(raw))
	hash := hex.EncodeToString(sum[:])

	_, err := s.pool.Exec(ctx,
		`INSERT INTO admin_sessions (token_hash, actor, expires_at) VALUES ($1, $2, $3)`,
		hash, actor, time.Now().UTC().Add(ttl),
	)
	return raw, err
}

func (s *Service) ValidateSession(ctx context.Context, raw string) bool {
	if raw == "" {
		return false
	}
	sum := sha256.Sum256([]byte(raw))
	hash := hex.EncodeToString(sum[:])
	var exists bool
	err := s.pool.QueryRow(ctx,
		`SELECT EXISTS(SELECT 1 FROM admin_sessions WHERE token_hash = $1 AND expires_at > NOW())`,
		hash,
	).Scan(&exists)
	return err == nil && exists
}

func (s *Service) RevokeSession(ctx context.Context, raw string) {
	if raw == "" {
		return
	}
	sum := sha256.Sum256([]byte(raw))
	hash := hex.EncodeToString(sum[:])
	_, _ = s.pool.Exec(ctx, `DELETE FROM admin_sessions WHERE token_hash = $1`, hash)
}

func (s *Service) LogAudit(ctx context.Context, actor, action, targetType, targetID string, details map[string]any) {
	b, _ := json.Marshal(details)
	_, _ = s.pool.Exec(ctx,
		`INSERT INTO admin_audit_logs (actor, action, target_type, target_id, details) VALUES ($1, $2, $3, $4, $5)`,
		actor, action, targetType, targetID, b,
	)
}

func (s *Service) GetOverview(ctx context.Context, fromDate, toDate time.Time) (OverviewMetrics, error) {
	from := challenges.NormalizeUTCDate(fromDate)
	to := challenges.NormalizeUTCDate(toDate).Add(24 * time.Hour)

	m := OverviewMetrics{
		FromDate: from.Format("2006-01-02"),
		ToDate:   challenges.NormalizeUTCDate(toDate).Format("2006-01-02"),
	}

	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM installations`).Scan(&m.TotalInstallations)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM installations WHERE last_seen_at >= NOW() - INTERVAL '1 day'`).Scan(&m.DAU)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM installations WHERE last_seen_at >= NOW() - INTERVAL '7 days'`).Scan(&m.WAU)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM installations WHERE last_seen_at >= NOW() - INTERVAL '30 days'`).Scan(&m.MAU)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM installations WHERE last_seen_at > created_at + INTERVAL '1 day'`).Scan(&m.ReturningInst)

	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM game_results WHERE created_at >= $1 AND created_at < $2`, from, to).Scan(&m.TotalGamesPlayed)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM attempts WHERE created_at >= $1 AND created_at < $2`, from, to).Scan(&m.AttemptsStarted)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM attempts WHERE status IN ('completed','flagged') AND created_at >= $1 AND created_at < $2`, from, to).Scan(&m.AttemptsCompleted)
	_ = s.pool.QueryRow(ctx, `SELECT COALESCE(AVG(total_score), 0) FROM attempts WHERE status = 'completed' AND validation_status = 'accepted' AND created_at >= $1 AND created_at < $2`, from, to).Scan(&m.AvgScore)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(DISTINCT daily_challenge_id || ':' || installation_id) FROM attempts WHERE created_at >= $1 AND created_at < $2`, from, to).Scan(&m.ChallengesStarted)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(DISTINCT daily_challenge_id || ':' || installation_id) FROM attempts WHERE status IN ('completed','flagged') AND created_at >= $1 AND created_at < $2`, from, to).Scan(&m.ChallengesCompleted)

	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM analytics_events WHERE event_name = 'offline_attempt_completed' AND occurred_at >= $1 AND occurred_at < $2`, from, to).Scan(&m.OfflineSubmissions)
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(*) FROM analytics_events WHERE event_name = 'sync_failed' AND occurred_at >= $1 AND occurred_at < $2`, from, to).Scan(&m.SyncFailures)

	if m.AttemptsStarted > 0 {
		m.CompletionRate = float64(m.AttemptsCompleted) * 100.0 / float64(m.AttemptsStarted)
		m.AbandonmentRate = 100.0 - m.CompletionRate
	}
	var distinctPlayers int64
	_ = s.pool.QueryRow(ctx, `SELECT COUNT(DISTINCT installation_id) FROM attempts WHERE created_at >= $1 AND created_at < $2`, from, to).Scan(&distinctPlayers)
	if distinctPlayers > 0 {
		m.AvgAttemptsPerInst = float64(m.AttemptsStarted) / float64(distinctPlayers)
	}

	// Retention cohorts (D1, D7, D30) by installation_id
	m.Day1Retention = s.retentionPct(ctx, 1)
	m.Day7Retention = s.retentionPct(ctx, 7)
	m.Day30Retention = s.retentionPct(ctx, 30)

	// Games by type
	if rows, err := s.pool.Query(ctx, `
		SELECT g.name, g.slug, COUNT(gr.id) AS plays, COALESCE(AVG(gr.score), 0) AS avg_pts
		FROM games g
		LEFT JOIN game_results gr ON gr.game_id = g.id AND gr.created_at >= $1 AND gr.created_at < $2
		GROUP BY g.id, g.name, g.slug, g.sort_order
		ORDER BY plays DESC, g.sort_order ASC
	`, from, to); err == nil {
		defer rows.Close()
		for rows.Next() {
			var gs GameStat
			_ = rows.Scan(&gs.Name, &gs.Slug, &gs.Plays, &gs.AvgPts)
			m.GamesByType = append(m.GamesByType, gs)
		}
	}

	// Platform breakdown
	if rows, err := s.pool.Query(ctx, `SELECT platform, COUNT(*) FROM installations GROUP BY platform ORDER BY COUNT(*) DESC`); err == nil {
		defer rows.Close()
		for rows.Next() {
			var lc LabelCount
			_ = rows.Scan(&lc.Label, &lc.Count)
			m.Platforms = append(m.Platforms, lc)
		}
	}

	// Share initiations by channel
	if rows, err := s.pool.Query(ctx, `
		SELECT COALESCE(properties->>'channel', 'sheet_opened'), COUNT(*)
		FROM analytics_events
		WHERE event_name IN ('share_initiated', 'share_channel_selected')
		  AND occurred_at >= $1 AND occurred_at < $2
		GROUP BY 1 ORDER BY 2 DESC
	`, from, to); err == nil {
		defer rows.Close()
		for rows.Next() {
			var lc LabelCount
			_ = rows.Scan(&lc.Label, &lc.Count)
			m.ShareChannels = append(m.ShareChannels, lc)
		}
	}

	// Score distribution buckets
	if rows, err := s.pool.Query(ctx, `
		SELECT
			CASE
				WHEN total_score >= 90 THEN '90-100'
				WHEN total_score >= 75 THEN '75-89'
				WHEN total_score >= 50 THEN '50-74'
				ELSE '0-49'
			END AS bucket,
			COUNT(*)
		FROM attempts
		WHERE status IN ('completed','flagged') AND created_at >= $1 AND created_at < $2
		GROUP BY 1 ORDER BY 1 DESC
	`, from, to); err == nil {
		defer rows.Close()
		for rows.Next() {
			var lc LabelCount
			_ = rows.Scan(&lc.Label, &lc.Count)
			m.ScoreBuckets = append(m.ScoreBuckets, lc)
		}
	}

	return m, nil
}

func (s *Service) retentionPct(ctx context.Context, days int) float64 {
	var total, retained int64
	_ = s.pool.QueryRow(ctx,
		`SELECT COUNT(*) FROM installations WHERE created_at <= NOW() - ($1::int * INTERVAL '1 day')`,
		days,
	).Scan(&total)
	if total == 0 {
		return 0
	}
	_ = s.pool.QueryRow(ctx,
		`SELECT COUNT(*) FROM installations WHERE created_at <= NOW() - ($1::int * INTERVAL '1 day') AND last_seen_at >= created_at + ($1::int * INTERVAL '1 day')`,
		days,
	).Scan(&retained)
	return float64(retained) * 100.0 / float64(total)
}

func (s *Service) ListModerationItems(ctx context.Context) ([]ModerationItem, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT a.id, dc.challenge_date, COALESCE(i.display_name, 'Anonymous Mind'), a.installation_id,
		       a.total_score, a.validation_status, a.validation_flags::text, COALESCE(le.is_hidden, FALSE)
		FROM attempts a
		INNER JOIN daily_challenges dc ON dc.id = a.daily_challenge_id
		INNER JOIN installations i ON i.id = a.installation_id
		LEFT JOIN leaderboard_entries le ON le.attempt_id = a.id
		WHERE a.validation_status IN ('flagged', 'rejected') OR COALESCE(le.is_hidden, FALSE) = TRUE
		ORDER BY a.created_at DESC
		LIMIT 50
	`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var out []ModerationItem
	for rows.Next() {
		var item ModerationItem
		var d time.Time
		if err := rows.Scan(
			&item.AttemptID, &d, &item.DisplayName, &item.InstallationID,
			&item.TotalScore, &item.ValidationStatus, &item.Flags, &item.IsHidden,
		); err == nil {
			item.ChallengeDate = d.UTC().Format("2006-01-02")
			out = append(out, item)
		}
	}
	return out, nil
}

func (s *Service) SetLeaderboardHidden(ctx context.Context, actor string, attemptID uuid.UUID, hidden bool, reason string) error {
	tag, err := s.pool.Exec(ctx,
		`UPDATE leaderboard_entries SET is_hidden = $2, hidden_reason = $3, updated_at = NOW() WHERE attempt_id = $1`,
		attemptID, hidden, reason,
	)
	if err != nil {
		return err
	}
	if tag.RowsAffected() == 0 {
		return errors.New("leaderboard entry not found for attempt")
	}
	action := "leaderboard_hide"
	if !hidden {
		action = "leaderboard_unhide"
	}
	s.LogAudit(ctx, actor, action, "attempt", attemptID.String(), map[string]any{"reason": reason})
	return nil
}

func (s *Service) ListAuditLogs(ctx context.Context) ([]AuditLogRow, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT actor, action, target_type, target_id, details::text, created_at
		FROM admin_audit_logs
		ORDER BY created_at DESC
		LIMIT 40
	`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var out []AuditLogRow
	for rows.Next() {
		var r AuditLogRow
		var t time.Time
		if err := rows.Scan(&r.Actor, &r.Action, &r.TargetType, &r.TargetID, &r.Details, &t); err == nil {
			r.CreatedAt = t.UTC().Format("2006-01-02 15:04 UTC")
			out = append(out, r)
		}
	}
	return out, nil
}

func (s *Service) ListChallengesWindow(ctx context.Context) ([]challenges.DailyChallenge, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT challenge_date FROM daily_challenges
		ORDER BY challenge_date DESC
		LIMIT 21
	`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var dates []time.Time
	for rows.Next() {
		var d time.Time
		if err := rows.Scan(&d); err == nil {
			dates = append(dates, d)
		}
	}
	out := make([]challenges.DailyChallenge, 0, len(dates))
	for _, d := range dates {
		ch, err := s.challengesSvc.GetByDate(ctx, d)
		if err == nil {
			out = append(out, ch)
		}
	}
	return out, nil
}

// SaveManualDraftSchedule creates or replaces a draft future challenge with 5 distinct games.
// Locked or already-played challenges are strictly immutable.
func (s *Service) SaveManualDraftSchedule(ctx context.Context, actor string, date time.Time, gameIDs []uuid.UUID) error {
	if len(gameIDs) != 5 {
		return errors.New("exactly 5 distinct games are required")
	}
	seen := map[uuid.UUID]bool{}
	for _, id := range gameIDs {
		if seen[id] {
			return errors.New("all 5 games must be distinct")
		}
		seen[id] = true
	}

	utcDate := challenges.NormalizeUTCDate(date)
	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return err
	}
	defer func() { _ = tx.Rollback(ctx) }()

	// Lock by date so concurrent admins cannot create duplicate schedules.
	_, _ = tx.Exec(ctx, `SELECT pg_advisory_xact_lock(hashtextextended($1, 0))`, "schedule:"+utcDate.Format("2006-01-02"))

	var challengeID uuid.UUID
	var status string
	err = tx.QueryRow(ctx, `SELECT id, status FROM daily_challenges WHERE challenge_date = $1 FOR UPDATE`, utcDate).Scan(&challengeID, &status)
	if err == nil && status == "locked" {
		return errors.New("challenge is locked because gameplay has already started")
	}

	if err != nil {
		seed := fmt.Sprintf("manual:%s", utcDate.Format("2006-01-02"))
		err = tx.QueryRow(ctx, `
			INSERT INTO daily_challenges (challenge_date, status, config_version, challenge_seed, total_max_score, max_attempts)
			VALUES ($1, 'draft', 1, $2, 100, 3) RETURNING id
		`, utcDate, seed).Scan(&challengeID)
		if err != nil {
			return err
		}
	} else {
		_, err = tx.Exec(ctx, `DELETE FROM daily_challenge_games WHERE daily_challenge_id = $1`, challengeID)
		if err != nil {
			return err
		}
		_, err = tx.Exec(ctx, `UPDATE daily_challenges SET status = 'draft', updated_at = NOW() WHERE id = $1`, challengeID)
		if err != nil {
			return err
		}
	}

	for idx, gid := range gameIDs {
		gameSeed := fmt.Sprintf("manual-%s-%d", utcDate.Format("2006-01-02"), idx+1)
		if _, err := tx.Exec(ctx, `
			INSERT INTO daily_challenge_games (daily_challenge_id, game_id, position, game_seed, config_version, config)
			SELECT $1, id, $2, $3, config_version, default_config FROM games WHERE id = $4
		`, challengeID, idx+1, gameSeed, gid); err != nil {
			return err
		}
	}

	if err := tx.Commit(ctx); err != nil {
		return err
	}

	s.LogAudit(ctx, actor, "challenge_draft_saved", "daily_challenge", utcDate.Format("2006-01-02"), map[string]any{"games": len(gameIDs)})
	return nil
}
