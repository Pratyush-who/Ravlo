package challenges

import (
	"errors"
	"net/http"
	"time"

	"github.com/dailymind/backend/internal/httpapi"
)

type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

// ListGames returns the catalog of all 10 mini-games.
func (h *Handler) ListGames(w http.ResponseWriter, r *http.Request) {
	games, err := h.service.ListCatalog(r.Context())
	if err != nil {
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to load mini-game catalog.")
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, map[string]any{
		"games":          games,
		"total_catalog":  len(games),
		"daily_selected": DailyGameCount,
		"points_per_game": PointsPerGame,
	})
}

// GetToday returns today's (UTC) 5-game daily challenge.
func (h *Handler) GetToday(w http.ResponseWriter, r *http.Request) {
	targetDate := time.Now().UTC()
	if rawDate := r.URL.Query().Get("date"); rawDate != "" {
		parsed, err := time.Parse("2006-01-02", rawDate)
		if err != nil {
			httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "Query parameter 'date' must use YYYY-MM-DD format.")
			return
		}
		targetDate = parsed.UTC()
	}

	challenge, err := h.service.GetOrCreateDailyChallenge(r.Context(), targetDate)
	if err != nil {
		if errors.Is(err, ErrInsufficientGames) {
			httpapi.WriteError(w, r, http.StatusServiceUnavailable, "insufficient_games", err.Error())
			return
		}
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to load daily challenge.")
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, challenge)
}
