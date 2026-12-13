const express = require('express');
const auth = require('../middleware/auth');
const authorize = require('../middleware/authorize');
const controllerFor = require('../controllers/resource.controller');

/** Mounts GET/POST on "/", GET/PUT/DELETE on "/:id" for one resource. All routes require a JWT. */
module.exports = (res) => {
  const router = express.Router();
  const c = controllerFor(res);
  // The private planner (courses, tasks, notes...) belongs to students only.
  router.use(auth, authorize('student'));
  router.route('/').get(c.list).post(c.create);
  router.route('/:id').get(c.get).put(c.update).delete(c.remove);
  return router;
};
