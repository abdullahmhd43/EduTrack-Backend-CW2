const mongoose = require('mongoose');
const ApiError = require('./ApiError');

const assertObjectId = (id, label = 'id') => {
  if (!mongoose.isValidObjectId(id)) throw ApiError.badRequest(`Invalid ${label}`);
};

/** Escape user text before it is used inside a RegExp (prevents regex injection / ReDoS). */
const escapeRegex = (s) => String(s).replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/** ?page=1&limit=20 (limit capped at 50). */
function pageParams(query = {}) {
  const page = Math.max(1, parseInt(query.page, 10) || 1);
  const limit = Math.min(50, Math.max(1, parseInt(query.limit, 10) || 20));
  return { page, limit, skip: (page - 1) * limit };
}

const idStr = (v) => (v == null ? null : String(v));

module.exports = { assertObjectId, escapeRegex, pageParams, idStr };
