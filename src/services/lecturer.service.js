const User = require('../models/User');
const OfficialCourse = require('../models/OfficialCourse');
const Enrollment = require('../models/Enrollment');
const ClassAssignment = require('../models/ClassAssignment');
const Submission = require('../models/Submission');
const Announcement = require('../models/Announcement');
const ApiError = require('../utils/ApiError');
const { assertObjectId } = require('../utils/query');
const { summarise } = require('../utils/progress');
const { courseViews } = require('./admin.service');

/** A lecturer may only touch courses assigned to them. Another lecturer's course answers 404 (does not reveal it exists). */
async function ownCourse(user, courseId) {
  assertObjectId(courseId, 'course id');
  const course = await OfficialCourse.findOne({ _id: courseId, lecturerId: user._id });
  if (!course) throw ApiError.notFound('Course not found');
  return course;
}

async function ownAssignment(user, assignmentId) {
  assertObjectId(assignmentId, 'assignment id');
  const a = await ClassAssignment.findById(assignmentId);
  if (!a) throw ApiError.notFound('Assignment not found');
  await ownCourse(user, a.courseId); // authorisation goes through the course
  return a;
}

// ------------------------------------------------------------------ dashboard
async function dashboard(user) {
  const courses = await OfficialCourse.find({ lecturerId: user._id });
  const ids = courses.map((c) => c._id);
  if (!ids.length) {
    return { courses: 0, students: 0, activeAssignments: 0, pendingSubmissions: 0, recentSubmissions: [], announcements: [] };
  }
  const [studentIds, activeAssignments, pendingSubmissions, recent, announcements] = await Promise.all([
    Enrollment.distinct('studentId', { courseId: { $in: ids } }),
    ClassAssignment.countDocuments({ courseId: { $in: ids }, dueDate: { $gte: new Date() } }),
    Submission.countDocuments({ courseId: { $in: ids }, status: 'submitted' }),
    Submission.find({ courseId: { $in: ids } }).sort({ updatedAt: -1 }).limit(5),
    Announcement.find({ courseId: { $in: ids } }).sort({ createdAt: -1 }).limit(5),
  ]);
  const students = recent.length ? await User.find({ _id: { $in: recent.map((s) => s.studentId) } }) : [];
  const assignments = recent.length ? await ClassAssignment.find({ _id: { $in: recent.map((s) => s.assignmentId) } }) : [];
  const sName = new Map(students.map((s) => [String(s._id), s.name]));
  const aTitle = new Map(assignments.map((a) => [String(a._id), a.title]));
  return {
    courses: courses.length,
    students: studentIds.length,
    activeAssignments,
    pendingSubmissions,
    recentSubmissions: recent.map((s) => ({
      id: String(s._id), student: sName.get(String(s.studentId)) || 'Student',
      assignment: aTitle.get(String(s.assignmentId)) || 'Assignment', status: s.status, updatedAt: s.updatedAt,
    })),
    announcements: announcements.map((a) => a.toJSON()),
  };
}

// ------------------------------------------------------------------ courses
async function listCourses(user) {
  return courseViews(await OfficialCourse.find({ lecturerId: user._id }).sort({ createdAt: -1 }));
}

async function courseStudents(user, id) {
  const course = await ownCourse(user, id);
  const enrolments = await Enrollment.find({ courseId: course._id });
  const students = enrolments.length ? await User.find({ _id: { $in: enrolments.map((e) => e.studentId) } }) : [];
  const assignments = await ClassAssignment.find({ courseId: course._id }).sort({ dueDate: 1 });
  const subs = await Submission.find({ courseId: course._id });
  return {
    totalAssignments: assignments.length,
    students: students.map((s) => {
      const r = summarise(assignments, subs.filter((x) => String(x.studentId) === String(s._id)));
      return {
        id: String(s._id), name: s.name, email: s.email, studentId: s.studentId || '', program: s.program || '',
        submitted: r.submitted, graded: r.graded, completionPercent: r.completionPercent,
        averagePercent: r.averagePercent, averageMarks: r.averageMarks,
      };
    }),
  };
}

