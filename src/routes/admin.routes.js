const router = require('express').Router();
const auth = require('../middleware/auth');
const authorize = require('../middleware/authorize');
const { handle } = require('../utils/respond');
const svc = require('../services/admin.service');
const s = require('../validators/schemas');

// Every admin route needs a valid JWT AND the "admin" role (checked against the database record).
router.use(auth, authorize('admin'));

router.get('/overview', handle(() => svc.overview()));
router.get('/audit-logs', handle(({ query }) => svc.listAudit(query)));

router.get('/users', handle(({ query }) => svc.listUsers(query)));
router.post('/users', handle(({ user, body }) => svc.createUser(user, body), { schema: s.adminCreateUserSchema, status: 201 }));
router.put('/users/:id', handle(({ user, params, body }) => svc.updateUser(user, params.id, body), { schema: s.adminUpdateUserSchema }));
router.patch('/users/:id/role', handle(({ user, params, body }) => svc.setRole(user, params.id, body.role), { schema: s.roleSchema }));
router.patch('/users/:id/status', handle(({ user, params, body }) => svc.setStatus(user, params.id, body.isActive), { schema: s.statusSchema }));
router.delete('/users/:id', handle(({ user, params }) => svc.deleteUser(user, params.id)));

router.get('/courses', handle(({ query }) => svc.listCourses(query)));
router.post('/courses', handle(({ user, body }) => svc.createCourse(user, body), { schema: s.officialCourseSchema, status: 201 }));
router.put('/courses/:id', handle(({ user, params, body }) => svc.updateCourse(user, params.id, body), { schema: s.officialCourseSchema }));
router.delete('/courses/:id', handle(({ user, params }) => svc.deleteCourse(user, params.id)));
router.patch('/courses/:id/lecturer', handle(({ user, params, body }) => svc.assignLecturer(user, params.id, body.lecturerId), { schema: s.assignLecturerSchema }));
router.get('/courses/:id/students', handle(({ params }) => svc.courseStudents(params.id)));
router.post('/courses/:id/enrollments', handle(({ user, params, body }) => svc.enroll(user, params.id, body.studentId), { schema: s.adminEnrollSchema, status: 201 }));
router.delete('/courses/:id/enrollments/:studentId', handle(({ user, params }) => svc.unenroll(user, params.id, params.studentId)));

module.exports = router;
