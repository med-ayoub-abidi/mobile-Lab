# Greenhouse mobile app

The Flutter app displays the latest reading for each Symfony sensor and lets
you submit on/off commands for the irrigation pump, ventilation fan, and grow
light.

## Run locally

1. Start the Symfony and PostgreSQL services from the project directory:

   ```bash
   docker compose up -d --build
   docker compose exec backend composer install
   ```

2. From `mobile/`, fetch Flutter packages and run on an Android emulator:

   ```bash
   flutter pub get
   flutter run
   ```

The default API URL is `http://10.0.2.2:8000`, as used by the configured
development environment. Override it at build/run time with `API_BASE_URL`.
For example, this repository's Docker Compose currently publishes port `8080`:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

For an iOS simulator or a physical device, use the backend host address
reachable from that device, for example
`--dart-define=API_BASE_URL=http://<host-ip>:8080`. `localhost` on a phone refers
to the phone itself. The app stores the JWT using the platform secure storage
and restores unexpired sessions on launch. Use HTTPS for production.

## Backend integration

- Sign-in uses `POST /auth` with the account email and password; the returned
  JWT is stored securely and sent as a Bearer token with API requests.
- Create the account through the backend first; the backend does not currently
  expose a mobile registration flow.
- `GET /api/sensors` and `GET /api/measurements` populate the dashboard.
- `GET /api/devices` populates the device registry. The API does not associate
  sensors with devices; the app displays the two registries separately and
  does not expose the device API-token hash.
- `POST /api/commands` submits an actuator command as JSON-LD.
- Pull down to refresh readings. Command feedback means the backend accepted
  the request; it does not confirm that an ESP32 executed it.
- The Alerts tab evaluates current measurements using client-side rules:
  temperature above 35 °C and soil moisture below 20%. These checks only run
  for recognized Celsius and percentage units. Disabled device records and
  failed actuator commands are also shown from backend status. The backend
  does not currently provide alert history or push notifications.
- Profile displays an email/username claim when present in the authenticated
  JWT, lets you select the system/light/dark theme for the current app session,
  and shows the configured API URL and connection state. Notification
  preferences are unavailable because no notification service is configured.

The backend must be reachable from the device and have its API resources
available. Although the app sends its JWT, the backend currently has no
required access rule for `/api`; configure API authorization in Symfony before
relying on sign-in to restrict access to greenhouse data.

## Checks

```bash
flutter pub get
flutter analyze
flutter test
```
