package admindash

import (
	"crypto/subtle"
	"embed"
	"encoding/csv"
	"fmt"
	"html/template"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/dailymind/backend/internal/challenges"
	"github.com/dailymind/backend/internal/identity"
	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
)

//go:embed templates/*.html
var templateFS embed.FS

const sessionCookieName = "dm_admin_session"

type Handler struct {
	service       *Service
	challengesSvc *challenges.Service
	identitySvc   *identity.Service
	adminSecret   string
	isProd        bool
	templates     map[string]*template.Template
}

func NewHandler(
	service *Service,
	challengesSvc *challenges.Service,
	identitySvc *identity.Service,
	adminSecret string,
	isProd bool,
) *Handler {
	parse := func(page string) *template.Template {
		return template.Must(template.ParseFS(templateFS, "templates/layout.html", "templates/"+page))
	}
	return &Handler{
		service:       service,
		challengesSvc: challengesSvc,
		identitySvc:   identitySvc,
		adminSecret:   adminSecret,
		isProd:        isProd,
		templates: map[string]*template.Template{
			"login":      template.Must(template.ParseFS(templateFS, "templates/login.html")),
			"overview":   parse("overview.html"),
			"challenges": parse("challenges.html"),
			"moderation": parse("moderation.html"),
		},
	}
}

func (h *Handler) RequireSession(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if h.adminSecret == "" {
			http.Error(w, "Admin dashboard disabled: ADMIN_API_KEY is not configured.", http.StatusServiceUnavailable)
			return
		}
		cookie, err := r.Cookie(sessionCookieName)
		if err != nil || !h.service.ValidateSession(r.Context(), cookie.Value) {
			http.Redirect(w, r, "/admin/login", http.StatusSeeOther)
			return
		}
		// Same-origin CSRF check for cookie-authenticated state-changing requests.
		if r.Method == http.MethodPost || r.Method == http.MethodPut || r.Method == http.MethodPatch || r.Method == http.MethodDelete {
			if !isSameOrigin(r) {
				http.Error(w, "Cross-origin admin request blocked (CSRF protection).", http.StatusForbidden)
				return
			}
		}
		next.ServeHTTP(w, r)
	})
}

func isSameOrigin(r *http.Request) bool {
	origin := strings.TrimSpace(r.Header.Get("Origin"))
	if origin != "" {
		if u, err := url.Parse(origin); err == nil {
			return strings.EqualFold(u.Host, r.Host)
		}
		return false
	}
	referer := strings.TrimSpace(r.Header.Get("Referer"))
	if referer != "" {
		if u, err := url.Parse(referer); err == nil {
			return strings.EqualFold(u.Host, r.Host)
		}
		return false
	}
	return true
}

func (h *Handler) LoginPage(w http.ResponseWriter, r *http.Request) {
	_ = h.templates["login"].Execute(w, map[string]any{"Error": ""})
}

func (h *Handler) LoginSubmit(w http.ResponseWriter, r *http.Request) {
	if h.adminSecret == "" {
		http.Error(w, "Admin secret not configured.", http.StatusServiceUnavailable)
		return
	}
	secret := strings.TrimSpace(r.FormValue("secret"))
	if subtle.ConstantTimeCompare([]byte(secret), []byte(h.adminSecret)) != 1 {
		w.WriteHeader(http.StatusUnauthorized)
		_ = h.templates["login"].Execute(w, map[string]any{"Error": "Invalid admin secret."})
		return
	}

	token, err := h.service.CreateSession(r.Context(), "admin", 12*time.Hour)
	if err != nil {
		http.Error(w, "Failed to create session.", http.StatusInternalServerError)
		return
	}

	http.SetCookie(w, &http.Cookie{
		Name:     sessionCookieName,
		Value:    token,
		Path:     "/admin",
		HttpOnly: true,
		Secure:   h.isProd,
		SameSite: http.SameSiteLaxMode,
		MaxAge:   43200,
	})
	http.Redirect(w, r, "/admin", http.StatusSeeOther)
}

