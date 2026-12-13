# EduTrack – Roles, Panels and API (Student · Lecturer · Admin)

One Flutter app, one Node/Express API, one MongoDB database. After login the **role returned by the server** decides which panel opens.

```mermaid
flowchart LR
  A[Login screen] -->|POST /api/auth/login| B[(API + MongoDB)]
  B -->|token + user.role| C{AuthGate}
  C -->|student| S[Student panel<br/>planner + My classes]
  C -->|lecturer| L[Lecturer panel]
  C -->|admin| M[Admin panel]
```

## 1. Authorization model

| Rule | Where it is enforced |
|---|---|
| Role lives in `User.role` (`student` default, `lecturer`, `admin`) | `backend/src/models/User.js` |
| Role is read from the **database** for every request (a promotion/demotion applies immediately; the client cannot forge it) | `middleware/auth.js` → `req.user` |
| `authorize('admin')` etc. guards whole route groups | `middleware/authorize.js`, `routes/*.routes.js` |
| Public registration always creates a student; `role` in the body is ignored | `controllers/auth.controller.js` |
| Profile edit cannot change role (field not read) | `controllers/user.controller.js` |
| Deactivated account (`isActive:false`) cannot log in and existing tokens stop working (403) | `auth.controller.js`, `middleware/auth.js` |
| Admin cannot create/promote another admin through the API; cannot change, deactivate or delete themselves or other admins | `services/admin.service.js` |
| Lecturer sees only courses assigned to them; another lecturer's course answers **404** | `services/lecturer.service.js` (`ownCourse`) |
| Student sees only classes they are enrolled in; others answer **404**; a student never receives another student's submission | `services/student.service.js` |
| All request bodies are validated with strict zod schemas (unknown fields → 400) | `validators/schemas.js` |
| Admin actions are written to an append-only audit log (no passwords/tokens) | `services/audit.service.js` |

The private student planner API (`/api/courses`, `/assignments`, `/study-sessions`, `/notes`, `/events`) is now student-only.

## 2. Data model

Existing collections are unchanged. New collections (names prefixed to avoid clashing with the student's private planner):

| Collection | Purpose | Key indexes |
|---|---|---|
| `users` (+`role`, `isActive`) | all accounts | `email` unique, `role` |
| `officialcourses` | institution courses (code, name, lecturer) | `code` unique |
| `enrollments` | student ↔ course | `(courseId, studentId)` unique |
| `classassignments` | assignments published by a lecturer | `courseId` |
| `submissions` | student work + marks/feedback | `(assignmentId, studentId)` unique |
| `announcements` | lecturer announcements | `courseId` |
| `auditlogs` | admin audit trail | `createdAt` |

**Why separate "official" courses?** The student's planner courses are private, offline-first records keyed by a client-generated id and synchronised with conflict handling. Institution courses are shared, server-owned records. Merging the two would break the offline sync design, so they are kept separate (the safest backward-compatible choice).

**Migration** (non-destructive): `npm run migrate:roles` (dry run) / `-- --apply`. Accounts without a `role` are treated as students even before the migration runs.

## 3. API (all JSON `{ success, data | message, errors? }`)

### Admin – `Authorization: Bearer <admin JWT>`
| Method | Path | Purpose |
|---|---|---|
| GET | /api/admin/overview | counts (students, lecturers, admins, inactive, courses, assignments, submissions, enrolments) + recent audit entries |
| GET | /api/admin/audit-logs?page&limit | audit trail |
| GET | /api/admin/users?role&search&page&limit | list/search users |
| POST | /api/admin/users | create `student` or `lecturer` `{name,email,password,role,studentId?,program?}` |
| PUT | /api/admin/users/:id | edit name / studentId / program |
| PATCH | /api/admin/users/:id/role | `{role: student|lecturer}` |
| PATCH | /api/admin/users/:id/status | `{isActive: bool}` |
| DELETE | /api/admin/users/:id | delete user + their planner data, enrolments, submissions |
| GET/POST | /api/admin/courses | list (search, pagination) / create `{code,name,description?}` |
| PUT/DELETE | /api/admin/courses/:id | edit / delete (cascades assignments, submissions, announcements, enrolments) |
| PATCH | /api/admin/courses/:id/lecturer | `{lecturerId | null}` |
| GET | /api/admin/courses/:id/students | enrolled students |
| POST/DELETE | /api/admin/courses/:id/enrollments[/:studentId] | enrol / remove |

### Lecturer
| Method | Path | Purpose |
|---|---|---|
| GET | /api/lecturer/dashboard | counts + recent submissions + latest announcements |
| GET | /api/lecturer/courses | courses assigned to this lecturer (lecturers cannot create/edit/delete courses; those routes do not exist) |
| GET | /api/lecturer/courses/:id/students | roster with submitted/graded counts, completion % and average % (no private planner data) |
| GET | /api/lecturer/courses/:id/students/:studentId | one student's performance: every assignment with status, marks, feedback, completion %, average % (404 if not the lecturer's course or student not enrolled) |
| GET/POST | /api/lecturer/courses/:id/assignments | list / create `{title,description?,dueDate,maxMarks?}` |
| PUT/DELETE | /api/lecturer/assignments/:id | edit / delete (deletes its submissions) |
| GET | /api/lecturer/assignments/:id/submissions | submissions |
| PUT | /api/lecturer/submissions/:id/grade | `{marks, feedback?}` (marks ≤ maxMarks) |
| GET/POST | /api/lecturer/courses/:id/announcements | list / create |
| PUT/DELETE | /api/lecturer/announcements/:id | edit / delete |

