const router = require('express').Router();
const auth = require('../middleware/auth');
const authorize = require('../middleware/authorize');
const { handle } = require('../utils/respond');
const svc = require('../services/lecturer.service');
const s = require('../validators/schemas');

router.use(auth, authorize('lecturer'));

router.get('/dashboard', handle(({ user }) => svc.dashboard(user)));

router.get('/courses', handle(({ user }) => svc.listCourses(user)));
router.post('/courses', handle(({ user, body }) => svc.createCourse(user, body), { schema: s.officialCourseSchema, status: 201 }));
router.put('/courses/:id', handle(({ user, params, body }) => svc.updateCourse(user, params.id, body), { schema: s.lecturerCourseUpdateSchema }));
router.get('/courses/:id/students', handle(({ user, params }) => svc.courseStudents(user, params.id)));

router.get('/courses/:id/assignments', handle(({ user, params }) => svc.listAssignments(user, params.id)));
router.post('/courses/:id/assignments', handle(({ user, params, body }) => svc.createAssignment(user, params.id, body), { schema: s.classAssignmentSchema, status: 201 }));
router.put('/assignments/:id', handle(({ user, params, body }) => svc.updateAssignment(user, params.id, body), { schema: s.classAssignmentSchema }));
router.delete('/assignments/:id', handle(({ user, params }) => svc.deleteAssignment(user, params.id)));
router.get('/assignments/:id/submissions', handle(({ user, params }) => svc.listSubmissions(user, params.id)));
router.put('/submissions/:id/grade', handle(({ user, params, body }) => svc.grade(user, params.id, body), { schema: s.gradeSchema }));

router.get('/courses/:id/announcements', handle(({ user, params }) => svc.listAnnouncements(user, params.id)));
router.post('/courses/:id/announcements', handle(({ user, params, body }) => svc.createAnnouncement(user, params.id, body), { schema: s.announcementSchema, status: 201 }));
router.put('/announcements/:id', handle(({ user, params, body }) => svc.updateAnnouncement(user, params.id, body), { schema: s.announcementSchema }));
router.delete('/announcements/:id', handle(({ user, params }) => svc.deleteAnnouncement(user, params.id)));

module.exports = router;
