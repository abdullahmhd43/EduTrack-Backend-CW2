const mongoose = require('mongoose');

// Append-only record of important administrative actions. Never contains passwords or tokens.
const schema = new mongoose.Schema(
  {
    actorId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    actorName: { type: String, default: '' },
    action: { type: String, required: true, maxlength: 60 }, // e.g. user.create, user.role, course.delete
    targetType: { type: String, default: '' },
    targetId: { type: String, default: '' },
    details: { type: String, default: '', maxlength: 300 },
  },
  {
    timestamps: { createdAt: true, updatedAt: false },
    toJSON: { transform: (_d, r) => { r.id = String(r._id); delete r._id; delete r.__v; return r; } },
  }
);
schema.index({ createdAt: -1 });

module.exports = mongoose.model('AuditLog', schema);
