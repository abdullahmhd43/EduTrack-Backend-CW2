const asyncHandler = require('./asyncHandler');
const { parseBody } = require('../middleware/validate');

/**
 * Builds an Express handler: optional zod body validation -> service call -> { success, data } JSON.
 *   handle(({ user, params, query, body }) => service.fn(user, params.id, body), { schema, status: 201 })
 */
const handle = (fn, { schema, status = 200 } = {}) =>
  asyncHandler(async (req, res) => {
    const body = schema ? parseBody(schema, req.body) : undefined;
    const data = await fn({ user: req.user, params: req.params, query: req.query, body });
    res.status(status).json(data === undefined ? { success: true } : { success: true, data });
  });

module.exports = { handle };
