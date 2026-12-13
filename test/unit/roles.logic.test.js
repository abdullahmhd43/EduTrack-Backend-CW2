/**
 * Role-based access + business-rule tests (admin / lecturer / student).
 *
 * Runs the REAL routes, middleware, controllers, services and zod schemas. Only the Mongoose models are
 * replaced by an in-memory fake (test/helpers/fakeModels.js), so this runs without MongoDB.
 * It proves the logic, NOT MongoDB-specific behaviour: that is covered by test/integration/roles.integration.test.js.
 */
process.env.NODE_ENV = 'test';
const bcrypt = require('bcryptjs');
const request = require('supertest');
const fake = require('../helpers/fakeModels');

const M = fake.install(jest);
const { createApp } = require('../../src/app');
const { signToken } = require('../../src/utils/token');

const app = createApp();
const PASS = 'Passw0rdX';

let seq = 0;
async function mkUser(role, over = {}) {
  seq += 1;
  const u = await M.User.create({
    name: `${role} ${seq}`, email: `${role}${seq}@example.com`, passwordHash: await bcrypt.hash(PASS, 4), role, ...over,
  });
  return { user: u, id: String(u._id), token: signToken(u._id), email: u.email };
}
const call = (method, url, token, body) => {
  let r = request(app)[method](url);
  if (token) r = r.set('Authorization', `Bearer ${token}`);
  return body === undefined ? r : r.send(body);
};
const future = () => new Date(Date.now() + 7 * 864e5).toISOString();

beforeEach(() => Object.values(M).forEach((m) => m._reset()));

describe('authentication & role integrity', () => {
  test('public registration always creates a student, even if a role is sent', async () => {
    const res = await call('post', '/api/auth/register', null, { name: 'Eve Hacker', email: 'eve@example.com', password: PASS, role: 'admin' });
    expect(res.status).toBe(201);
    expect(res.body.data.user.role).toBe('student');
    expect(M.User._all()[0].role).toBe('student');
  });

  test('login returns the role from the database', async () => {
    const lec = await mkUser('lecturer');
    const res = await call('post', '/api/auth/login', null, { email: lec.email, password: PASS });
    expect(res.status).toBe(200);
    expect(res.body.data.user.role).toBe('lecturer');
    expect(res.body.data.user.passwordHash).toBeUndefined();
  });

  test('wrong password -> 401 with the same message as unknown email', async () => {
    const s = await mkUser('student');
    const a = await call('post', '/api/auth/login', null, { email: s.email, password: 'WrongPass1' });
    const b = await call('post', '/api/auth/login', null, { email: 'nobody@example.com', password: 'WrongPass1' });
    expect(a.status).toBe(401);
    expect(a.body.message).toBe(b.body.message);
  });

  test('deactivated user cannot log in and an existing token stops working', async () => {
    const s = await mkUser('student');
    const ok = await call('get', '/api/auth/me', s.token);
    expect(ok.status).toBe(200);
    const rec = await M.User.findById(s.id);
    rec.isActive = false;
    await rec.save();
    expect((await call('get', '/api/auth/me', s.token)).status).toBe(403);
    expect((await call('post', '/api/auth/login', null, { email: s.email, password: PASS })).status).toBe(403);
  });

  test('a user cannot change their own role through the profile API', async () => {
    const s = await mkUser('student');
    const res = await call('put', '/api/users/profile', s.token, { name: 'New Name', role: 'admin' });
    expect(res.status).toBe(200);
    expect((await M.User.findById(s.id)).role).toBe('student');
  });
});

describe('route protection by role', () => {
  test('401 without token, 403 for the wrong role, 200 for the right role', async () => {
    const admin = await mkUser('admin'); const lec = await mkUser('lecturer'); const stu = await mkUser('student');
    expect((await call('get', '/api/admin/overview')).status).toBe(401);
    expect((await call('get', '/api/admin/overview', stu.token)).status).toBe(403);
    expect((await call('get', '/api/admin/overview', lec.token)).status).toBe(403);
    expect((await call('get', '/api/admin/overview', admin.token)).status).toBe(200);

    expect((await call('get', '/api/lecturer/dashboard', stu.token)).status).toBe(403);
    expect((await call('get', '/api/lecturer/dashboard', admin.token)).status).toBe(403);
    expect((await call('get', '/api/lecturer/dashboard', lec.token)).status).toBe(200);

    expect((await call('get', '/api/student/courses', lec.token)).status).toBe(403);
    expect((await call('get', '/api/student/courses', stu.token)).status).toBe(200);
  });

  test('the private student planner API is student-only', async () => {
    const admin = await mkUser('admin'); const stu = await mkUser('student');
    expect((await call('get', '/api/courses', admin.token)).status).toBe(403);
    expect((await call('get', '/api/courses', stu.token)).status).toBe(200);
  });
});

