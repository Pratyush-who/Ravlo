package gameplay

import (
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/dailymind/backend/internal/httpapi"
	"github.com/dailymind/backend/internal/identity"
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

type startAttemptRequest struct {
	AttemptID      *uuid.UUID `json:"attempt_id"`
	ChallengeDate  string     `json:"challenge_date"`
	IdempotencyKey string     `json:"idempotency_key"`
}

type submitAttemptRequest struct {
	AttemptID           *uuid.UUID        `json:"attempt_id"`
	ChallengeDate       string            `json:"challenge_date"`
	IdempotencyKey      string            `json:"idempotency_key"`
	ClientReportedScore *int16            `json:"client_reported_score"`
	StartedAt           *time.Time        `json:"started_at"`
	Results             []GameResultInput `json:"results"`
}

func (h *Handler) StartAttempt(w http.ResponseWriter, r *http.Request) {
	inst, ok := identity.ResolveInstallation(w, r, h.identitySvc)
	if !ok {
		return
	}

	var req startAttemptRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	targetDate := time.Now().UTC()
	if strings.TrimSpace(req.ChallengeDate) != "" {
		parsed, err := time.Parse("2006-01-02", req.ChallengeDate)
		if err != nil {
			httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "challenge_date must use YYYY-MM-DD format (UTC).")
			return
		}
		targetDate = parsed.UTC()
	}

	attempt, replayed, err := h.service.StartAttempt(r.Context(), inst, targetDate, req.AttemptID, req.IdempotencyKey)
	if err != nil {
		writeGameplayError(w, r, err)
		return
	}

	status := http.StatusCreated
	if replayed {
		status = http.StatusOK
	}
	httpapi.WriteJSON(w, r, status, map[string]any{
		"attempt":  attempt,
		"replayed": replayed,
	})
}

func (h *Handler) SubmitAttempt(w http.ResponseWriter, r *http.Request) {
	inst, ok := identity.ResolveInstallation(w, r, h.identitySvc)
	if !ok {
		return
	}

	var req submitAttemptRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	targetDate := time.Now().UTC()
	if strings.TrimSpace(req.ChallengeDate) != "" {
		parsed, err := time.Parse("2006-01-02", req.ChallengeDate)
		if err != nil {
			httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "challenge_date must use YYYY-MM-DD format (UTC).")
			return
		}
		targetDate = parsed.UTC()
	}

	attempt, replayed, err := h.service.SubmitAttempt(r.Context(), inst, SubmitAttemptInput{
		AttemptID:           req.AttemptID,
		ChallengeDate:       targetDate,
		IdempotencyKey:      req.IdempotencyKey,
		ClientReportedScore: req.ClientReportedScore,
		StartedAt:           req.StartedAt,
		Results:             req.Results,
	})
	if err != nil {
		writeGameplayError(w, r, err)
		return
	}

	status := http.StatusCreated
	if replayed {
		status = http.StatusOK
	}
	httpapi.WriteJSON(w, r, status, map[string]any{
		"attempt":  attempt,
		"replayed": replayed,
	})
}

func (h *Handler) ListHistory(w http.ResponseWriter, r *http.Request) {
	inst, ok := identity.ResolveInstallation(w, r, h.identitySvc)
	if !ok {
		return
	}

	var filterDate *time.Time
	if rawDate := strings.TrimSpace(r.URL.Query().Get("date")); rawDate != "" {
		parsed, err := time.Parse("2006-01-02", rawDate)
		if err != nil {
			httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "date query parameter must use YYYY-MM-DD format (UTC).")
			return
		}
		t := parsed.UTC()
		filterDate = &t
	}

	limit := int32(20)
	if raw := strings.TrimSpace(r.URL.Query().Get("limit")); raw != "" {
		if n, err := strconv.Atoi(raw); err == nil {
			limit = int32(n)
		}
	}
	offset := int32(0)
	if raw := strings.TrimSpace(r.URL.Query().Get("offset")); raw != "" {
		if n, err := strconv.Atoi(raw); err == nil {
			offset = int32(n)
		}
	}

	attempts, err := h.service.ListHistory(r.Context(), inst.ID, filterDate, limit, offset)
	if err != nil {
		writeGameplayError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, map[string]any{
		"attempts": attempts,
		"count":    len(attempts),
		"limit":    limit,
		"offset":   offset,
	})
}

func writeGameplayError(w http.ResponseWriter, r *http.Request, err error) {
	switch {
	case errors.Is(err, ErrAttemptLimitReached),
		errors.Is(err, ErrAttemptConflict):
		httpapi.WriteError(w, r, http.StatusConflict, "attempt_conflict", err.Error())
	case errors.Is(err, ErrInvalidIdempotency),
		errors.Is(err, ErrInvalidResultCount),
		errors.Is(err, ErrGameNotInChallenge),
		errors.Is(err, ErrDuplicateGameResult),
		errors.Is(err, ErrInvalidDuration),
		errors.Is(err, ErrFutureChallenge):
		httpapi.WriteError(w, r, http.StatusBadRequest, "validation_error", err.Error())
	case errors.Is(err, ErrChallengeExpired):
		httpapi.WriteError(w, r, http.StatusGone, "challenge_expired", err.Error())
	default:
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to process gameplay request.")
	}
}
