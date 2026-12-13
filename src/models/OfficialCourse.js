const mongoose = require('mongoose');

// Institution-managed course (admin / lecturer). Separate from the student's PRIVATE planner "Course"
// (models/Course.js), which stays user-owned and offline-synced exactly as before.
const schema = new mongoose.Schema(
  {
    code: { type: String, required: true, trim: true, uppercase: true, maxlength: 20, unique: true },
    name: { type: String, required: true, trim: true, maxlength: 100 },
    description: { type: String, trim: true, maxlength: 1000, default: '' },
    lecturerId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null, index: true },
    joinCode: { type: String, required: true, unique: true, uppercase: true },
    createdBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User' },
  },
  {
    timestamps: true,
    toJSON: { transform: (_d, r) => { r.id = String(r._id); delete r._id; delete r.__v; return r; } },
  }
);

module.exports = mongoose.model('OfficialCourse', schema);