describe('admin: users', () => {
  test('admin creates a lecturer who can then log in; passwords never returned', async () => {
    const admin = await mkUser('admin');
    const res = await call('post', '/api/admin/users', admin.token, { name: 'Dr Smith', email: 'smith@uni.edu', password: PASS, role: 'lecturer' });
    expect(res.status).toBe(201);
    expect(res.body.data.role).toBe('lecturer');
    expect(JSON.stringify(res.body)).not.toMatch(/passwordHash|Passw0rdX/);
    const login = await call('post', '/api/auth/login', null, { email: 'smith@uni.edu', password: PASS });
    expect(login.status).toBe(200);
    expect(login.body.data.user.role).toBe('lecturer');
  });

  test('cannot create an admin through the API, duplicate email -> 409, weak password -> 400', async () => {
    const admin = await mkUser('admin');
    const base = { name: 'Some One', email: 'x@uni.edu', password: PASS };
    expect((await call('post', '/api/admin/users', admin.token, { ...base, role: 'admin' })).status).toBe(400);
    expect((await call('post', '/api/admin/users', admin.token, { ...base, role: 'student', password: '123' })).status).toBe(400);
    expect((await call('post', '/api/admin/users', admin.token, { ...base, role: 'student' })).status).toBe(201);
    expect((await call('post', '/api/admin/users', admin.token, { ...base, role: 'student' })).status).toBe(409);
  });

  test('role change: student <-> lecturer only; never admin, never yourself, never another admin', async () => {
    const admin = await mkUser('admin'); const other = await mkUser('admin'); const stu = await mkUser('student');
    const up = await call('patch', `/api/admin/users/${stu.id}/role`, admin.token, { role: 'lecturer' });
    expect(up.status).toBe(200);
    expect(up.body.data.role).toBe('lecturer');
    expect((await call('patch', `/api/admin/users/${stu.id}/role`, admin.token, { role: 'admin' })).status).toBe(400);
    expect((await call('patch', `/api/admin/users/${admin.id}/role`, admin.token, { role: 'student' })).status).toBe(403);
    expect((await call('patch', `/api/admin/users/${other.id}/role`, admin.token, { role: 'student' })).status).toBe(403);
  });

  test('deactivate / reactivate, and an invalid id -> 400, unknown id -> 404', async () => {
    const admin = await mkUser('admin'); const stu = await mkUser('student');
    expect((await call('patch', `/api/admin/users/${stu.id}/status`, admin.token, { isActive: false })).body.data.isActive).toBe(false);
    expect((await call('get', '/api/auth/me', stu.token)).status).toBe(403);
    expect((await call('patch', `/api/admin/users/${stu.id}/status`, admin.token, { isActive: true })).body.data.isActive).toBe(true);
    expect((await call('get', '/api/auth/me', stu.token)).status).toBe(200);
    expect((await call('patch', '/api/admin/users/not-an-id/status', admin.token, { isActive: false })).status).toBe(400);
    expect((await call('patch', '/api/admin/users/64b000000000000000000009/status', admin.token, { isActive: false })).status).toBe(404);
  });

  test('list: search, role filter, pagination, regex characters are escaped', async () => {
    const admin = await mkUser('admin');
    await mkUser('student', { name: 'Alice Perera' }); await mkUser('student', { name: 'Bob Silva' }); await mkUser('lecturer', { name: 'Dr Alice' });
    const all = await call('get', '/api/admin/users', admin.token);
    expect(all.body.data.total).toBe(4);
    const alice = await call('get', '/api/admin/users?search=alice', admin.token);
    expect(alice.body.data.items.map((u) => u.name).sort()).toEqual(['Alice Perera', 'Dr Alice']);
    const lecs = await call('get', '/api/admin/users?role=lecturer', admin.token);
    expect(lecs.body.data.items).toHaveLength(1);
    const page = await call('get', '/api/admin/users?limit=2&page=2', admin.token);
    expect(page.body.data.items).toHaveLength(2);
    const evil = await call('get', `/api/admin/users?search=${encodeURIComponent('.*(')}`, admin.token);
    expect(evil.status).toBe(200);
    expect(evil.body.data.items).toHaveLength(0);
  });

  test('legacy users without a role field are treated as students', async () => {
    const admin = await mkUser('admin');
    await M.User.create({ name: 'Legacy', email: 'legacy@example.com', passwordHash: 'x', role: undefined });
    const list = await call('get', '/api/admin/users?role=student', admin.token);
    expect(list.body.data.items.map((u) => u.email)).toContain('legacy@example.com');
  });

  test('deleting a user removes their private data, enrolments and submissions; cannot delete self/admin', async () => {
    const admin = await mkUser('admin'); const other = await mkUser('admin'); const stu = await mkUser('student');
    await M.Course.create({ userId: stu.user._id, clientId: 'c1', name: 'Mine' });
    const course = (await call('post', '/api/admin/courses', admin.token, { code: 'ci1', name: 'Intro' })).body.data;
    await call('post', `/api/admin/courses/${course.id}/enrollments`, admin.token, { studentId: stu.id });
    await M.Submission.create({ assignmentId: stu.user._id, courseId: course.id, studentId: stu.user._id, text: 'x' });
    expect((await call('delete', `/api/admin/users/${stu.id}`, admin.token)).status).toBe(200);
    expect(M.User._all().find((u) => String(u._id) === stu.id)).toBeUndefined();
    expect(M.Course._all()).toHaveLength(0);
    expect(M.Enrollment._all()).toHaveLength(0);
    expect(M.Submission._all()).toHaveLength(0);
    expect((await call('delete', `/api/admin/users/${admin.id}`, admin.token)).status).toBe(403);
    expect((await call('delete', `/api/admin/users/${other.id}`, admin.token)).status).toBe(403);
  });
});

