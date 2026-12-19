# Course — M3 Event CRUD (Ibnu)

Date: 2026-12-15. Branch: `ibnu-events-mysql` (base e4b97a9). Written before the
first test, per tdd-lean; no `pvk` link in this workspace, so the course record
lives at `backend/src/events/DECISION.md`.

## Feature

`registerEventsRoutes(router, { authenticate, pool })` — four MySQL-native
Express endpoints for event CRUD, plus an additive MySQL 8 migration
(`backend/migrations/003_create_events_and_attendances.sql` for the `events`
table, extended by `backend/migrations/004_events_schedule_and_creator.sql` with
`description`, `schedule`, and `creator_id`) assuming
`users`, `user_groups`, and `memberships` from the backend setup migration, plus
a contract README with example payloads.

## Acceptance criteria

1. `GET /groups/:id/events` — active member of the group required; returns
   `{ data: [] }` when the group has no events; excludes events with
   `status = 'cancelled'`; no pagination.
2. `POST /groups/:id/events` — group Pengurus required; validates
   `window_close > window_open` (else INVALID_SCHEDULE), `radius_m >= 30`
   (else RADIUS_TOO_SMALL), valid lat/lng (else INVALID_LOCATION); `address`
   nullable and never rejected; created event has `status = 'published'` and
   `creator_id = req.user.id`; responds 201 with the created event including id
   and timestamps.
3. `GET /events/:id` — active member of the event's group required; unknown id
   returns 404 NOT_FOUND.
4. `PATCH /events/:id` — group Pengurus required; same validations as POST;
   may set `status = 'cancelled'`; last-write-wins (no lock, no version);
   response returns the updated event INCLUDING the window timestamps
   (`window_open`, `window_close`) for Khalifa's M8 reschedule.
5. Ids must match `/^[1-9]\d{0,19}$/` → 400 INVALID_REQUEST otherwise.
6. Error codes: UNAUTHENTICATED 401, FORBIDDEN 403, NOT_FOUND 404,
   INVALID_SCHEDULE, RADIUS_TOO_SMALL, INVALID_LOCATION, INVALID_REQUEST 400.
7. Tests run with zero infrastructure: `node --test
   backend/src/events/route.test.mjs`, injected fake pool, same shape as
   `backend/src/history/route.test.mjs`.

## Stop condition

`node --test backend/src/events/route.test.mjs` exits 0 with every criterion
above covered by a named test; files 1–5 of the brief exist; committed on
`ibnu-events-mysql` only, not pushed.

## Scope boundary (explicitly NOT built)

Mobile changes; attendance/history routes; Express server setup or migrations
owned by Affan; rekap/izin/notifications; geocoding (the server stores whatever
address it is given); pagination; optimistic locking; MySQL container tests.

## Reuse

- Handler-factory + fake-pool test shape: `backend/src/history/route.test.mjs`
  (`makeRes`, direct handler call, `pool.execute` capture).
- Access-join style (events JOIN user_groups JOIN memberships JOIN users,
  active status checks): `backend/src/attendance/route.mjs`. Duplicated inline
  per query per the brief; no shared access module extracted.
- Timestamp formatting via MySQL `DATE_FORMAT(... '%Y-%m-%dT%H:%i:%s.%fZ')`:
  `backend/src/history/route.mjs`.
- Coordinate validation bounds (`lat ∈ [-90,90]`, `lng ∈ [-180,180]`): mirrors
  `validCoordinates` in `backend/src/attendance/route.mjs`.
