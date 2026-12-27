package identity

import (
	"errors"
	"net/http"
	"strings"

	"github.com/dailymind/backend/internal/httpapi"
)

const InstallationHeader = "X-Installation-ID"

type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

type registerRequest struct {
	InstallationID string `json:"installation_id"`
	Platform       string `json:"platform"`
}

type updateDisplayNameRequest struct {
	DisplayName *string `json:"display_name"`
}

// Register creates or updates an anonymous installation identity.
func (h *Handler) Register(w http.ResponseWriter, r *http.Request) {
	var req registerRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	player, err := h.service.RegisterOrTouch(r.Context(), req.InstallationID, req.Platform)
	if err != nil {
		writeDomainError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, player)
}

// GetMe returns the player record for the X-Installation-ID header.
func (h *Handler) GetMe(w http.ResponseWriter, r *http.Request) {
	installationID := strings.TrimSpace(r.Header.Get(InstallationHeader))
	if installationID == "" {
		httpapi.WriteError(w, r, http.StatusBadRequest, "missing_installation_id", "Header X-Installation-ID is required.")
		return
	}

	player, err := h.service.GetByInstallationID(r.Context(), installationID)
	if err != nil {
		writeDomainError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, player)
}

// UpdateDisplayName sets or clears the optional display name for the installation.
func (h *Handler) UpdateDisplayName(w http.ResponseWriter, r *http.Request) {
	installationID := strings.TrimSpace(r.Header.Get(InstallationHeader))
	if installationID == "" {
		httpapi.WriteError(w, r, http.StatusBadRequest, "missing_installation_id", "Header X-Installation-ID is required.")
		return
	}

	var req updateDisplayNameRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	player, err := h.service.UpdateDisplayName(r.Context(), installationID, req.DisplayName)
	if err != nil {
		writeDomainError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, player)
}

func writeDomainError(w http.ResponseWriter, r *http.Request, err error) {
	switch {
	case errors.Is(err, ErrInvalidInstallationID),
		errors.Is(err, ErrInvalidPlatform),
		errors.Is(err, ErrInvalidDisplayName):
		httpapi.WriteError(w, r, http.StatusBadRequest, "validation_error", err.Error())
	case errors.Is(err, ErrPlayerNotFound):
		httpapi.WriteError(w, r, http.StatusNotFound, "player_not_found", "Installation identity was not found.")
	default:
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to process identity request.")
	}
}