func (h *Handler) Logout(w http.ResponseWriter, r *http.Request) {
	if cookie, err := r.Cookie(sessionCookieName); err == nil {
		h.service.RevokeSession(r.Context(), cookie.Value)
	}
	http.SetCookie(w, &http.Cookie{
		Name:     sessionCookieName,
		Value:    "",
		Path:     "/admin",
		HttpOnly: true,
		MaxAge:   -1,
	})
	http.Redirect(w, r, "/admin/login", http.StatusSeeOther)
}

func (h *Handler) Overview(w http.ResponseWriter, r *http.Request) {
	from, to := parseRange(r)
	metrics, err := h.service.GetOverview(r.Context(), from, to)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	_ = h.templates["overview"].ExecuteTemplate(w, "layout", map[string]any{
		"Nav":     "overview",
		"Metrics": metrics,
	})
}

func (h *Handler) ExportCSV(w http.ResponseWriter, r *http.Request) {
	from, to := parseRange(r)
	m, err := h.service.GetOverview(r.Context(), from, to)
	if err != nil {
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}
	w.Header().Set("Content-Type", "text/csv; charset=utf-8")
	w.Header().Set("Content-Disposition", fmt.Sprintf(`attachment; filename="daily-mind-metrics-%s-to-%s.csv"`, m.FromDate, m.ToDate))
	cw := csv.NewWriter(w)
	_ = cw.Write([]string{"metric", "value"})
	rows := [][]string{
		{"from_date", m.FromDate},
		{"to_date", m.ToDate},
		{"total_installations", fmt.Sprint(m.TotalInstallations)},
		{"dau_installations", fmt.Sprint(m.DAU)},
		{"wau_installations", fmt.Sprint(m.WAU)},
		{"mau_installations", fmt.Sprint(m.MAU)},
		{"returning_installations", fmt.Sprint(m.ReturningInst)},
		{"games_played", fmt.Sprint(m.TotalGamesPlayed)},
		{"challenges_started", fmt.Sprint(m.ChallengesStarted)},
		{"challenges_completed", fmt.Sprint(m.ChallengesCompleted)},
		{"attempts_started", fmt.Sprint(m.AttemptsStarted)},
		{"attempts_completed", fmt.Sprint(m.AttemptsCompleted)},
		{"avg_score", fmt.Sprintf("%.2f", m.AvgScore)},
		{"avg_attempts_per_installation", fmt.Sprintf("%.2f", m.AvgAttemptsPerInst)},
		{"completion_rate_pct", fmt.Sprintf("%.2f", m.CompletionRate)},
		{"abandonment_rate_pct", fmt.Sprintf("%.2f", m.AbandonmentRate)},
		{"offline_submissions", fmt.Sprint(m.OfflineSubmissions)},
		{"sync_failures", fmt.Sprint(m.SyncFailures)},
		{"day1_retention_pct", fmt.Sprintf("%.2f", m.Day1Retention)},
		{"day7_retention_pct", fmt.Sprintf("%.2f", m.Day7Retention)},
		{"day30_retention_pct", fmt.Sprintf("%.2f", m.Day30Retention)},
	}
	for _, row := range rows {
		_ = cw.Write(row)
	}
	cw.Flush()
}

func (h *Handler) ChallengesPage(w http.ResponseWriter, r *http.Request) {
	games, _ := h.challengesSvc.ListGames(r.Context())
	list, _ := h.service.ListChallengesWindow(r.Context())
	_ = h.templates["challenges"].ExecuteTemplate(w, "layout", map[string]any{
		"Nav":        "challenges",
		"Games":      games,
		"Challenges": list,
		"Message":    r.URL.Query().Get("msg"),
	})
}

func (h *Handler) SaveChallengeDraft(w http.ResponseWriter, r *http.Request) {
	rawDate := strings.TrimSpace(r.FormValue("challenge_date"))
	parsed, err := time.Parse("2006-01-02", rawDate)
	if err != nil {
		http.Redirect(w, r, "/admin/challenges?msg=Invalid+UTC+date", http.StatusSeeOther)
		return
	}
	var ids []uuid.UUID
	for i := 1; i <= 5; i++ {
		gid, err := uuid.Parse(r.FormValue(fmt.Sprintf("game_%d", i)))
		if err != nil {
			http.Redirect(w, r, "/admin/challenges?msg=Select+5+valid+games", http.StatusSeeOther)
			return
		}
		ids = append(ids, gid)
	}
	if err := h.service.SaveManualDraftSchedule(r.Context(), "admin", parsed, ids); err != nil {
		http.Redirect(w, r, "/admin/challenges?msg="+err.Error(), http.StatusSeeOther)
		return
	}
	http.Redirect(w, r, "/admin/challenges?msg=Draft+saved", http.StatusSeeOther)
}

