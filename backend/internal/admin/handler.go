package admin

import (
	"crypto/subtle"
	"errors"
	"net/http"
	"strings"
	"time"

	"github.com/dailymind/backend/internal/challenges"
	"github.com/dailymind/backend/internal/httpapi"
	"github.com/dailymind/backend/internal/identity"
	"github.com/go-chi/chi/v5"
	"github.com/google/uuid"
)

const AdminKeyHeader = "X-Admin-Key"

type Handler struct {
	service       *Service
	challengesSvc *challenges.Service
	identitySvc   *identity.Service
	apiKey        string
}

func NewHandler(service *Service, challengesSvc *challenges.Service, identitySvc *identity.Service, apiKey string) *Handler {
	return &Handler{
		service:       service,
		challengesSvc: challengesSvc,
		identitySvc:   identitySvc,
		apiKey:        apiKey,
	}
}

func (h *Handler) RequireAdminKey(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if h.apiKey == "" {
			httpapi.WriteError(w, r, http.StatusServiceUnavailable, "admin_disabled", "Admin API key is not configured.")
			return
		}
		provided := r.Header.Get(AdminKeyHeader)
		if subtle.ConstantTimeCompare([]byte(provided), []byte(h.apiKey)) != 1 {
			httpapi.WriteError(w, r, http.StatusUnauthorized, "unauthorized", "Valid X-Admin-Key header is required.")
			return
		}
		next.ServeHTTP(w, r)
	})
}

func (h *Handler) GetSummary(w http.ResponseWriter, r *http.Request) {
	summary, err := h.service.GetSummary(r.Context())
	if err != nil {
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to load admin summary.")
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, summary)
}

type generateChallengesRequest struct {
	StartDate string `json:"start_date"`
	Days      int    `json:"days"`
	Publish   bool   `json:"publish"`
}

func (h *Handler) GenerateUpcomingChallenges(w http.ResponseWriter, r *http.Request) {
	var req generateChallengesRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	start := challenges.NormalizeUTCDate(time.Now().UTC())
	if strings.TrimSpace(req.StartDate) != "" {
		parsed, err := time.Parse("2006-01-02", req.StartDate)
		if err != nil {
			httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "start_date must use YYYY-MM-DD format (UTC).")
			return
		}
		start = challenges.NormalizeUTCDate(parsed)
	}

	days := req.Days
	if days <= 0 {
		days = 1
	}
	if days > 30 {
		days = 30
	}

	generated := make([]challenges.DailyChallenge, 0, days)
	for i := 0; i < days; i++ {
		target := start.AddDate(0, 0, i)
		ch, err := h.challengesSvc.GenerateChallenge(r.Context(), target, req.Publish)
		if err != nil {
			httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", err.Error())
			return
		}
		generated = append(generated, ch)
	}

	httpapi.WriteJSON(w, r, http.StatusCreated, map[string]any{
		"generated": generated,
		"count":     len(generated),
	})
}

func (h *Handler) PublishChallenge(w http.ResponseWriter, r *http.Request) {
	rawDate := strings.TrimSpace(chi.URLParam(r, "date"))
	parsed, err := time.Parse("2006-01-02", rawDate)
	if err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "date must use YYYY-MM-DD format (UTC).")
		return
	}

	ch, err := h.challengesSvc.PublishChallenge(r.Context(), parsed)
	if err != nil {
		if errors.Is(err, challenges.ErrChallengeLocked) {
			httpapi.WriteError(w, r, http.StatusConflict, "challenge_locked", err.Error())
			return
		}
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", err.Error())
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, ch)
}

type moderateDisplayNameRequest struct {
	DisplayName *string `json:"display_name"`
}

// ModerateDisplayName allows admins to clear or replace an inappropriate display name.
func (h *Handler) ModerateDisplayName(w http.ResponseWriter, r *http.Request) {
	id, err := uuid.Parse(strings.TrimSpace(chi.URLParam(r, "id")))
	if err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_id", "id must be a valid UUID.")
		return
	}
	var req moderateDisplayNameRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}
	updated, err := h.identitySvc.UpdateDisplayName(r.Context(), id, req.DisplayName)
	if err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "moderation_failed", err.Error())
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, updated)
}