### Student
| Method | Path | Purpose |
|---|---|---|
| GET | /api/student/courses | courses the admin enrolled the student in (self-enrolment and leaving were removed: only an admin enrols) |
| GET | /api/student/progress | the student's OWN results: overall + per course completion %, average %, average marks, each assignment's marks and feedback |
| GET | /api/student/courses/:id/assignments | assignments + the student's own submission |
| PUT | /api/student/assignments/:id/submission | `{text}` create/replace until graded (then 409) |
| GET | /api/student/announcements | announcements of joined classes |

## 4. Flutter structure (frontend/lib)
- `models/user.dart` (role), `models/campus.dart` (campus models)
- `repositories/{admin,lecturer,student_campus}_repository.dart`
- `services/database/api_cache.dart` (+ SQLite v2 `api_cache` table)
- `views/lecturer/*`, `views/admin/*`, `views/campus/*` (student classes), `views/auth/auth_gate.dart` (role → panel)
- Lecturer/admin screens use repository + `AsyncView` (online only). The student planner keeps the original MVVM + Provider + SQLite sync design.

## 5. Offline behaviour (what is and is not offline)
| Feature | Offline |
|---|---|
| Student planner (courses, tasks, sessions, notes, events) | Full: create/edit/delete offline, queued and synced (unchanged) |
| Student classes / assignments / announcements | **Read-only from cache** (last successful load) with an "offline" notice |
| Academic results (marks, average, completion) | **Read-only from cache** (last successful load) |
| Submit/update work | **Online only** (not queued) |
| Lecturer and admin panels | **Online only** – administrative and grading actions are never queued offline |

## 6. Registration "took too long" fix
- Auth endpoints use a 30 s limit (bcrypt on shared hosting can exceed 12 s under load); other calls keep 12 s.
- Sign-in no longer waits for local session set-up/sync; failures there are logged and cannot turn a successful sign-in into an error.
- If the register answer is lost, the app logs in with the same credentials instead of retrying (no duplicate accounts); the user gets a clear message otherwise.
- Backend bcrypt cost default is now 10 (OWASP minimum recommendation; override with `BCRYPT_ROUNDS`). **Check Enzonic's env: if `BCRYPT_ROUNDS=12` is set there, change/remove it.**
- Debug builds print `[api]` / `[auth]` timing lines (method, path, status, milliseconds; never bodies or tokens).
- The exact cause could not be measured from the sandbox (the live API is not reachable from it). Run the app in debug mode and read the `[api] POST /auth/register -> 201 in …ms` line to see which stage is slow.

## 7. Tests
| Suite | What | Status in the sandbox |
|---|---|---|
| `backend/test/unit/*` (5 suites) | 63 earlier + 26 role-logic tests | **89/89 passed** (fake in-memory models, no MongoDB) |
| `backend/test/integration/*` | real MongoDB (unique indexes, cascades, role flow) | **Not run** – needs `TEST_MONGODB_URI` (use a separate test database; it is dropped) |
| `frontend/test/*` | auth/roles, offline cache, DB upgrade, role navigation + earlier tests | **Not run** – the sandbox has no Flutter SDK. Run `flutter analyze` and `flutter test` |

## 8. Known limitations
- Flutter code was syntax-checked with a parser only; it has **not** been compiled or analysed. Expect to fix small compile errors on the first `flutter analyze`.
- Lists in the admin panel load the first 30 items and rely on search; the audit log has "load more".
- Submissions are text only (no file upload).
- No push notifications; announcements are fetched when the screen opens.
- No password reset / e-mail verification flow.
- `npm audit --omit=dev` currently reports advisories in the `mongodb` driver pulled in by `mongoose` (not changed here; see the hand-over notes).

## 7. Course, enrolment and progress rules (final decisions)
- Only **admin** creates, edits, deletes courses, assigns lecturers and enrols/removes students (`/api/admin/...`). Lecturers get 403/404 on those; students 403.
- Lecturers create/edit/delete **assignments** (and announcements) only in courses assigned to them; others answer 404.
- Join codes were removed (no `joinCode` field, no `/api/student/enroll`).
- Progress: `completionPercent = submitted / total assignments`; `averagePercent` = mean of marks/maxMarks over graded work only (`null` when nothing graded). Students read only their own submissions (queries are filtered by the authenticated user id).
- Existing database note: if a database already contains `officialcourses` created by an earlier build of this branch, drop the obsolete unique index once, otherwise a second course without `joinCode` would clash: `db.officialcourses.dropIndex('joinCode_1')` (mongosh). Nothing else is deleted; old `joinCode` values are simply ignored.