/** One student's performance in one of THIS lecturer's courses (must be enrolled, else 404). */
async function studentPerformance(user, courseId, studentId) {
  const course = await ownCourse(user, courseId);
  assertObjectId(studentId, 'student id');
  if (!(await Enrollment.exists({ courseId: course._id, studentId }))) throw ApiError.notFound('Student not found in this course');
  const student = await User.findById(studentId);
  if (!student) throw ApiError.notFound('Student not found');
  const assignments = await ClassAssignment.find({ courseId: course._id }).sort({ dueDate: 1 });
  const subs = await Submission.find({ courseId: course._id, studentId });
  const r = summarise(assignments, subs, () => course.code);
  return {
    student: { id: String(student._id), name: student.name, email: student.email, studentId: student.studentId || '', program: student.program || '' },
    course: { id: String(course._id), code: course.code, name: course.name },
    ...r,
  };
}

// ------------------------------------------------------------------ assignments
async function listAssignments(user, courseId) {
  const course = await ownCourse(user, courseId);
  const items = await ClassAssignment.find({ courseId: course._id }).sort({ dueDate: 1 });
  return Promise.all(items.map(async (a) => ({
    ...a.toJSON(), courseId: String(a.courseId),
    submissionCount: await Submission.countDocuments({ assignmentId: a._id }),
    pendingCount: await Submission.countDocuments({ assignmentId: a._id, status: 'submitted' }),
  })));
}

async function createAssignment(user, courseId, body) {
  const course = await ownCourse(user, courseId);
  const a = await ClassAssignment.create({
    courseId: course._id, lecturerId: user._id, title: body.title, description: body.description || '',
    dueDate: new Date(body.dueDate), maxMarks: body.maxMarks,
  });
  return a.toJSON();
}

async function updateAssignment(user, id, body) {
  const a = await ownAssignment(user, id);
  Object.assign(a, { title: body.title, description: body.description || '', dueDate: new Date(body.dueDate), maxMarks: body.maxMarks });
  await a.save();
  return a.toJSON();
}

async function deleteAssignment(user, id) {
  const a = await ownAssignment(user, id);
  await Submission.deleteMany({ assignmentId: a._id });
  await a.deleteOne();
}

// ------------------------------------------------------------------ submissions
async function listSubmissions(user, assignmentId) {
  const a = await ownAssignment(user, assignmentId);
  const subs = await Submission.find({ assignmentId: a._id }).sort({ updatedAt: -1 });
  const students = subs.length ? await User.find({ _id: { $in: subs.map((s) => s.studentId) } }) : [];
  const byId = new Map(students.map((s) => [String(s._id), s]));
  return {
    assignment: a.toJSON(),
    submissions: subs.map((s) => {
      const st = byId.get(String(s.studentId));
      return { ...s.toJSON(), studentId: String(s.studentId), studentName: st ? st.name : 'Student', studentEmail: st ? st.email : '' };
    }),
  };
}

async function grade(user, submissionId, { marks, feedback }) {
  assertObjectId(submissionId, 'submission id');
  const sub = await Submission.findById(submissionId);
  if (!sub) throw ApiError.notFound('Submission not found');
  const a = await ownAssignment(user, sub.assignmentId);
  if (marks > a.maxMarks) {
    throw ApiError.badRequest('Validation failed', { errors: [{ field: 'marks', message: `Marks cannot exceed ${a.maxMarks}` }] });
  }
  Object.assign(sub, { marks, feedback: feedback || '', status: 'graded', gradedBy: user._id, gradedAt: new Date() });
  await sub.save();
  return sub.toJSON();
}

// ------------------------------------------------------------------ announcements
async function listAnnouncements(user, courseId) {
  const course = await ownCourse(user, courseId);
  return (await Announcement.find({ courseId: course._id }).sort({ createdAt: -1 })).map((a) => a.toJSON());
}

async function createAnnouncement(user, courseId, body) {
  const course = await ownCourse(user, courseId);
  const a = await Announcement.create({ courseId: course._id, lecturerId: user._id, title: body.title, message: body.message });
  return a.toJSON();
}

async function ownAnnouncement(user, id) {
  assertObjectId(id, 'announcement id');
  const a = await Announcement.findById(id);
  if (!a) throw ApiError.notFound('Announcement not found');
  await ownCourse(user, a.courseId);
  return a;
}

async function updateAnnouncement(user, id, body) {
  const a = await ownAnnouncement(user, id);
  Object.assign(a, { title: body.title, message: body.message });
  await a.save();
  return a.toJSON();
}

async function deleteAnnouncement(user, id) {
  const a = await ownAnnouncement(user, id);
  await a.deleteOne();
}

module.exports = {
  dashboard, listCourses, courseStudents, studentPerformance,
  listAssignments, createAssignment, updateAssignment, deleteAssignment,
  listSubmissions, grade, listAnnouncements, createAnnouncement, updateAnnouncement, deleteAnnouncement,
};
