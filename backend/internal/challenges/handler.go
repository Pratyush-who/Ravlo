package challenges

import (
	"errors"
	"net/http"
	"strconv"
	"strings"
	"time"

	"github.com/dailymind/backend/internal/httpapi"
	"github.com/go-chi/chi/v5"
)

type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

func (h *Handler) ListGames(w http.ResponseWriter, r *http.Request) {
	games, err := h.service.ListGames(r.Context())
	if err != nil {
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to load games catalog.")
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, map[string]any{
		"games":           games,
		"total_games":     len(games),
		"daily_selected":  DailyGameCount,
		"points_per_game": PointsPerGame,
	})
}

func (h *Handler) GetToday(w http.ResponseWriter, r *http.Request) {
	challenge, err := h.service.GetOrCreatePublished(r.Context(), time.Now().UTC())
	if err != nil {
		writeChallengeError(w, r, err)
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, challenge)
}

func (h *Handler) GetByDate(w http.ResponseWriter, r *http.Request) {
	rawDate := strings.TrimSpace(chi.URLParam(r, "date"))
	parsed, err := time.Parse("2006-01-02", rawDate)
	if err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_date", "Date must use YYYY-MM-DD format (UTC).")
		return
	}

	today := NormalizeUTCDate(time.Now().UTC())
	if NormalizeUTCDate(parsed).Equal(today) {
		challenge, err := h.service.GetOrCreatePublished(r.Context(), parsed)
		if err != nil {
			writeChallengeError(w, r, err)
			return
		}
		httpapi.WriteJSON(w, r, http.StatusOK, challenge)
		return
	}

	challenge, err := h.service.GetByDate(r.Context(), parsed)
	if err != nil {
		writeChallengeError(w, r, err)
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, challenge)
}

func (h *Handler) ListUpcoming(w http.ResponseWriter, r *http.Request) {
	days := 3
	if raw := strings.TrimSpace(r.URL.Query().Get("days")); raw != "" {
		if n, err := strconv.Atoi(raw); err == nil {
			days = n
		}
	}

	upcoming, err := h.service.ListUpcoming(r.Context(), time.Now().UTC(), days)
	if err != nil {
		writeChallengeError(w, r, err)
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, map[string]any{
		"from_date":  NormalizeUTCDate(time.Now().UTC()).Format("2006-01-02"),
		"days":       days,
		"challenges": upcoming,
	})
}

func writeChallengeError(w http.ResponseWriter, r *http.Request, err error) {
	switch {
	case errors.Is(err, ErrChallengeNotFound):
		httpapi.WriteError(w, r, http.StatusNotFound, "challenge_not_found", "No published challenge exists for that date.")
	case errors.Is(err, ErrInsufficientGames):
		httpapi.WriteError(w, r, http.StatusServiceUnavailable, "insufficient_games", err.Error())
	case errors.Is(err, ErrChallengeLocked):
		httpapi.WriteError(w, r, http.StatusConflict, "challenge_locked", err.Error())
	default:
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to load daily challenge.")
	}
}
