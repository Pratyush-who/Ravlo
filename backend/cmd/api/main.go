package main

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"

	"github.com/dailymind/backend/internal/admin"
	"github.com/dailymind/backend/internal/analytics"
	"github.com/dailymind/backend/internal/challenges"
	"github.com/dailymind/backend/internal/config"
	"github.com/dailymind/backend/internal/database"
	"github.com/dailymind/backend/internal/database/sqlcgen"
	"github.com/dailymind/backend/internal/gameplay"
	"github.com/dailymind/backend/internal/httpapi"
	"github.com/dailymind/backend/internal/identity"
	"github.com/dailymind/backend/internal/leaderboard"
	"github.com/go-chi/chi/v5"
	"github.com/go-chi/chi/v5/middleware"
)

func main() {
	cfg, err := config.Load()
	if err != nil {
		slog.New(slog.NewJSONHandler(os.Stdout, nil)).Error("config_load_failed", slog.String("error", err.Error()))
		os.Exit(1)
	}

	logger := newLogger(cfg)
	slog.SetDefault(logger)

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	pool, err := database.NewPool(ctx, cfg)
	if err != nil {
		logger.Error("database_connect_failed", slog.String("error", err.Error()))
		os.Exit(1)
	}
	defer pool.Close()

	queries := sqlcgen.New(pool)

	// Domain services
	identitySvc := identity.NewService(queries)
	challengesSvc := challenges.NewService(pool, queries)
	gameplaySvc := gameplay.NewService(pool, queries, challengesSvc)
	leaderboardSvc := leaderboard.NewService(queries)
	analyticsSvc := analytics.NewService(queries)
	adminSvc := admin.NewService(queries)

	// HTTP handlers
	identityHandler := identity.NewHandler(identitySvc)
	challengesHandler := challenges.NewHandler(challengesSvc)
	gameplayHandler := gameplay.NewHandler(gameplaySvc, identitySvc)
	leaderboardHandler := leaderboard.NewHandler(leaderboardSvc)
	analyticsHandler := analytics.NewHandler(analyticsSvc, identitySvc)
	adminHandler := admin.NewHandler(adminSvc, cfg.AdminAPIKey)

	r := chi.NewRouter()
	r.Use(middleware.RequestID)
	r.Use(middleware.RealIP)
	r.Use(httpapi.Recoverer(logger))
	r.Use(httpapi.CORS(cfg.AllowedOrigins))
	r.Use(middleware.Timeout(cfg.RequestTimeout))
	r.Use(httpapi.RequestLogger(logger))

	r.NotFound(func(w http.ResponseWriter, req *http.Request) {
		httpapi.WriteError(w, req, http.StatusNotFound, "not_found", "The requested endpoint does not exist.")
	})
	r.MethodNotAllowed(func(w http.ResponseWriter, req *http.Request) {
		httpapi.WriteError(w, req, http.StatusMethodNotAllowed, "method_not_allowed", "HTTP method not allowed for this endpoint.")
	})

	// Health & readiness probes
	r.Get("/healthz", func(w http.ResponseWriter, req *http.Request) {
		httpapi.WriteJSON(w, req, http.StatusOK, map[string]any{
			"status": "ok",
			"env":    cfg.AppEnv,
		})
	})

	r.Get("/readyz", func(w http.ResponseWriter, req *http.Request) {
		pingCtx, cancel := context.WithTimeout(req.Context(), cfg.DBHealthTimeout)
		defer cancel()
		if err := pool.Ping(pingCtx); err != nil {
			httpapi.WriteError(w, req, http.StatusServiceUnavailable, "database_unavailable", "Database readiness check failed.")
			return
		}
		httpapi.WriteJSON(w, req, http.StatusOK, map[string]any{
			"status":   "ready",
			"database": "ok",
		})
	})

	r.Route("/v1", func(v1 chi.Router) {
		// Anonymous installation identity
		v1.Route("/identity", func(ir chi.Router) {
			ir.Post("/register", identityHandler.Register)
			ir.Get("/me", identityHandler.GetMe)
			ir.Patch("/me/display-name", identityHandler.UpdateDisplayName)
		})

		// Mini-game catalog & daily 5-game challenge
		v1.Get("/games", challengesHandler.ListGames)
		v1.Get("/challenges/today", challengesHandler.GetToday)

		// Gameplay attempts (max 3 per day, 20 pts/game, 100 pts max)
		v1.Route("/attempts", func(ar chi.Router) {
			ar.Get("/", gameplayHandler.ListAttempts)
			ar.Post("/", gameplayHandler.StartAttempt)
			ar.Put("/{attemptID}/results", gameplayHandler.SubmitResult)
			ar.Post("/{attemptID}/complete", gameplayHandler.CompleteAttempt)
		})

		// Leaderboard (highest completed valid attempt per player)
		v1.Get("/leaderboard/daily", leaderboardHandler.GetDaily)

		// Analytics event ingestion
		v1.Post("/analytics/events", analyticsHandler.Record)

		// Operational admin endpoints (key-protected, not player auth)
		v1.Route("/admin", func(adm chi.Router) {
			adm.Use(adminHandler.RequireAdminKey)
			adm.Get("/summary", adminHandler.GetSummary)
		})
	})

	srv := &http.Server{
		Addr:         cfg.Addr(),
		Handler:      r,
		ReadTimeout:  cfg.ReadTimeout,
		WriteTimeout: cfg.WriteTimeout,
		IdleTimeout:  cfg.IdleTimeout,
	}

	serverErr := make(chan error, 1)
	go func() {
		logger.Info("api_server_starting",
			slog.String("addr", cfg.Addr()),
			slog.String("env", cfg.AppEnv),
		)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			serverErr <- err
		}
	}()

	select {
	case err := <-serverErr:
		logger.Error("api_server_failed", slog.String("error", err.Error()))
		os.Exit(1)
	case <-ctx.Done():
		logger.Info("api_server_shutting_down", slog.Duration("timeout", cfg.ShutdownTimeout))
	}

	shutdownCtx, cancel := context.WithTimeout(context.Background(), cfg.ShutdownTimeout)
	defer cancel()

	if err := srv.Shutdown(shutdownCtx); err != nil {
		logger.Error("api_server_shutdown_error", slog.String("error", err.Error()))
		os.Exit(1)
	}

	logger.Info("api_server_stopped", slog.Time("at", time.Now().UTC()))
}

func newLogger(cfg config.Config) *slog.Logger {
	var level slog.Level
	switch strings.ToLower(cfg.LogLevel) {
	case "debug":
		level = slog.LevelDebug
	case "warn":
		level = slog.LevelWarn
	case "error":
		level = slog.LevelError
	default:
		level = slog.LevelInfo
	}

	opts := &slog.HandlerOptions{Level: level}
	if cfg.IsProduction() {
		return slog.New(slog.NewJSONHandler(os.Stdout, opts))
	}
	return slog.New(slog.NewTextHandler(os.Stdout, opts))
}
