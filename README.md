# EduTrack Backend (Node.js · Express · MongoDB Atlas)

## Setup
```bash
cd backend
npm install
cp .env.example .env      # then fill MONGODB_URI and JWT_SECRET (never commit .env)
npm run dev               # http://localhost:5000/api/health
```
**MongoDB Atlas:** create a free cluster -> Database Access (user/password) -> Network Access (allow your IP, or 0.0.0.0/0 for a demo) -> Connect -> Drivers -> copy the connection string into `MONGODB_URI`.

## Roles (student / lecturer / admin)
One API, three roles. The role is stored on the **server** (`User.role`) and read from the database on every request, never from the client or the JWT.
- Public `POST /api/auth/register` always creates a **student** (a `role` in the body is ignored).
- Lecturers and students can also be created by an admin (`POST /api/admin/users`). Admins are created only by the seed script.
- First admin: add `ADMIN_EMAIL` / `ADMIN_PASSWORD` to `.env`, run `npm run seed:admin`, then delete `ADMIN_PASSWORD` from `.env`.
- Old databases: `npm run migrate:roles` (dry run) then `npm run migrate:roles -- --apply` (adds `role="student"` / `isActive=true`; never deletes anything).
- Courses and enrolment are **admin-only**; lecturers manage assignments/grading for their assigned courses; students see only their own enrolled courses and results (`GET /api/student/progress`). No join codes.
- Full details: [docs/ROLE_FEATURES.md](docs/ROLE_FEATURES.md).

## Tests
```bash
npm run test:unit          # no database needed (User model mocked; role logic tests use an in-memory fake of the models)
npm run test:integration   # needs MongoDB: downloads an in-memory server, or set TEST_MONGODB_URI
```

## API (all responses are JSON: `{ success, data | message, errors? }`)
All routes except `register`, `login` and `health` need `Authorization: Bearer <JWT>`. Data is always scoped to the logged-in user.

| Method | Path | Purpose | Success |
|---|---|---|---|
| GET | /api/health | reachability probe | 200 |
| POST | /api/auth/register | `{name,email,password,studentId?,program?}` | 201 `{token,user}` |
| POST | /api/auth/login | `{email,password}` | 200 `{token,user}` |
| GET | /api/auth/me | current user | 200 |
| GET/PUT | /api/users/profile | read / update `{name,studentId?,program?}` | 200 |
| GET | /api/{resource} | list (optional `?updatedSince=ISO`) | 200 |
| GET | /api/{resource}/:id | one record | 200 |
| POST | /api/{resource} | create (body includes `clientId`) | 201, or 200 + `duplicate:true` if `clientId` already exists |
| PUT | /api/{resource}/:id | update (optional `baseUpdatedAt`, `force`) | 200, 409 if server copy is newer |
| DELETE | /api/{resource}/:id | delete (courses cascade) | 200 |

`{resource}` = `courses`, `assignments`, `study-sessions`, `notes`, `events`.

Error codes: 400 validation/invalid id, 401 missing/invalid token or bad login, 404 not found (also for other users' records), 409 duplicate email or sync conflict (`serverVersion` returned), 500 server error.

### Request bodies
- **course**: `clientId, name, code, lecturer?, description?, startDate, endDate` (ISO dates, end >= start)
- **assignment**: `clientId, courseClientId, title, description?, dueDate, priority(low|medium|high), status(not_started|in_progress|completed)`
- **study-session**: `clientId, courseClientId, topic, date(yyyy-MM-dd), startTime(HH:mm), endTime, description?, completed?`
- **note**: `clientId, courseClientId?, title, content`
- **event**: `clientId, title, type(exam|class|event), date, startTime, endTime?, location?, description?`

### Why `clientId` and `baseUpdatedAt`?
`clientId` is the UUID the app generated offline. A unique index on `(userId, clientId)` makes POST idempotent, so a retried sync can never create duplicates. `baseUpdatedAt` is the server version the client last saw; if the server copy is newer the API answers 409 instead of overwriting it.

Note: passwords are hashed with **bcryptjs** (pure-JS bcrypt implementation, same algorithm and hash format as `bcrypt`, avoids native compilation).
