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
	"github.com/dailymind/backend/internal/admindash"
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
	analyticsSvc := analytics.NewService(pool)
	adminSvc := admin.NewService(queries)
	dashSvc := admindash.NewService(pool, challengesSvc)

	// HTTP handlers
	identityHandler := identity.NewHandler(identitySvc)
	challengesHandler := challenges.NewHandler(challengesSvc)
	gameplayHandler := gameplay.NewHandler(gameplaySvc, identitySvc)
	leaderboardHandler := leaderboard.NewHandler(leaderboardSvc, identitySvc)
	analyticsHandler := analytics.NewHandler(analyticsSvc, identitySvc)
	adminHandler := admin.NewHandler(adminSvc, challengesSvc, identitySvc, cfg.AdminAPIKey)
	dashHandler := admindash.NewHandler(dashSvc, challengesSvc, identitySvc, cfg.AdminAPIKey, cfg.IsProduction())

	// Start transaction-safe daily challenge scheduler (on-demand generation remains active as fallback).
	go challengesSvc.RunScheduler(ctx, logger, 6*time.Hour, 7)

	registerLimiter := httpapi.NewRateLimiter(20, 10)
	submitLimiter := httpapi.NewRateLimiter(60, 20)
	adminLimiter := httpapi.NewRateLimiter(30, 15)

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

	healthHandler := func(w http.ResponseWriter, req *http.Request) {
		httpapi.WriteJSON(w, req, http.StatusOK, map[string]any{
			"status": "ok",
			"env":    cfg.AppEnv,
			"time":   time.Now().UTC(),
		})
	}
	readyHandler := func(w http.ResponseWriter, req *http.Request) {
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
	}

	// Root health probes for Docker / Render
	r.Get("/healthz", healthHandler)
	r.Get("/readyz", readyHandler)

	// Private server-side Go HTML admin dashboard (separate from Flutter app)
	r.Route("/admin", func(adm chi.Router) {
		adm.Use(adminLimiter.Middleware)
		adm.Get("/login", dashHandler.LoginPage)
		adm.Post("/login", dashHandler.LoginSubmit)
		adm.Post("/logout", dashHandler.Logout)

		adm.Group(func(prot chi.Router) {
			prot.Use(dashHandler.RequireSession)
			prot.Get("/", dashHandler.Overview)
			prot.Get("/metrics.csv", dashHandler.ExportCSV)
			prot.Get("/challenges", dashHandler.ChallengesPage)
			prot.Post("/challenges/draft", dashHandler.SaveChallengeDraft)
			prot.Post("/challenges/generate", dashHandler.GenerateUpcomingAction)
			prot.Post("/challenges/{date}/publish", dashHandler.PublishChallengeAction)
			prot.Get("/moderation", dashHandler.ModerationPage)
			prot.Post("/moderation/visibility", dashHandler.ToggleHideEntry)
			prot.Post("/moderation/clear-name", dashHandler.ClearDisplayName)
		})
	})

	// Versioned REST API under /api/v1
	r.Route("/api/v1", func(v1 chi.Router) {
		v1.Get("/health", healthHandler)
		v1.Get("/ready", readyHandler)

		// Anonymous installation identity (hashed token, no user login)
		v1.Route("/installations", func(ir chi.Router) {
			ir.With(registerLimiter.Middleware).Post("/", identityHandler.Register)
			ir.Get("/me", identityHandler.GetMe)
			ir.Patch("/me/display-name", identityHandler.UpdateDisplayName)
		})

		// Game definitions & daily challenges (UTC dates, 5 games, immutable once started)
		v1.Get("/games", challengesHandler.ListGames)
		v1.Route("/challenges", func(cr chi.Router) {
			cr.Get("/today", challengesHandler.GetToday)
			cr.Get("/upcoming", challengesHandler.ListUpcoming)
			cr.Get("/{date}", challengesHandler.GetByDate)
		})

		// Attempts (max 3/day, transaction-safe, idempotent, offline UUID supported)
		v1.Route("/attempts", func(ar chi.Router) {
			ar.With(submitLimiter.Middleware).Post("/start", gameplayHandler.StartAttempt)
			ar.With(submitLimiter.Middleware).Post("/submit", gameplayHandler.SubmitAttempt)
			ar.Get("/history", gameplayHandler.ListHistory)
		})

		// Leaderboard (highest accepted completed attempt per installation, shared ranks)
		v1.Route("/leaderboard", func(lr chi.Router) {
			lr.Get("/daily", leaderboardHandler.GetDaily)
			lr.Get("/daily/me", leaderboardHandler.GetMyRank)
		})

		// Analytics event ingestion (single & deduplicated batch)
		v1.Post("/analytics/events", analyticsHandler.Record)
		v1.Post("/analytics/events/batch", analyticsHandler.RecordBatch)

		// Operational admin endpoints (key-protected, not player auth)
		v1.Route("/admin", func(adm chi.Router) {
			adm.Use(adminLimiter.Middleware)
			adm.Use(adminHandler.RequireAdminKey)
			adm.Get("/summary", adminHandler.GetSummary)
			adm.Post("/challenges/generate", adminHandler.GenerateUpcomingChallenges)
			adm.Post("/challenges/{date}/publish", adminHandler.PublishChallenge)
			adm.Patch("/installations/{id}/display-name", adminHandler.ModerateDisplayName)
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
