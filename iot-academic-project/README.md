# IoT Academic Project

## Tech Stack
- **Hardware:** ESP32
- **Backend:** Symfony 7.4 (PHP 8.4)
- **Database:** PostgreSQL 18
- **Mobile:** Flutter (Dart)

## Project Structure
- `backend/` - Symfony API
- `mobile/` - Flutter application
- `hardware/` - ESP32 Arduino project
- `infrastructure/` - Terraform (placeholder)
- `docs/` - Architecture documentation
- `.github/workflows/` - CI pipelines (at the repository root)

## Documentation
- [Database description](docs/database.md) - tables, attributes, and relationships
- [Architecture](docs/architecture.md) - data flow overview

## Developer Guide
Read [DEVELOPMENT.md](DEVELOPMENT.md) for the complete developer workflow,
what DevOps has already configured, and the remaining tasks.

## Deployment
The backend and PostgreSQL database are deployed to Render with the Blueprint
at the repository root (`render.yaml`). See
[docs/render-deployment.md](docs/render-deployment.md) for the step-by-step
guide.

## Quick Start
```bash
# From the repository root
cd iot-academic-project

docker compose up -d --build
docker compose exec backend composer install
```

The API is available at http://localhost:8080. A `404` is expected until API
routes are added.

Stop the stack with:

```bash
docker compose down
```

## Database Credentials
Local development defaults:

- User: `symfony`
- Password: `symfony_password`
- Database: `app_db`

Override them with the `POSTGRES_USER`, `POSTGRES_PASSWORD`, and `POSTGRES_DB`
environment variables when running Docker Compose. These credentials are for
local development only.

## CI/CD
## Demo account

The local database is seeded with demo devices, sensors and commands. Log in to
the Flutter app with:

- Email: `lab@iot.local`
- Password: `iot2026`

The API base URL defaults to `http://localhost:8080` on web/desktop and
`http://10.0.2.2:8080` on the Android emulator. Override it with the
`API_BASE_URL` Dart define or directly in the login screen.

## ESP32 demo tokens

The firmware authenticates with a device token, not with the Flutter JWT:

- `ESP32 Labo 1`: `esp32-lab-1`
- `ESP32 Serre`: `esp32-serre`
- `ESP32 Archive`: `esp32-archive`

Post a reading with:

```bash
curl -X POST http://localhost:8080/api/readings \
  -H 'Content-Type: application/json' \
  -d '{"deviceToken":"esp32-lab-1","sensor":"temperature","value":24.6}'
```

`sensor` accepts either a sensor id or a type such as `temperature` or
`humidity`. `GET /api/sensor_readings` requires the JWT returned by `POST /auth`.

## CI
GitHub Actions runs the backend, mobile, and firmware pipelines when the matching
paths under `iot-academic-project/` change. Backend CI runs PHPStan and PHPUnit
as required checks.

Production is deployed by `deploy-production.yml`: it waits for approval on the
`production` GitHub Environment, triggers the Render deploy hook, then checks
`/health`. Render auto-deploy is disabled, and `production` can only be updated
through a reviewed pull request. See
[DEVELOPMENT.md](DEVELOPMENT.md#8-cicd-github-actions) for the one-time setup.
