const User = require('../models/User');
const OfficialCourse = require('../models/OfficialCourse');
const Enrollment = require('../models/Enrollment');
const ClassAssignment = require('../models/ClassAssignment');
const Submission = require('../models/Submission');
const Announcement = require('../models/Announcement');
const ApiError = require('../utils/ApiError');
const { assertObjectId } = require('../utils/query');

async function enrolledCourse(user, courseId) {
  assertObjectId(courseId, 'course id');
  const enrolled = await Enrollment.exists({ courseId, studentId: user._id });
  const course = enrolled ? await OfficialCourse.findById(courseId) : null;
  if (!course) throw ApiError.notFound('Course not found'); // not enrolled == not visible
  return course;
}

async function view(courses) {
  const lecturers = await User.find({ _id: { $in: courses.map((c) => c.lecturerId).filter(Boolean) } });
  const byId = new Map(lecturers.map((l) => [String(l._id), l]));
  return courses.map((c) => ({
    id: String(c._id), code: c.code, name: c.name, description: c.description || '',
    lecturer: c.lecturerId && byId.get(String(c.lecturerId)) ? { name: byId.get(String(c.lecturerId)).name } : null,
  }));
}

async function enroll(user, joinCode) {
  const course = await OfficialCourse.findOne({ joinCode });
  if (!course) throw ApiError.notFound('No course found with that join code');
  try {
    await Enrollment.create({ courseId: course._id, studentId: user._id });
  } catch (err) {
    if (err.code !== 11000) throw err; // already enrolled: same result (idempotent)
  }
  return (await view([course]))[0];
}

async function listCourses(user) {
  const enrolments = await Enrollment.find({ studentId: user._id });
  if (!enrolments.length) return [];
  const courses = await OfficialCourse.find({ _id: { $in: enrolments.map((e) => e.courseId) } }).sort({ code: 1 });
  return view(courses);
}

async function leave(user, courseId) {
  const course = await enrolledCourse(user, courseId);
  await Enrollment.deleteMany({ courseId: course._id, studentId: user._id });
}

async function listAssignments(user, courseId) {
  const course = await enrolledCourse(user, courseId);
  const items = await ClassAssignment.find({ courseId: course._id }).sort({ dueDate: 1 });
  const subs = await Submission.find({ courseId: course._id, studentId: user._id });
  const byA = new Map(subs.map((s) => [String(s.assignmentId), s]));
  return items.map((a) => {
    const s = byA.get(String(a._id));
    return {
      id: String(a._id), courseId: String(a.courseId), title: a.title, description: a.description, dueDate: a.dueDate, maxMarks: a.maxMarks,
      submission: s ? { id: String(s._id), text: s.text, status: s.status, marks: s.marks, feedback: s.feedback, updatedAt: s.updatedAt } : null,
    };
  });
}

async function submit(user, assignmentId, text) {
  assertObjectId(assignmentId, 'assignment id');
  const a = await ClassAssignment.findById(assignmentId);
  if (!a) throw ApiError.notFound('Assignment not found');
  await enrolledCourse(user, a.courseId);
  const existing = await Submission.findOne({ assignmentId: a._id, studentId: user._id });
  if (existing) {
    if (existing.status === 'graded') throw ApiError.conflict('This submission has already been graded and can no longer be changed');
    existing.text = text;
    await existing.save();
    return existing.toJSON();
  }
  const sub = await Submission.create({ assignmentId: a._id, courseId: a.courseId, studentId: user._id, text });
  return sub.toJSON();
}

async function announcements(user) {
  const enrolments = await Enrollment.find({ studentId: user._id });
  if (!enrolments.length) return [];
  const ids = enrolments.map((e) => e.courseId);
  const [items, courses] = await Promise.all([
    Announcement.find({ courseId: { $in: ids } }).sort({ createdAt: -1 }).limit(30),
    OfficialCourse.find({ _id: { $in: ids } }),
  ]);
  const code = new Map(courses.map((c) => [String(c._id), c.code]));
  return items.map((a) => ({ ...a.toJSON(), courseId: String(a.courseId), courseCode: code.get(String(a.courseId)) || '' }));
}

module.exports = { enroll, listCourses, leave, listAssignments, submit, announcements };
