package leaderboard

import (
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/dailymind/backend/internal/httpapi"
	"github.com/dailymind/backend/internal/identity"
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

func (h *Handler) GetDaily(w http.ResponseWriter, r *http.Request) {
	targetDate, ok := parseDateQuery(w, r)
	if !ok {
		return
	}

	limit := int32(DefaultLimit)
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

	page, err := h.service.GetDaily(r.Context(), targetDate, limit, offset)
	if err != nil {
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to load daily leaderboard.")
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, page)
}

func (h *Handler) GetMyRank(w http.ResponseWriter, r *http.Request) {
	inst, ok := identity.ResolveInstallation(w, r, h.identitySvc)
	if !ok {
		return
	}

	targetDate, ok := parseDateQuery(w, r)
	if !ok {
		return
	}

	rank, err := h.service.GetInstallationRank(r.Context(), targetDate, inst.ID)
	if err != nil && !errors.Is(err, ErrNotRanked) {
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to load installation rank.")
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, rank)
}

func parseDateQuery(w http.ResponseWriter, r *http.Request) (time.Time, bool) {
	raw := strings.TrimSpace(r.URL.Query().Get("date"))
	if raw == "" {
		return time.Now().UTC(), true
	}
	parsed, err := time.Parse("2006-01-02", raw)
	if err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "Query parameter 'date' must use YYYY-MM-DD format (UTC).")
		return time.Time{}, false
	}
	return parsed.UTC(), true
}
