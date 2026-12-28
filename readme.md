# Daily Mind

**Daily Mind** is a production-ready daily perception and brain-game platform built as a monorepo with **Flutter** (Android, iOS, Web) and a **Go modular monolith** backend powered by **PostgreSQL**.

- **10 mini-games**, **5 selected daily** (UTC), **20 points each** (**100 total score**).
- **Up to 3 daily attempts** per installation; only the highest server-accepted completed attempt appears on the leaderboard (equal scores share rank).
- **No user authentication, email, password, OTP, or social login.** Anonymous installation identities use server-generated tokens stored only as SHA-256 hashes.
- **Offline-first** gameplay with local persistence, durable sync queue (exponential backoff + jitter), and clearly labeled offline practice when uncached.
- **Private admin dashboard** (`/admin`) built with Go `html/template`, protected by `ADMIN_SECRET` + `HttpOnly` sessions, completely separate from Flutter.

## Documentation

- [Architecture Overview](docs/architecture.md)
- [REST API Reference (`/api/v1`)](docs/api.md)
- [Games Scoring Formulas & Limits](docs/games-scoring.md)
- [Offline-First & Sync Policy](docs/offline-sync.md)
- [Admin Dashboard & Analytics](docs/admin-analytics.md)
- [Deployment, Backup & Operations](docs/deployment.md)

## Quick Start (Local Docker Compose)

```bash
cp .env.example .env
docker compose up --build
```

This starts:
- PostgreSQL 16 (`localhost:5432`) with persistent volume `pgdata`
- One-shot `goose` migration & seed container
- Go API (`http://localhost:8080`, `/healthz`, `/readyz`, `/api/v1/*`, `/admin`)

## Run Flutter App Locally

```bash
cd apps/flutter_app
flutter pub get

# Web
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080

# Android emulator
flutter run -d emulator --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

See [docs/deployment.md](docs/deployment.md) for production builds, Render Blueprint deployment, environment variables, backup/restore, and retention commands.

## Known Limitations

- **Anonymous Identity:** Clearing browser storage, reinstalling the mobile app, or switching devices creates a new installation identity. Installations do not map 1:1 to unique humans.
- **Offline Anti-Cheat:** Because games execute locally and support offline completion, server-side validation recomputes scores from submitted evidence JSONB and flags implausible timings/mismatches rather than guaranteeing cryptographic proof of client input.
