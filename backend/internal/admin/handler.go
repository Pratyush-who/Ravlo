package admin

import (
	"crypto/subtle"
	"net/http"

	"github.com/dailymind/backend/internal/httpapi"
)

const AdminKeyHeader = "X-Admin-Key"

type Handler struct {
	service *Service
	apiKey  string
}

func NewHandler(service *Service, apiKey string) *Handler {
	return &Handler{
		service: service,
		apiKey:  apiKey,
	}
}

// RequireAdminKey protects operational endpoints with a configured static key.
// If ADMIN_API_KEY is not configured, admin endpoints fail closed with 503.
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

// GetSummary returns operational database counts for monitoring.
func (h *Handler) GetSummary(w http.ResponseWriter, r *http.Request) {
	summary, err := h.service.GetSummary(r.Context())
	if err != nil {
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to load admin summary.")
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, summary)
}
