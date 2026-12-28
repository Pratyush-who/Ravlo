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

type eventPayload struct {
	EventID          string          `json:"event_id"`
	EventName        string          `json:"event_name"`
	DailyChallengeID *uuid.UUID      `json:"daily_challenge_id"`
	GameID           *uuid.UUID      `json:"game_id"`
	Properties       json.RawMessage `json:"properties"`
	Platform         string          `json:"platform"`
	AppVersion       string          `json:"app_version"`
	OccurredAt       *time.Time      `json:"occurred_at"`
}

type batchRequest struct {
	Events []eventPayload `json:"events"`
}

func (h *Handler) Record(w http.ResponseWriter, r *http.Request) {
	var req eventPayload
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	instID := h.optionalInstallationID(r)
	occurredAt := time.Now().UTC()
	if req.OccurredAt != nil {
		occurredAt = req.OccurredAt.UTC()
	}

	eventID, err := h.service.Record(r.Context(), EventInput{
		EventID:          req.EventID,
		InstallationID:   instID,
		DailyChallengeID: req.DailyChallengeID,
		GameID:           req.GameID,
		EventName:        req.EventName,
		Properties:       req.Properties,
		Platform:         req.Platform,
		AppVersion:       req.AppVersion,
		OccurredAt:       occurredAt,
	})
	if err != nil {
		if errors.Is(err, ErrInvalidEventName) {
			httpapi.WriteError(w, r, http.StatusBadRequest, "validation_error", err.Error())
			return
		}
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to record analytics event.")
		return
	}

	httpapi.WriteJSON(w, r, http.StatusAccepted, map[string]any{"event_id": eventID})
}

func (h *Handler) RecordBatch(w http.ResponseWriter, r *http.Request) {
	var req batchRequest
	if err := httpapi.DecodeJSON(r, &req); err != nil {
		httpapi.WriteError(w, r, http.StatusBadRequest, "invalid_request", err.Error())
		return
	}

	instID := h.optionalInstallationID(r)
	inputs := make([]EventInput, 0, len(req.Events))
	for _, ev := range req.Events {
		occurredAt := time.Now().UTC()
		if ev.OccurredAt != nil {
			occurredAt = ev.OccurredAt.UTC()
		}
		inputs = append(inputs, EventInput{
			EventID:          ev.EventID,
			InstallationID:   instID,
			DailyChallengeID: ev.DailyChallengeID,
			GameID:           ev.GameID,
			EventName:        ev.EventName,
			Properties:       ev.Properties,
			Platform:         ev.Platform,
			AppVersion:       ev.AppVersion,
			OccurredAt:       occurredAt,
		})
	}

	res, err := h.service.RecordBatch(r.Context(), inputs)
	if err != nil {
		if errors.Is(err, ErrBatchTooLarge) {
			httpapi.WriteError(w, r, http.StatusBadRequest, "batch_too_large", err.Error())
			return
		}
		httpapi.WriteError(w, r, http.StatusInternalServerError, "internal_error", "Failed to ingest analytics batch.")
		return
	}
	httpapi.WriteJSON(w, r, http.StatusAccepted, res)
}

func (h *Handler) optionalInstallationID(r *http.Request) *uuid.UUID {
	token := strings.TrimSpace(r.Header.Get(identity.TokenHeader))
	if token == "" {
		return nil
	}
	if inst, err := h.identitySvc.ResolveByToken(r.Context(), token); err == nil {
		id := inst.ID
		return &id
	}
	return nil
}
