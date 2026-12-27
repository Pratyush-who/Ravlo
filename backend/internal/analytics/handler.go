package analytics

import (
	"encoding/json"
	"errors"
	"net/http"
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

type recordEventRequest struct {
	EventName  string          `json:"event_name"`
	Properties json.RawMessage `json:"properties"`
	Platform   string          `json:"platform"`
	AppVersion string          `json:"app_version"`
	OccurredAt *time.Time      `json:"occurred_at"`
}

// Record ingests a single product or gameplay telemetry event.
func (h *Handler) Record(w http.ResponseWriter, r *http.Request) {
	var req recordEventRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	var playerID *uuid.UUID
	if installationID := strings.TrimSpace(r.Header.Get(identity.InstallationHeader)); installationID != "" {
		if player, err := h.identitySvc.GetByInstallationID(r.Context(), installationID); err == nil {
			id := player.ID
			playerID = &id
		}
	}

	occurredAt := time.Now().UTC()
	if req.OccurredAt != nil {
		occurredAt = req.OccurredAt.UTC()
	}

	eventID, err := h.service.Record(r.Context(), EventInput{
		PlayerID:   playerID,
		EventName:  req.EventName,
		Properties: req.Properties,
		Platform:   req.Platform,
		AppVersion: req.AppVersion,
		OccurredAt: occurredAt,
	})
	if err != nil {
		if errors.Is(err, ErrInvalidEventName) {
			httpapi.WriteError(w, r, http.StatusBadRequest, "validation_error", err.Error())
			return
		}
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to record analytics event.")
		return
	}

	httpapi.WriteJSON(w, r, http.StatusAccepted, map[string]any{
		"event_id": eventID,
	})
}