func (h *Handler) PublishChallengeAction(w http.ResponseWriter, r *http.Request) {
	rawDate := chi.URLParam(r, "date")
	parsed, err := time.Parse("2006-01-02", rawDate)
	if err != nil {
		http.Redirect(w, r, "/admin/challenges?msg=Invalid+date", http.StatusSeeOther)
		return
	}
	if _, err := h.challengesSvc.PublishChallenge(r.Context(), parsed); err != nil {
		http.Redirect(w, r, "/admin/challenges?msg="+err.Error(), http.StatusSeeOther)
		return
	}
	h.service.LogAudit(r.Context(), "admin", "challenge_published", "daily_challenge", rawDate, nil)
	http.Redirect(w, r, "/admin/challenges?msg=Published", http.StatusSeeOther)
}

func (h *Handler) GenerateUpcomingAction(w http.ResponseWriter, r *http.Request) {
	start := challenges.NormalizeUTCDate(time.Now().UTC()).AddDate(0, 0, 1)
	for i := 0; i < 7; i++ {
		_, _ = h.challengesSvc.GenerateChallenge(r.Context(), start.AddDate(0, 0, i), false)
	}
	h.service.LogAudit(r.Context(), "admin", "challenges_generated", "daily_challenge", "next_7_days", nil)
	http.Redirect(w, r, "/admin/challenges?msg=Generated+next+7+days", http.StatusSeeOther)
}

func (h *Handler) ModerationPage(w http.ResponseWriter, r *http.Request) {
	items, _ := h.service.ListModerationItems(r.Context())
	logs, _ := h.service.ListAuditLogs(r.Context())
	_ = h.templates["moderation"].ExecuteTemplate(w, "layout", map[string]any{
		"Nav":     "moderation",
		"Items":   items,
		"Logs":    logs,
		"Message": r.URL.Query().Get("msg"),
	})
}

func (h *Handler) ToggleHideEntry(w http.ResponseWriter, r *http.Request) {
	attemptID, err := uuid.Parse(r.FormValue("attempt_id"))
	if err != nil {
		http.Redirect(w, r, "/admin/moderation?msg=Invalid+attempt+ID", http.StatusSeeOther)
		return
	}
	hidden := r.FormValue("hidden") == "true"
	reason := strings.TrimSpace(r.FormValue("reason"))
	_ = h.service.SetLeaderboardHidden(r.Context(), "admin", attemptID, hidden, reason)
	http.Redirect(w, r, "/admin/moderation?msg=Updated+leaderboard+entry", http.StatusSeeOther)
}

func (h *Handler) ClearDisplayName(w http.ResponseWriter, r *http.Request) {
	instID, err := uuid.Parse(r.FormValue("installation_id"))
	if err != nil {
		http.Redirect(w, r, "/admin/moderation?msg=Invalid+installation+ID", http.StatusSeeOther)
		return
	}
	_, _ = h.identitySvc.UpdateDisplayName(r.Context(), instID, nil)
	h.service.LogAudit(r.Context(), "admin", "display_name_cleared", "installation", instID.String(), nil)
	http.Redirect(w, r, "/admin/moderation?msg=Display+name+cleared", http.StatusSeeOther)
}

func parseRange(r *http.Request) (time.Time, time.Time) {
	to := challenges.NormalizeUTCDate(time.Now().UTC())
	from := to.AddDate(0, 0, -29)
	if raw := strings.TrimSpace(r.URL.Query().Get("from")); raw != "" {
		if t, err := time.Parse("2006-01-02", raw); err == nil {
			from = t.UTC()
		}
	}
	if raw := strings.TrimSpace(r.URL.Query().Get("to")); raw != "" {
		if t, err := time.Parse("2006-01-02", raw); err == nil {
			to = t.UTC()
		}
	}
	return from, to
}
