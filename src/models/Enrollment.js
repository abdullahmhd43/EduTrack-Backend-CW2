const mongoose = require('mongoose');

const schema = new mongoose.Schema(
  {
    courseId: { type: mongoose.Schema.Types.ObjectId, ref: 'OfficialCourse', required: true, index: true },
    studentId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  },
  { timestamps: true }
);
schema.index({ courseId: 1, studentId: 1 }, { unique: true }); // a student enrols once per course

module.exports = mongoose.model('Enrollment', schema);
