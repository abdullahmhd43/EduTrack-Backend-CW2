const AuditLog = require('../models/AuditLog');
const { env } = require('../config/env');

/** Records an admin action. Details must never contain passwords or tokens. A logging failure never blocks the action. */
async function record(actor, action, targetType = '', targetId = '', details = '') {
  try {
    await AuditLog.create({
      actorId: actor._id,
      actorName: actor.name || '',
      action,
      targetType,
      targetId: targetId ? String(targetId) : '',
      details: String(details).slice(0, 300),
    });
  } catch (err) {
    if (!env.isTest) console.error('audit log failed:', err.message);
  }
}

module.exports = { record };
