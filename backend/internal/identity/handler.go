package identity

import (
	"errors"
	"net/http"
	"strings"

	"github.com/dailymind/backend/internal/httpapi"
)

const TokenHeader = "X-Installation-Token"

type Handler struct {
	service *Service
}

func NewHandler(service *Service) *Handler {
	return &Handler{service: service}
}

type registerRequest struct {
	Platform    string  `json:"platform"`
	AppVersion  string  `json:"app_version"`
	DisplayName *string `json:"display_name"`
}

type updateDisplayNameRequest struct {
	DisplayName *string `json:"display_name"`
}

// Register creates an anonymous installation and returns its one-time installation_token.
func (h *Handler) Register(w http.ResponseWriter, r *http.Request) {
	var req registerRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	result, err := h.service.Register(r.Context(), req.Platform, req.AppVersion, req.DisplayName)
	if err != nil {
		writeDomainError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusCreated, result)
}

// GetMe returns the installation record associated with X-Installation-Token.
func (h *Handler) GetMe(w http.ResponseWriter, r *http.Request) {
	inst, ok := ResolveInstallation(w, r, h.service)
	if !ok {
		return
	}
	httpapi.WriteJSON(w, r, http.StatusOK, inst)
}

// UpdateDisplayName sets, updates, or clears the optional display name.
func (h *Handler) UpdateDisplayName(w http.ResponseWriter, r *http.Request) {
	inst, ok := ResolveInstallation(w, r, h.service)
	if !ok {
		return
	}

	var req updateDisplayNameRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	updated, err := h.service.UpdateDisplayName(r.Context(), inst.ID, req.DisplayName)
	if err != nil {
		writeDomainError(w, r, err)
		return
	}

	httpapi.WriteJSON(w, r, http.StatusOK, updated)
}

// ResolveInstallation reads X-Installation-Token, hashes it, and loads the matching installation.
func ResolveInstallation(w http.ResponseWriter, r *http.Request, svc *Service) (Installation, bool) {
	token := strings.TrimSpace(r.Header.Get(TokenHeader))
	if token == "" {
		httpapi.WriteError(w, r, http.StatusBadRequest, "missing_installation_token", "Header X-Installation-Token is required.")
		return Installation{}, false
	}

	inst, err := svc.ResolveByToken(r.Context(), token)
	if err != nil {
		writeDomainError(w, r, err)
		return Installation{}, false
	}
	return inst, true
}

func writeDomainError(w http.ResponseWriter, r *http.Request, err error) {
	switch {
	case errors.Is(err, ErrInvalidPlatform),
		errors.Is(err, ErrInvalidDisplayName),
		errors.Is(err, ErrInvalidToken):
		httpapi.WriteError(w, r, http.StatusBadRequest, "validation_error", err.Error())
	case errors.Is(err, ErrNotFound):
		httpapi.WriteError(w, r, http.StatusNotFound, "installation_not_found", "Installation token was not recognized.")
	default:
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to process installation request.")
	}
}
