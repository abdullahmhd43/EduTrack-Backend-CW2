const router = require('express').Router();
const auth = require('../middleware/auth');
const authorize = require('../middleware/authorize');
const { handle } = require('../utils/respond');
const svc = require('../services/student.service');
const s = require('../validators/schemas');

router.use(auth, authorize('student'));

router.post('/enroll', handle(({ user, body }) => svc.enroll(user, body.joinCode), { schema: s.joinSchema }));
router.get('/courses', handle(({ user }) => svc.listCourses(user)));
router.delete('/courses/:id', handle(({ user, params }) => svc.leave(user, params.id)));
router.get('/courses/:id/assignments', handle(({ user, params }) => svc.listAssignments(user, params.id)));
router.put('/assignments/:id/submission', handle(({ user, params, body }) => svc.submit(user, params.id, body.text), { schema: s.submissionSchema }));
router.get('/announcements', handle(({ user }) => svc.announcements(user)));

module.exports = router;
