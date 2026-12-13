/**
 * Role flow against a REAL MongoDB (set TEST_MONGODB_URI to a SEPARATE test database, e.g. .../edutrack_test;
 * stopDb() DROPS that database). Without TEST_MONGODB_URI it tries to download an in-memory MongoDB.
 * Verifies the things the fake-model tests cannot: real unique indexes, ObjectId casting and cascades.
 */
const bcrypt = require('bcryptjs');
const mongoose = require('mongoose');
const { app, request, startDb, stopDb, clearDb, bearer } = require('../helpers');
const User = require('../../src/models/User');
const { signToken } = require('../../src/utils/token');

beforeAll(startDb);
afterAll(stopDb);
beforeEach(clearDb);

async function seedUser(role, email) {
  const u = await User.create({ name: `${role} user`, email, passwordHash: await bcrypt.hash('Passw0rdX', 4), role });
  return { id: String(u._id), token: signToken(u._id) };
}
const future = () => new Date(Date.now() + 864e5).toISOString();

test('admin -> lecturer -> student -> submission -> grade, end to end on MongoDB', async () => {
  const admin = await seedUser('admin', 'admin@example.com');

  const lecRes = await request(app).post('/api/admin/users').set(bearer(admin.token))
    .send({ name: 'Dr Lecturer', email: 'lec@example.com', password: 'Passw0rdX', role: 'lecturer' });
  expect(lecRes.status).toBe(201);
  const lecLogin = await request(app).post('/api/auth/login').send({ email: 'lec@example.com', password: 'Passw0rdX' });
  expect(lecLogin.body.data.user.role).toBe('lecturer');
  const lecToken = lecLogin.body.data.token;

  const reg = await request(app).post('/api/auth/register').send({ name: 'Student One', email: 'stu@example.com', password: 'Passw0rdX', role: 'admin' });
  expect(reg.status).toBe(201);
  expect(reg.body.data.user.role).toBe('student');
  const stuToken = reg.body.data.token;

  const course = (await request(app).post('/api/admin/courses').set(bearer(admin.token)).send({ code: 'ci6330', name: 'Mobile Dev' })).body.data;
  expect((await request(app).post('/api/admin/courses').set(bearer(admin.token)).send({ code: 'CI6330', name: 'Dup' })).status).toBe(409);
  await request(app).patch(`/api/admin/courses/${course.id}/lecturer`).set(bearer(admin.token)).send({ lecturerId: lecLogin.body.data.user.id });

  expect((await request(app).post('/api/student/enroll').set(bearer(stuToken)).send({ joinCode: 'ABC234' })).status).toBe(404); // self-enrolment removed
  const stuId = reg.body.data.user.id;
  expect((await request(app).post(`/api/admin/courses/${course.id}/enrollments`).set(bearer(stuToken)).send({ studentId: stuId })).status).toBe(403);
  expect((await request(app).post(`/api/admin/courses/${course.id}/enrollments`).set(bearer(admin.token)).send({ studentId: stuId })).status).toBe(201);
  expect((await request(app).post(`/api/admin/courses/${course.id}/enrollments`).set(bearer(admin.token)).send({ studentId: stuId })).status).toBe(201);
  expect(await mongoose.model('Enrollment').countDocuments({})).toBe(1); // unique index + idempotent

  const a = (await request(app).post(`/api/lecturer/courses/${course.id}/assignments`).set(bearer(lecToken))
    .send({ title: 'Report', dueDate: future(), maxMarks: 20 })).body.data;
  expect((await request(app).put(`/api/student/assignments/${a.id}/submission`).set(bearer(stuToken)).send({ text: 'my work' })).status).toBe(200);
  const subs = await request(app).get(`/api/lecturer/assignments/${a.id}/submissions`).set(bearer(lecToken));
  expect(subs.body.data.submissions[0].studentName).toBe('Student One');
  const graded = await request(app).put(`/api/lecturer/submissions/${subs.body.data.submissions[0].id}/grade`).set(bearer(lecToken)).send({ marks: 17, feedback: 'ok' });
  expect(graded.body.data.status).toBe('graded');

  // students must not reach admin/lecturer APIs
  expect((await request(app).get('/api/admin/users').set(bearer(stuToken))).status).toBe(403);
  expect((await request(app).get('/api/lecturer/dashboard').set(bearer(stuToken))).status).toBe(403);

  // cascade on course delete
  expect((await request(app).delete(`/api/admin/courses/${course.id}`).set(bearer(admin.token))).status).toBe(200);
  for (const m of ['ClassAssignment', 'Submission', 'Enrollment', 'OfficialCourse']) {
    // eslint-disable-next-line no-await-in-loop
    expect(await mongoose.model(m).countDocuments({})).toBe(0);
  }
});

test('deactivated users are locked out on a real database', async () => {
  const admin = await seedUser('admin', 'admin2@example.com');
  const stu = await seedUser('student', 's2@example.com');
  await request(app).patch(`/api/admin/users/${stu.id}/status`).set(bearer(admin.token)).send({ isActive: false });
  expect((await request(app).get('/api/auth/me').set(bearer(stu.token))).status).toBe(403);
});
