# Daily Mind

Daily Mind is a daily perception and brain-game platform built as a monorepo with:

- **Client:** Flutter & Dart (Android, iOS, Web), Riverpod, GoRouter, Dio, SQLite (`sqflite` on mobile / `SharedPreferences` adapter on web)
- **Backend:** Go modular monolith (`chi`, `pgx/v5`, `sqlc`, `goose`, `slog`)
- **Database:** PostgreSQL
- **Infrastructure:** Docker, Docker Compose, Render (`render.yaml`)

See [docs/architecture.md](docs/architecture.md) for the system design, domain rules, and data flows.

## Quick Start

### 1. Start Backend + PostgreSQL + Migrations

```bash
cp .env.example .env
docker compose up --build
```

The API will be available at `http://localhost:8080` (`GET /healthz`, `GET /readyz`, `GET /v1/challenges/today`).

### 2. Run the Flutter App

```bash
cd apps/flutter_app
flutter pub get

# Web
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080

# Android emulator
flutter run -d emulator --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

## Backend Code Generation

After changing files in `backend/db/migrations/` or `backend/db/queries/`:

```bash
cd backend
sqlc generate
```
