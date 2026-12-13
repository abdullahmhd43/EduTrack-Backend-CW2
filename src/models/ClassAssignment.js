const mongoose = require('mongoose');

// Assignment published by a lecturer for an OfficialCourse (the student's private planner "Assignment" is separate).
const schema = new mongoose.Schema(
  {
    courseId: { type: mongoose.Schema.Types.ObjectId, ref: 'OfficialCourse', required: true, index: true },
    lecturerId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    title: { type: String, required: true, trim: true, maxlength: 150 },
    description: { type: String, trim: true, maxlength: 2000, default: '' },
    dueDate: { type: Date, required: true },
    maxMarks: { type: Number, default: 100, min: 1, max: 1000 },
  },
  {
    timestamps: true,
    toJSON: { transform: (_d, r) => { r.id = String(r._id); delete r._id; delete r.__v; return r; } },
  }
);

module.exports = mongoose.model('ClassAssignment', schema);
