<div align="center">

# 🎓 EduTrack

### Cross-Platform Student Academic Management App

One mobile app, three roles: **Student · Lecturer · Administrator**

![Flutter](https://img.shields.io/badge/Flutter-Dart-02569B?logo=flutter&logoColor=white)
![Node.js](https://img.shields.io/badge/Node.js-Express-339933?logo=nodedotjs&logoColor=white)
![MongoDB](https://img.shields.io/badge/MongoDB-Atlas-47A248?logo=mongodb&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-offline--first-003B57?logo=sqlite&logoColor=white)
![JWT](https://img.shields.io/badge/Auth-JWT%20%2B%20bcrypt-000000?logo=jsonwebtokens&logoColor=white)
![Tests](https://img.shields.io/badge/tests-89%20backend%20%7C%2063%20Flutter-brightgreen)
![License](https://img.shields.io/badge/license-MIT-blue)

CI6330 Mobile Application Development · Coursework 2 · Project area 3 – Education and Learning
**M Abdullah (E186364)**

[Live API](https://edutrack-backend-cw2.enzonic.dev/api/health) · [Release APK](#-downloads) · [Demo video](#-downloads) · [Report](#-downloads)

</div>

---

## 📖 Overview

EduTrack combines a personal **study planner** with a **role-based campus module**. Students plan their studies and see their marks and progress. Lecturers run their classes, set and grade assignments and follow each student. Administrators manage users, courses and enrolment.

The student planner is **offline-first**: changes are saved on the phone and synchronised when the connection returns. All permissions are enforced on the **server**.

<div align="center">
<img src="docs/images/use-case.png" alt="Use case diagram" width="380">
</div>

## ✨ Features

| 🎒 Student | 👩‍🏫 Lecturer | 🛠️ Administrator |
|---|---|---|
| Dashboard with progress, average mark and completion % | Dashboard of assigned courses | Dashboard with counts and recent activity |
| Planner: courses, assignments, study sessions, notes, calendar (full CRUD, offline) | Create, edit and delete class assignments | Create, edit, deactivate and delete users |
| My classes, announcements, submit work | Post announcements | Change role (student or lecturer) |
| My results and Progress (marks, feedback, average) | View submissions, grade with marks and feedback | Create, edit and delete courses |
| Sync Center with conflict resolution | View performance of each enrolled student | Assign lecturers, enrol and remove students |
| | Sees only own courses | Audit log of important actions |

> Lecturer and Admin operations, and submitting work, need a connection (online-only by design). Campus data (classes, results, progress) is cached read-only for offline viewing.

## 📱 Screenshots

<div align="center">
<table>
<tr>
<td align="center"><img src="docs/images/screen-login.jpg" width="170"><br><sub>Login</sub></td>
<td align="center"><img src="docs/images/screen-register.jpg" width="170"><br><sub>Register</sub></td>
<td align="center"><img src="docs/images/screen-dashboard.jpg" width="170"><br><sub>Student home</sub></td>
<td align="center"><img src="docs/images/screen-courses.jpg" width="170"><br><sub>Courses</sub></td>
</tr>
<tr>
<td align="center"><img src="docs/images/screen-tasks.jpg" width="170"><br><sub>Tasks</sub></td>
<td align="center"><img src="docs/images/screen-planner.jpg" width="170"><br><sub>Study planner</sub></td>
<td align="center"><img src="docs/images/screen-profile.jpg" width="170"><br><sub>Profile and sync</sub></td>
<td></td>
</tr>
</table>
</div>

<!-- Add your new screenshots to docs/images/ and uncomment this block.
<div align="center">
<table>
<tr>
<td align="center"><img src="docs/images/screen-my-results.jpg" width="170"><br><sub>My results</sub></td>
<td align="center"><img src="docs/images/screen-lecturer-dashboard.jpg" width="170"><br><sub>Lecturer dashboard</sub></td>
<td align="center"><img src="docs/images/screen-grading.jpg" width="170"><br><sub>Grading</sub></td>
<td align="center"><img src="docs/images/screen-admin-dashboard.jpg" width="170"><br><sub>Admin dashboard</sub></td>
</tr>
</table>
</div>
-->

### Wireframes (planned layouts)

<details>
<summary>Student planner</summary>
<img src="docs/images/wireframes-student.png" alt="Student wireframes">
</details>
<details>
<summary>Student campus and Lecturer</summary>
<img src="docs/images/wireframes-campus-lecturer.png" alt="Student campus and lecturer wireframes">
</details>
<details>
<summary>Administrator</summary>
<img src="docs/images/wireframes-admin.png" alt="Admin wireframes">
</details>

## 🏗️ Architecture

<div align="center">
<img src="docs/images/architecture.png" alt="System architecture" width="800">
</div>

- **App:** MVVM with a Repository layer. Views → ViewModels (Provider / ChangeNotifier) → Repositories → SQLite / Secure Storage / REST API.
- **API:** Routes → `auth` + `authorize(role)` middleware → Services → Mongoose models → MongoDB Atlas.
- **Role-based workflow:**

<div align="center">
<img src="docs/images/course-workflow.png" alt="Course workflow across the three roles" width="800">
</div>

## 🔄 Offline and online synchronisation

<div align="center">
<img src="docs/images/sync-flow.png" alt="Synchronisation flow" width="480">
</div>

1. Every change is saved to SQLite and added to `sync_queue` (status *pending*).
2. When the phone is online and `/api/health` answers, `SyncService` pushes the queue in dependency order.
3. New record → `POST` with a client-generated `clientId` (a retry cannot create a duplicate).
4. Edited record → `PUT` with `baseUpdatedAt`. A newer server copy returns **409** and nothing is overwritten.
5. Deleted record → `DELETE` (kept as a tombstone until the server confirms).
6. The app pulls server changes and updates the local database.
7. Errors are recorded and retried. Conflicts are resolved in the Sync Center (*Keep mine* / *Use server*).

## 🗄️ Database

12 MongoDB collections: `users`, `courses`, `assignments`, `studysessions`, `notes`, `events` (account and planner) and `officialcourses`, `enrollments`, `classassignments`, `submissions`, `announcements`, `auditlogs` (campus).

<details>
<summary>ER diagram</summary>
<img src="docs/images/er-diagram.png" alt="ER diagram">
</details>

## 🔐 Security and roles

- Public registration always creates a **student**. A `role` in the request is ignored.
- The role is read from the **database on every request**, never from the token or the client.
- Route groups use `auth` + `authorize(role)`: wrong role → **403**; another lecturer's course or a course the student is not enrolled in → **404**.
- Strict zod schemas reject unknown properties. Passwords are hashed with bcryptjs. Deactivated accounts lose access immediately.
- Secrets live only in `.env` (never committed). The first admin is created by `npm run seed:admin`, not through the public API.

<details>
<summary>Authentication sequence</summary>
<img src="docs/images/auth-sequence.png" alt="Authentication sequence">
</details>

## 🧰 Technology

| Layer | Technology |
|---|---|
| App | Flutter, Dart, Material 3, Provider, sqflite, flutter_secure_storage, connectivity_plus, http, fl_chart, uuid |
| API | Node.js, Express, Mongoose, jsonwebtoken, bcryptjs, zod, helmet, cors, express-rate-limit |
| Database | MongoDB Atlas, SQLite (on device) |
| Tests | Jest, supertest, flutter_test |
| Hosting / VCS | Enzonic, Git, GitHub |

## 🗂️ Repository layout

```
src/        Express API: routes, controllers, services, middleware, models, validators, utils
test/       Jest tests (unit and integration)
tools/      seed_admin.js, migrate_roles.js
frontend/   Flutter app (lib/: core, models, services, repositories, viewmodels, views, widgets)
docs/       documentation and images
```

## 🚀 Getting started

### Backend

```bash
npm install
cp .env.example .env        # fill MONGODB_URI and JWT_SECRET (never commit .env)
npm run dev                 # http://localhost:5000/api/health
```

Create the first administrator once:

```bash
# set ADMIN_EMAIL, ADMIN_PASSWORD and ADMIN_NAME in .env, then
npm run seed:admin
# remove ADMIN_PASSWORD from .env afterwards
```

### Flutter app

```bash
cd frontend
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000/api   # Android emulator
```

| Where the app runs | API address |
|---|---|
| Android emulator | `http://10.0.2.2:5000/api` |
| Physical phone, same Wi-Fi | `http://<PC LAN IP>:5000/api` (never `localhost`) |
| Deployed backend | `https://edutrack-backend-cw2.enzonic.dev/api` |

The server address can also be changed in the app (Profile → Server address).

```bash
flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk
```

## 🔌 API overview

All responses use `{ success, data | message, errors? }`. Everything except `register`, `login` and `health` needs `Authorization: Bearer <JWT>`.

| Group | Endpoints |
|---|---|
| Public | `POST /api/auth/register` · `POST /api/auth/login` · `GET /api/health` |
| Any role | `GET /api/auth/me` · `GET, PUT /api/users/profile` |
| Student | `/api/courses`, `/assignments`, `/study-sessions`, `/notes`, `/events` (CRUD) · `GET /api/student/courses`, `/progress`, `/announcements` · `PUT /api/student/assignments/:id/submission` |
| Lecturer | `/api/lecturer/dashboard`, `/courses` · assignments and announcements CRUD · `GET /assignments/:id/submissions` · `PUT /submissions/:id/grade` · student performance |
| Admin | `/api/admin/overview`, `/audit-logs` · `/users` (CRUD, role, status) · `/courses` (CRUD, lecturer, enrolments) |

Status codes: `400` validation · `401` missing or bad token or login · `403` wrong role or deactivated · `404` not found or not yours · `409` duplicate or sync conflict · `503` database not ready.

## 🧪 Tests

```bash
npm run test:unit            # backend: 5 suites, 89 tests, no database needed
cd frontend && flutter test  # app: 63 tests
flutter analyze              # 0 errors, 0 warnings (info hints only)
```

`npm run test:integration` needs a separate MongoDB test database. It has been written but **has not been run yet**.

## ⚠️ Known limitations

- Android only (iOS not built or tested).
- Lecturer, Admin and submission features need a connection.
- Requests are slower than ideal because the host and the database are in different regions.
- Integration tests are not yet executed.

## 📥 Downloads

| Item | Link |
|---|---|
| Release APK | _add Google Drive link (Anyone with the link – Viewer)_ |
| Demo video | _add link_ |
| Presentation | _add link_ |
| Technical report | _add link_ |

## 🌿 Version control

Work was done on feature branches (`feature/roles-admin-lecturer`, `fix/restart-retry`, `perf/pool`) and merged into `main` after the tests passed. `backup-main-before-roles` keeps the earlier student-only version.

## 📄 Licence

MIT
