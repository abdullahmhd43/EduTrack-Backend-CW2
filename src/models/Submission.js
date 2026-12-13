const mongoose = require('mongoose');

const schema = new mongoose.Schema(
  {
    assignmentId: { type: mongoose.Schema.Types.ObjectId, ref: 'ClassAssignment', required: true, index: true },
    courseId: { type: mongoose.Schema.Types.ObjectId, ref: 'OfficialCourse', required: true, index: true },
    studentId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
    text: { type: String, required: true, trim: true, maxlength: 5000 },
    status: { type: String, enum: ['submitted', 'graded'], default: 'submitted' },
    marks: { type: Number, default: null, min: 0 },
    feedback: { type: String, trim: true, maxlength: 1000, default: '' },
    gradedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    gradedAt: { type: Date, default: null },
  },
  {
    timestamps: true,
    toJSON: { transform: (_d, r) => { r.id = String(r._id); delete r._id; delete r.__v; return r; } },
  }
);
schema.index({ assignmentId: 1, studentId: 1 }, { unique: true }); // one submission per student per assignment

module.exports = mongoose.model('Submission', schema);
