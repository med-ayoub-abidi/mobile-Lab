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
GitHub Actions runs the backend, mobile, and firmware pipelines when the matching
paths under `iot-academic-project/` change. Backend CI runs PHPStan and PHPUnit
as required checks.

Production is deployed by `deploy-production.yml`: it waits for approval on the
`production` GitHub Environment, triggers the Render deploy hook, then checks
`/health`. Render auto-deploy is disabled, and `production` can only be updated
through a reviewed pull request. See
[DEVELOPMENT.md](DEVELOPMENT.md#8-cicd-github-actions) for the one-time setup.