describe('admin: courses, enrolment, audit', () => {
  test('create (code upper-cased, no join code), duplicate code 409, assign lecturer rules, enrol rules', async () => {
    const admin = await mkUser('admin'); const lec = await mkUser('lecturer'); const stu = await mkUser('student');
    const created = await call('post', '/api/admin/courses', admin.token, { code: 'ci6330', name: 'Mobile Dev' });
    expect(created.status).toBe(201);
    expect(created.body.data.code).toBe('CI6330');
    expect(created.body.data.joinCode).toBeUndefined();
    expect((await call('post', '/api/admin/courses', admin.token, { code: 'CI6330', name: 'Dup' })).status).toBe(409);
    const id = created.body.data.id;

    expect((await call('patch', `/api/admin/courses/${id}/lecturer`, admin.token, { lecturerId: stu.id })).status).toBe(400);
    const assigned = await call('patch', `/api/admin/courses/${id}/lecturer`, admin.token, { lecturerId: lec.id });
    expect(assigned.body.data.lecturer.name).toBe(lec.user.name);

    expect((await call('post', `/api/admin/courses/${id}/enrollments`, admin.token, { studentId: lec.id })).status).toBe(400);
    expect((await call('post', `/api/admin/courses/${id}/enrollments`, admin.token, { studentId: stu.id })).status).toBe(201);
    expect((await call('post', `/api/admin/courses/${id}/enrollments`, admin.token, { studentId: stu.id })).status).toBe(201); // idempotent
    expect(M.Enrollment._all()).toHaveLength(1);
    const students = await call('get', `/api/admin/courses/${id}/students`, admin.token);
    expect(students.body.data).toHaveLength(1);
    expect((await call('delete', `/api/admin/courses/${id}/enrollments/${stu.id}`, admin.token)).status).toBe(200);
    expect(M.Enrollment._all()).toHaveLength(0);
  });

  test('deleting a course removes its assignments, submissions, announcements and enrolments', async () => {
    const admin = await mkUser('admin'); const lec = await mkUser('lecturer'); const stu = await mkUser('student');
    const c = (await call('post', '/api/admin/courses', admin.token, { code: 'DEL1', name: 'To delete' })).body.data;
    await call('patch', `/api/admin/courses/${c.id}/lecturer`, admin.token, { lecturerId: lec.id });
    await call('post', `/api/admin/courses/${c.id}/enrollments`, admin.token, { studentId: stu.id });
    const a = (await call('post', `/api/lecturer/courses/${c.id}/assignments`, lec.token, { title: 'HW', dueDate: future() })).body.data;
    await call('put', `/api/student/assignments/${a.id}/submission`, stu.token, { text: 'done' });
    await call('post', `/api/lecturer/courses/${c.id}/announcements`, lec.token, { title: 'Hi', message: 'Welcome' });
    expect((await call('delete', `/api/admin/courses/${c.id}`, admin.token)).status).toBe(200);
    [M.OfficialCourse, M.ClassAssignment, M.Submission, M.Announcement, M.Enrollment].forEach((m) => expect(m._all()).toHaveLength(0));
  });

  test('important admin actions are written to the audit log (no secrets inside)', async () => {
    const admin = await mkUser('admin');
    await call('post', '/api/admin/users', admin.token, { name: 'Dr Audit', email: 'audit@uni.edu', password: PASS, role: 'lecturer' });
    const stu = await mkUser('student');
    await call('patch', `/api/admin/users/${stu.id}/status`, admin.token, { isActive: false });
    const logs = await call('get', '/api/admin/audit-logs', admin.token);
    expect(logs.body.data.items.map((l) => l.action)).toEqual(expect.arrayContaining(['user.create', 'user.deactivate']));
    expect(JSON.stringify(logs.body)).not.toMatch(/Passw0rdX|passwordHash/);
    const ov = await call('get', '/api/admin/overview', admin.token);
    expect(ov.body.data.users).toMatchObject({ lecturers: 1, admins: 1, students: 1, inactive: 1 });
    expect(ov.body.data.recentActivity.length).toBeGreaterThan(0);
  });
});

