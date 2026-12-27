package leaderboard

import (
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/dailymind/backend/internal/httpapi"
)

type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

// GetDaily returns each player's highest completed valid attempt for a UTC date.
func (h *Handler) GetDaily(w http.ResponseWriter, r *http.Request) {
	targetDate := time.Now().UTC()
	if rawDate := strings.TrimSpace(r.URL.Query().Get("date")); rawDate != "" {
		parsed, err := time.Parse("2006-01-02", rawDate)
		if err != nil {
			httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "Query parameter 'date' must use YYYY-MM-DD format.")
			return
		}
		targetDate = parsed.UTC()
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
