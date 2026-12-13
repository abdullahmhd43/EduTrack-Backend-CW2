const mongoose = require('mongoose');

const schema = new mongoose.Schema(
  {
    courseId: { type: mongoose.Schema.Types.ObjectId, ref: 'OfficialCourse', required: true, index: true },
    lecturerId: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
    title: { type: String, required: true, trim: true, maxlength: 150 },
    message: { type: String, required: true, trim: true, maxlength: 2000 },
  },
  {
    timestamps: true,
    toJSON: { transform: (_d, r) => { r.id = String(r._id); delete r._id; delete r.__v; return r; } },
  }
);

module.exports = mongoose.model('Announcement', schema);