describe('lecturer: only their own courses', () => {
  async function setup() {
    const admin = await mkUser('admin'); const lecA = await mkUser('lecturer'); const lecB = await mkUser('lecturer');
    const stu = await mkUser('student');
    const cA = (await call('post', '/api/admin/courses', admin.token, { code: 'AAA1', name: 'A course' })).body.data;
    const cB = (await call('post', '/api/admin/courses', admin.token, { code: 'BBB1', name: 'B course' })).body.data;
    await call('patch', `/api/admin/courses/${cA.id}/lecturer`, admin.token, { lecturerId: lecA.id });
    await call('patch', `/api/admin/courses/${cB.id}/lecturer`, admin.token, { lecturerId: lecB.id });
    await call('post', `/api/admin/courses/${cA.id}/enrollments`, admin.token, { studentId: stu.id });
    return { admin, lecA, lecB, stu, cA, cB };
  }

  test('lists only assigned courses; another lecturer\'s course answers 404 everywhere', async () => {
    const { lecA, cA, cB } = await setup();
    const list = await call('get', '/api/lecturer/courses', lecA.token);
    expect(list.body.data.map((c) => c.code)).toEqual(['AAA1']);
    for (const [m, p, b] of [
      ['get', `/api/lecturer/courses/${cB.id}/students`], ['get', `/api/lecturer/courses/${cB.id}/assignments`],
      ['post', `/api/lecturer/courses/${cB.id}/assignments`, { title: 'x', dueDate: future() }],
      ['get', `/api/lecturer/courses/${cB.id}/announcements`], ['put', `/api/lecturer/courses/${cB.id}`, { name: 'hijack' }],
    ]) {
      // eslint-disable-next-line no-await-in-loop
      expect((await call(m, p, lecA.token, b)).status).toBe(404);
    }
    expect((await M.OfficialCourse.findById(cB.id)).name).toBe('B course');
    expect((await call('get', `/api/lecturer/courses/${cA.id}/students`, lecA.token)).body.data.students).toHaveLength(1);
  });

  test('assignment CRUD with validation, and cannot edit/delete another lecturer\'s assignment', async () => {
    const { lecA, lecB, cA } = await setup();
    expect((await call('post', `/api/lecturer/courses/${cA.id}/assignments`, lecA.token, { title: '', dueDate: future() })).status).toBe(400);
    expect((await call('post', `/api/lecturer/courses/${cA.id}/assignments`, lecA.token, { title: 'T', dueDate: 'soon' })).status).toBe(400);
    const a = (await call('post', `/api/lecturer/courses/${cA.id}/assignments`, lecA.token, { title: 'Essay', dueDate: future(), maxMarks: 50 })).body.data;
    expect(a.maxMarks).toBe(50);
    expect((await call('put', `/api/lecturer/assignments/${a.id}`, lecB.token, { title: 'Hacked', dueDate: future() })).status).toBe(404);
    expect((await call('delete', `/api/lecturer/assignments/${a.id}`, lecB.token)).status).toBe(404);
    const upd = await call('put', `/api/lecturer/assignments/${a.id}`, lecA.token, { title: 'Essay v2', dueDate: future(), maxMarks: 60 });
    expect(upd.body.data.title).toBe('Essay v2');
    expect((await call('get', `/api/lecturer/courses/${cA.id}/assignments`, lecA.token)).body.data[0].title).toBe('Essay v2');
    expect((await call('delete', `/api/lecturer/assignments/${a.id}`, lecA.token)).status).toBe(200);
    expect(M.ClassAssignment._all()).toHaveLength(0);
  });

  test('lecturers can NOT create, edit or delete courses (admin only)', async () => {
    const lec = await mkUser('lecturer'); const admin = await mkUser('admin');
    const c = (await call('post', '/api/admin/courses', admin.token, { code: 'ADM1', name: 'Admin made', lecturerId: undefined })).body.data;
    await call('patch', `/api/admin/courses/${c.id}/lecturer`, admin.token, { lecturerId: lec.id });
    expect((await call('post', '/api/lecturer/courses', lec.token, { code: 'lec1', name: 'Mine' })).status).toBe(404);
    expect((await call('put', `/api/lecturer/courses/${c.id}`, lec.token, { name: 'Renamed' })).status).toBe(404);
    expect((await call('delete', `/api/lecturer/courses/${c.id}`, lec.token)).status).toBe(404);
    for (const m of ['post', 'put', 'delete']) {
      const url = m === 'post' ? '/api/admin/courses' : `/api/admin/courses/${c.id}`;
      expect((await call(m, url, lec.token, { code: 'X1', name: 'x' })).status).toBe(403);
    }
    expect(M.OfficialCourse._all().find((x) => x.name === 'Renamed')).toBeUndefined();
  });

  test('announcements: lecturer CRUD; only enrolled students see them', async () => {
    const { lecA, stu, cA, admin } = await setup();
    const other = await mkUser('student');
    const ann = (await call('post', `/api/lecturer/courses/${cA.id}/announcements`, lecA.token, { title: 'Exam', message: 'Friday 9am' })).body.data;
    expect((await call('get', '/api/student/announcements', stu.token)).body.data.map((a) => a.title)).toEqual(['Exam']);
    expect((await call('get', '/api/student/announcements', other.token)).body.data).toEqual([]);
    expect((await call('put', `/api/lecturer/announcements/${ann.id}`, lecA.token, { title: 'Exam moved', message: 'Monday' })).body.data.title).toBe('Exam moved');
    expect((await call('delete', `/api/lecturer/announcements/${ann.id}`, lecA.token)).status).toBe(200);
    expect(M.Announcement._all()).toHaveLength(0);
    expect(admin).toBeTruthy();
  });
});

