package gameplay

import (
	"encoding/json"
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

type Handler struct {
	service     *Service
	identitySvc *identity.Service
}

func NewHandler(service *Service, identitySvc *identity.Service) *Handler {
	return &Handler{
		service:     service,
		identitySvc: identitySvc,
	}
}

type submitResultRequest struct {
	GameID     string          `json:"game_id"`
	Score      int16           `json:"score"`
	DurationMs int32           `json:"duration_ms"`
	Metadata   json.RawMessage `json:"metadata"`
}

// ListAttempts returns all attempts for the calling installation on a UTC date.
func (h *Handler) ListAttempts(w http.ResponseWriter, r *http.Request) {
	player, ok := h.resolvePlayer(w, r)
	if !ok {
		return
	}

	targetDate, ok := parseOptionalDate(w, r)
	if !ok {
		return
	}

	attempts, err := h.service.ListAttemptsForDate(r.Context(), player.ID, targetDate)
	if err != nil {
		writeGameplayError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, map[string]any{
		"challenge_date":     targetDate.Format("2006-01-02"),
		"max_attempts":       challenges.MaxAttempts,
		"attempts_used":      len(attempts),
		"attempts_remaining": max(0, challenges.MaxAttempts-len(attempts)),
		"attempts":           attempts,
	})
}

// StartAttempt begins a new daily attempt if the player has fewer than 3 for that day.
func (h *Handler) StartAttempt(w http.ResponseWriter, r *http.Request) {
	player, ok := h.resolvePlayer(w, r)
	if !ok {
		return
	}

	attempt, err := h.service.StartAttempt(r.Context(), player.ID, time.Now().UTC())
	if err != nil {
		writeGameplayError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusCreated, attempt)
}

// SubmitResult records a single mini-game result (0..20 points) inside an in-progress attempt.
func (h *Handler) SubmitResult(w http.ResponseWriter, r *http.Request) {
	player, ok := h.resolvePlayer(w, r)
	if !ok {
		return
	}

	attemptID, err := uuid.Parse(chi.URLParam(r, "attemptID"))
	if err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_attempt_id", "attemptID must be a valid UUID.")
		return
	}

	var req submitResultRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	result, err := h.service.SubmitGameResult(
		r.Context(),
		player.ID,
		attemptID,
		strings.TrimSpace(req.GameID),
		req.Score,
		req.DurationMs,
		req.Metadata,
	)
	if err != nil {
		writeGameplayError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, result)
}

// CompleteAttempt validates all 5 game results and finalizes the attempt score (0..100).
func (h *Handler) CompleteAttempt(w http.ResponseWriter, r *http.Request) {
	player, ok := h.resolvePlayer(w, r)
	if !ok {
		return
	}

	attemptID, err := uuid.Parse(chi.URLParam(r, "attemptID"))
	if err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_attempt_id", "attemptID must be a valid UUID.")
		return
	}

	attempt, err := h.service.CompleteAttempt(r.Context(), player.ID, attemptID)
	if err != nil {
		writeGameplayError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, attempt)
}

func (h *Handler) resolvePlayer(w http.ResponseWriter, r *http.Request) (identity.Player, bool) {
	installationID := strings.TrimSpace(r.Header.Get(identity.InstallationHeader))
	if installationID == "" {
		httpapi.WriteError(w, r, http.StatusBadRequest, "missing_installation_id", "Header X-Installation-ID is required.")
		return identity.Player{}, false
	}

	player, err := h.identitySvc.GetByInstallationID(r.Context(), installationID)
	if err != nil {
		if errors.Is(err, identity.ErrPlayerNotFound) {
			httpapi.WriteError(w, r, http.StatusNotFound, "player_not_found", "Register the installation identity first.")
			return identity.Player{}, false
		}
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_installation_id", err.Error())
		return identity.Player{}, false
	}

	return player, true
}

func parseOptionalDate(w http.ResponseWriter, r *http.Request) (time.Time, bool) {
	raw := strings.TrimSpace(r.URL.Query().Get("date"))
	if raw == "" {
		return time.Now().UTC(), true
	}
	parsed, err := time.Parse("2006-01-02", raw)
	if err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "Query parameter 'date' must use YYYY-MM-DD format.")
		return time.Time{}, false
	}
	return parsed.UTC(), true
}

func writeGameplayError(w http.ResponseWriter, r *http.Request, err error) {
	switch {
	case errors.Is(err, ErrAttemptLimitReached):
		httpapi.WriteError(w, r, http.StatusConflict, "attempt_limit_reached", err.Error())
	case errors.Is(err, ErrAttemptNotFound):
		httpapi.WriteError(w, r, http.StatusNotFound, "attempt_not_found", err.Error())
	case errors.Is(err, ErrAttemptForbidden):
		httpapi.WriteError(w, r, http.StatusForbidden, "attempt_forbidden", err.Error())
	case errors.Is(err, ErrAttemptClosed),
		errors.Is(err, ErrIncompleteAttempt):
		httpapi.WriteError(w, r, http.StatusConflict, "invalid_attempt_state", err.Error())
	case errors.Is(err, ErrGameNotInChallenge),
		errors.Is(err, ErrInvalidScore),
		errors.Is(err, ErrInvalidDuration):
		httpapi.WriteError(w, r, http.StatusBadRequest, "validation_error", err.Error())
	default:
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to process gameplay request.")
	}
}
