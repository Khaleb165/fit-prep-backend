# fit_prep_backend

Dart Frog backend for FitPrep.

## Phase 1

Implemented from the authentication architecture plan:

- User model
- Register endpoint
- Login endpoint
- JWT authentication middleware
- Password hashing with bcrypt

## Run Locally

```sh
dart_frog dev
```

Set a real JWT secret outside local development:

```sh
JWT_SECRET="replace-with-a-long-random-secret" dart_frog dev
```

For persistent users and plans, configure PostgreSQL and apply the schema:

```sh
cp .env.example .env
dart run bin/migrate.dart
```

In a deployed environment, set `DATABASE_URL_PROD`. Set
`DATABASE_AUTO_MIGRATE=true` if the server should apply the idempotent schema
on startup; the Docker image includes the schema file for this purpose.

## Endpoints

### `GET /`

Health/status endpoint.

### `POST /auth/register`

Body:

```json
{
  "username": "user",
  "email": "user@example.com",
  "password": "secret1",
  "name": "John Doe",
  "timezone": "Africa/Accra"
}
```

### `POST /auth/login`

Body:

```json
{
  "username": "user",
  "password": "secret1"
}
```

### `GET /auth/me`

Requires `Authorization: Bearer <token>`.

Login and registration return an access token and a `refresh_token`. POST the
refresh token as JSON to `/auth/refresh` to rotate it and receive a new pair.
Refresh sessions expire 30 days after login; a used token cannot refresh again.
POST the refresh token to `/auth/logout` to revoke its session. Access tokens
already issued remain valid until their normal expiry. If logout happens while
offline, local credentials are cleared but server revocation cannot be confirmed.
A lost refresh response can require signing in again; clients must not retry
refresh automatically.

Apply the updated `database/schema.sql` before deploying this backend when
automatic migration is disabled. Deploy the backend before the updated app.
Existing app sessions must sign in again to obtain a refresh token.


## Phase 2

Authenticated plan CRUD endpoints:

- `GET /plans`
- `POST /plans`
- `GET /plans/{id}`
- `PATCH /plans/{id}`
- `DELETE /plans/{id}`

All `/plans` endpoints require `Authorization: Bearer <token>`.

The plan request follows the Flutter creation flow:

```json
{
  "title": "Morning Workout Plan",
  "items": [{"id": "water", "title": "Water bottle", "is_checked": false}],
  "gym_session": "morning",
  "packing_time": "07:30",
  "reminder": "one_hour_before"
}
```

Plan responses also include `reminder_time`, derived from `packing_time` and
`reminder` (for this example, `06:30`). Times are recurring local wall times.
