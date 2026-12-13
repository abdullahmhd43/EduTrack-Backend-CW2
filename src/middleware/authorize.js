const ApiError = require('../utils/ApiError');

/**
 * Role guard. Must run AFTER the auth middleware (needs req.user).
 * The role comes from the database record loaded by auth.js, never from the request.
 *   router.use(auth, authorize('admin'));
 *   router.use(auth, authorize('lecturer', 'admin'));
 */
const authorize = (...roles) => (req, _res, next) => {
  if (!req.user) return next(ApiError.unauthorized());
  if (!roles.includes(req.user.role)) return next(ApiError.forbidden('Your role is not allowed to use this resource'));
  return next();
};

module.exports = authorize;
