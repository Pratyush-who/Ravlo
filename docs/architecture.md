# Daily Mind Architecture

Daily Mind is a daily perception and brain-game platform built as a monorepo with a **Flutter** client (Android, iOS, Web) and a **Go modular monolith** backend backed by **PostgreSQL**.

## Core Domain Rules

- **Catalog:** 10 mini-games (`mini_games`), each worth up to **20 points**.
- **Daily Rotation:** 5 games are deterministically selected per UTC date (`daily_challenges` + `daily_challenge_games`), making the daily maximum **100 points**.
- **Attempts:** A player can complete up to **3 attempts** per daily challenge (`game_attempts`).
- **Leaderboard:** Displays **only each player's highest completed valid attempt** for that UTC date. Ties break by lower `total_duration_ms`, then earlier `completed_at`.
- **Anonymous Identity:** No player authentication, email, password, OTP, or social login. Each device generates a persistent opaque `installation_id` (UUID v4) and may set an optional `display_name` (up to 40 characters).

## Monorepo Layout

```text
.
├── apps/
│   └── flutter_app/         # Flutter app (Android, iOS, Web)
│       └── lib/
│           ├── app/         # MaterialApp.router, GoRouter, ResponsiveShell
│           ├── core/        # AppConfig, ApiClient (Dio), AppException, LocalStore, Theme, DI
│           └── features/    # Feature-first modules (presentation / domain / data)
│               ├── identity/
│               ├── challenges/
│               ├── games_catalog/
│               └── leaderboard/
├── backend/                 # Go modular monolith API
│   ├── cmd/api/             # Entry point, routing, graceful shutdown
│   ├── db/
│   │   ├── migrations/      # Goose SQL migrations
│   │   └── queries/         # sqlc query definitions
│   ├── internal/
│   │   ├── admin/           # Operational summary (optional X-Admin-Key)
│   │   ├── analytics/       # Product & gameplay event ingestion
│   │   ├── challenges/      # 10-game catalog & deterministic daily 5-game selector
│   │   ├── config/          # Environment-based configuration
│   │   ├── database/        # pgxpool setup & sqlc generated code
│   │   ├── gameplay/        # Attempt lifecycle (max 3), game result submission (0..20)
│   │   ├── httpapi/         # JSON envelope, error helpers, slog logger, recoverer, CORS
│   │   ├── identity/        # Anonymous installation registration & display name
│   │   └── leaderboard/     # Best-attempt daily leaderboard queries
│   ├── Dockerfile
│   └── sqlc.yaml
├── docs/
│   └── architecture.md
├── docker-compose.yml
├── render.yaml
└── .env.example
```

## Main Data Flows

### 1. Anonymous Installation Identity

```mermaid
sequenceDiagram
    participant App as Flutter App
    participant Store as LocalStore (SQLite / Web)
    participant API as Go API (/v1/identity)
    participant DB as PostgreSQL

    App->>Store: readString("identity.installation_id")
    alt First launch
        App->>App: Generate UUID v4
        App->>Store: writeString("identity.installation_id", uuid)
    end
    App->>API: POST /v1/identity/register {installation_id, platform}
    API->>DB: Upsert players row
    DB-->>API: Player record
    API-->>App: {data: Player, request_id}
    App->>Store: Save player_id and optional display_name
```

### 2. Daily Challenge Loading (with Offline Cache)

```mermaid
sequenceDiagram
    participant UI as TodayScreen
    participant Repo as ChallengesRepository
    participant API as Go API (/v1/challenges/today)
    participant DB as PostgreSQL
    participant Cache as LocalStore

    UI->>Repo: fetchTodayChallenge()
    Repo->>API: GET /v1/challenges/today
    API->>DB: Lookup daily_challenges for UTC date
    alt First request of the day
        API->>DB: Deterministically pick 5 of 10 active mini_games
        API->>DB: Insert daily_challenges + 5 daily_challenge_games
    end
    DB-->>API: Challenge + 5 games
    API-->>Repo: {data: DailyChallenge, request_id}
    Repo->>Cache: cacheJson("challenges", "today", payload)
    Repo-->>UI: DailyChallenge
    Note over Repo,Cache: If network fails, falls back to cached JSON.
```

### 3. Attempt Lifecycle & Leaderboard Selection

```mermaid
flowchart LR
    A["POST /v1/attempts"] -->|"Checks count < 3"| B["Attempt (in_progress)"]
    B --> C["PUT /v1/attempts/{id}/results (x5 games, 0..20 pts each)"]
    C --> D["POST /v1/attempts/{id}/complete"]
    D --> E["Validate 5 games, sum total_score (0..100)"]
    E --> F["GET /v1/leaderboard/daily"]
    F --> G["DISTINCT ON (player_id) ordered by score DESC, duration ASC"]
```

## API Envelope & Error Format

All endpoints return a consistent JSON envelope with a correlated `request_id`:

```json
{
  "data": { ... },
  "request_id": "..."
}
```

Errors return:

```json
{
  "error": {
    "code": "validation_error",
    "message": "game score must be between 0 and 20"
  },
  "request_id": "..."
}
```

## Deployment

- **Local Development:** `docker compose up --build` starts PostgreSQL, runs `goose` migrations automatically, and starts the Go API on `:8080`.
- **Render:** `render.yaml` provisions a managed PostgreSQL database and deploys the `backend/Dockerfile` web service with `/readyz` health checks.
- **Flutter Client:** Point any build (Android, iOS, Web) to the API via `--dart-define=API_BASE_URL=https://<api-host>`.