describe('student: enrol, submit, grading flow', () => {
  async function setup() {
    const admin = await mkUser('admin'); const lec = await mkUser('lecturer'); const lec2 = await mkUser('lecturer');
    const stu = await mkUser('student'); const stu2 = await mkUser('student');
    const c = (await call('post', '/api/admin/courses', admin.token, { code: 'FLOW1', name: 'Flow' })).body.data;
    await call('patch', `/api/admin/courses/${c.id}/lecturer`, admin.token, { lecturerId: lec.id });
    const a = (await call('post', `/api/lecturer/courses/${c.id}/assignments`, lec.token, { title: 'Report', dueDate: future(), maxMarks: 20 })).body.data;
    return { admin, lec, lec2, stu, stu2, c, a };
  }

  test('students cannot self-enrol (join-code route removed); only admin enrolment shows courses', async () => {
    const { admin, stu, c } = await setup();
    expect((await call('post', '/api/student/enroll', stu.token, { joinCode: 'ABC234' })).status).toBe(404);
    expect((await call('post', '/api/admin/courses/' + c.id + '/enrollments', stu.token, { studentId: stu.id })).status).toBe(403);
    expect((await call('get', '/api/student/courses', stu.token)).body.data).toEqual([]);
    expect((await call('post', `/api/admin/courses/${c.id}/enrollments`, admin.token, { studentId: stu.id })).status).toBe(201);
    const mine = await call('get', '/api/student/courses', stu.token);
    expect(mine.body.data).toHaveLength(1);
    expect(mine.body.data[0].lecturer.name).toBeTruthy();
    expect(mine.body.data[0].joinCode).toBeUndefined();
    expect((await call('delete', `/api/student/courses/${c.id}`, stu.token)).status).toBe(404); // students cannot leave either
  });

  test('students cannot see or submit to a course they are not enrolled in', async () => {
    const { stu, c, a } = await setup();
    expect((await call('get', `/api/student/courses/${c.id}/assignments`, stu.token)).status).toBe(404);
    expect((await call('put', `/api/student/assignments/${a.id}/submission`, stu.token, { text: 'sneaky' })).status).toBe(404);
  });

  test('submit, resubmit before grading, lecturer grades, graded work is locked and visible to its owner only', async () => {
    const { admin, stu, stu2, lec, lec2, c, a } = await setup();
    await call('post', `/api/admin/courses/${c.id}/enrollments`, admin.token, { studentId: stu.id });
    await call('post', `/api/admin/courses/${c.id}/enrollments`, admin.token, { studentId: stu2.id });

    expect((await call('put', `/api/student/assignments/${a.id}/submission`, stu.token, { text: '' })).status).toBe(400);
    const s1 = await call('put', `/api/student/assignments/${a.id}/submission`, stu.token, { text: 'first draft' });
    expect(s1.status).toBe(200);
    await call('put', `/api/student/assignments/${a.id}/submission`, stu.token, { text: 'second draft' });
    expect(M.Submission._all()).toHaveLength(1);

    const subs = await call('get', `/api/lecturer/assignments/${a.id}/submissions`, lec.token);
    expect(subs.body.data.submissions).toHaveLength(1);
    expect(subs.body.data.submissions[0]).toMatchObject({ text: 'second draft', studentName: stu.user.name, status: 'submitted' });
    const subId = subs.body.data.submissions[0].id;

    expect((await call('get', `/api/lecturer/assignments/${a.id}/submissions`, lec2.token)).status).toBe(404);
    expect((await call('put', `/api/lecturer/submissions/${subId}/grade`, lec2.token, { marks: 10 })).status).toBe(404);
    expect((await call('put', `/api/lecturer/submissions/${subId}/grade`, lec.token, { marks: 25 })).status).toBe(400); // > maxMarks 20
    expect((await call('put', `/api/lecturer/submissions/${subId}/grade`, lec.token, { marks: -1 })).status).toBe(400);
    const g = await call('put', `/api/lecturer/submissions/${subId}/grade`, lec.token, { marks: 18, feedback: 'Good' });
    expect(g.body.data).toMatchObject({ status: 'graded', marks: 18, feedback: 'Good' });

    expect((await call('put', `/api/student/assignments/${a.id}/submission`, stu.token, { text: 'late change' })).status).toBe(409);
    const view = await call('get', `/api/student/courses/${c.id}/assignments`, stu.token);
    expect(view.body.data[0].submission).toMatchObject({ status: 'graded', marks: 18, feedback: 'Good' });
    const view2 = await call('get', `/api/student/courses/${c.id}/assignments`, stu2.token);
    expect(view2.body.data[0].submission).toBeNull(); // another student's work is never exposed

    const dash = await call('get', '/api/lecturer/dashboard', lec.token);
    expect(dash.body.data).toMatchObject({ courses: 1, students: 2, activeAssignments: 1, pendingSubmissions: 0 });
    const roster = await call('get', `/api/lecturer/courses/${c.id}/students`, lec.token);
    expect(roster.body.data.students.find((s) => s.id === stu.id)).toMatchObject({ submitted: 1, graded: 1 });
  });

  test('progress: student sees only OWN marks, average and completion; lecturer sees per-student detail with ownership checks', async () => {
    const { admin, stu, stu2, lec, lec2, c, a } = await setup();
    const a2 = (await call('post', `/api/lecturer/courses/${c.id}/assignments`, lec.token, { title: 'Quiz', dueDate: future(), maxMarks: 10 })).body.data;
    for (const u of [stu, stu2]) await call('post', `/api/admin/courses/${c.id}/enrollments`, admin.token, { studentId: u.id });
    expect((await call('get', '/api/student/progress', lec.token)).status).toBe(403);
    expect((await call('get', '/api/student/progress', admin.token)).status).toBe(403);

    const empty = await call('get', '/api/student/progress', stu.token);
    expect(empty.body.data.overall).toMatchObject({ totalAssignments: 2, submitted: 0, completionPercent: 0, averagePercent: null });

    await call('put', `/api/student/assignments/${a.id}/submission`, stu.token, { text: 'r' });
    await call('put', `/api/student/assignments/${a2.id}/submission`, stu.token, { text: 'q' });
    await call('put', `/api/student/assignments/${a.id}/submission`, stu2.token, { text: 'other' });
    const subs = (await call('get', `/api/lecturer/assignments/${a.id}/submissions`, lec.token)).body.data.submissions;
    const mine = subs.find((x) => x.studentName === stu.user.name).id;
    const theirs = subs.find((x) => x.studentName === stu2.user.name).id;
    await call('put', `/api/lecturer/submissions/${mine}/grade`, lec.token, { marks: 15, feedback: 'Solid' }); // 75%
    await call('put', `/api/lecturer/submissions/${theirs}/grade`, lec.token, { marks: 5, feedback: 'Weak' });
    const subs2 = (await call('get', `/api/lecturer/assignments/${a2.id}/submissions`, lec.token)).body.data.submissions;
    await call('put', `/api/lecturer/submissions/${subs2[0].id}/grade`, lec.token, { marks: 10 }); // 100%

    const p = (await call('get', '/api/student/progress', stu.token)).body.data;
    expect(p.overall).toMatchObject({ totalAssignments: 2, submitted: 2, graded: 2, completionPercent: 100, averagePercent: 87.5, averageMarks: 12.5 });
    expect(p.courses).toHaveLength(1);
    const item = p.overall.items.find((i) => i.title === 'Report');
    expect(item).toMatchObject({ marks: 15, maxMarks: 20, feedback: 'Solid', status: 'graded', courseCode: 'FLOW1' });
    expect(JSON.stringify(p)).not.toContain('Weak'); // never another student's feedback
    const p2 = (await call('get', '/api/student/progress', stu2.token)).body.data;
    expect(p2.overall).toMatchObject({ submitted: 1, graded: 1, completionPercent: 50, averagePercent: 25 });

    const det = await call('get', `/api/lecturer/courses/${c.id}/students/${stu.id}`, lec.token);
    expect(det.status).toBe(200);
    expect(det.body.data).toMatchObject({ completionPercent: 100, averagePercent: 87.5 });
    expect(det.body.data.items.map((i) => i.status)).toEqual(expect.arrayContaining(['graded']));
    expect((await call('get', `/api/lecturer/courses/${c.id}/students/${stu.id}`, lec2.token)).status).toBe(404); // not their course
    expect((await call('get', `/api/lecturer/courses/${c.id}/students/${stu.id}`, stu.token)).status).toBe(403);
    const outsider = await mkUser('student');
    expect((await call('get', `/api/lecturer/courses/${c.id}/students/${outsider.id}`, lec.token)).status).toBe(404);
    const roster = (await call('get', `/api/lecturer/courses/${c.id}/students`, lec.token)).body.data.students;
    expect(roster.find((r) => r.id === stu2.id)).toMatchObject({ averagePercent: 25, completionPercent: 50 });
  });

  test('unknown properties are rejected (mass-assignment guard)', async () => {
    const { lec, c } = await setup();
    const res = await call('post', `/api/lecturer/courses/${c.id}/announcements`, lec.token, { title: 'x', message: 'y', lecturerId: 'someone-else' });
    expect(res.status).toBe(400);
  });
});
