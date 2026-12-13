const bcrypt = require('bcryptjs');
const User = require('../models/User');
const OfficialCourse = require('../models/OfficialCourse');
const Enrollment = require('../models/Enrollment');
const ClassAssignment = require('../models/ClassAssignment');
const Submission = require('../models/Submission');
const Announcement = require('../models/Announcement');
const AuditLog = require('../models/AuditLog');
const PersonalCourse = require('../models/Course');
const PersonalAssignment = require('../models/Assignment');
const StudySession = require('../models/StudySession');
const Note = require('../models/Note');
const PersonalEvent = require('../models/Event');
const ApiError = require('../utils/ApiError');
const { env } = require('../config/env');
const { assertObjectId, escapeRegex, pageParams, idStr } = require('../utils/query');
const { uniqueJoinCode } = require('./courseCode');
const audit = require('./audit.service');

const PERSONAL_MODELS = [PersonalCourse, PersonalAssignment, StudySession, Note, PersonalEvent];

// Accounts created before roles existed have no "role" field and are students.
const roleFilter = (role) => (role === 'student' ? { role: { $nin: ['lecturer', 'admin'] } } : { role });

const userView = (u) => ({
  id: String(u._id), name: u.name, email: u.email, studentId: u.studentId || '', program: u.program || '',
  role: u.role || 'student', isActive: u.isActive !== false, createdAt: u.createdAt,
});

async function targetUser(actor, id, { allowAdmin = false } = {}) {
  assertObjectId(id, 'user id');
  const user = await User.findById(id);
  if (!user) throw ApiError.notFound('User not found');
  if (String(user._id) === String(actor._id)) throw ApiError.forbidden('You cannot change your own account here');
  if (user.role === 'admin' && !allowAdmin) throw ApiError.forbidden('Administrator accounts cannot be changed here');
  return user;
}

// ------------------------------------------------------------------ overview / audit
async function overview() {
  const [students, lecturers, admins, inactive, courses, assignments, submissions, enrollments, recent] = await Promise.all([
    User.countDocuments(roleFilter('student')),
    User.countDocuments({ role: 'lecturer' }),
    User.countDocuments({ role: 'admin' }),
    User.countDocuments({ isActive: false }),
    OfficialCourse.countDocuments({}),
    ClassAssignment.countDocuments({}),
    Submission.countDocuments({}),
    Enrollment.countDocuments({}),
    AuditLog.find({}).sort({ createdAt: -1 }).limit(8),
  ]);
  return {
    users: { students, lecturers, admins, inactive, total: students + lecturers + admins },
    courses, assignments, submissions, enrollments,
    recentActivity: recent.map((a) => a.toJSON()),
  };
}

async function listAudit(query) {
  const { page, limit, skip } = pageParams(query);
  const [items, total] = await Promise.all([
    AuditLog.find({}).sort({ createdAt: -1 }).skip(skip).limit(limit),
    AuditLog.countDocuments({}),
  ]);
  return { items: items.map((a) => a.toJSON()), page, limit, total };
}

// ------------------------------------------------------------------ users
async function listUsers(query) {
  const { page, limit, skip } = pageParams(query);
  const filter = {};
  if (['student', 'lecturer', 'admin'].includes(query.role)) Object.assign(filter, roleFilter(query.role));
  if (query.search && String(query.search).trim()) {
    const rx = new RegExp(escapeRegex(String(query.search).trim().slice(0, 60)), 'i');
    filter.$or = [{ name: rx }, { email: rx }, { studentId: rx }];
  }
  const [users, total] = await Promise.all([
    User.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    User.countDocuments(filter),
  ]);
  return { items: users.map(userView), page, limit, total };
}

async function createUser(actor, body) {
  if (await User.exists({ email: body.email })) throw ApiError.conflict('An account with this email already exists');
  const passwordHash = await bcrypt.hash(body.password, env.bcryptRounds);
  const user = await User.create({
    name: body.name, email: body.email, passwordHash, role: body.role,
    studentId: body.studentId || '', program: body.program || '',
  });
  await audit.record(actor, 'user.create', 'user', user._id, `Created ${body.role} ${body.email}`);
  return userView(user);
}

async function updateUser(actor, id, body) {
  const user = await targetUser(actor, id);
  ['name', 'studentId', 'program'].forEach((f) => { if (body[f] !== undefined) user[f] = body[f]; });
  await user.save();
  await audit.record(actor, 'user.update', 'user', user._id, `Edited ${user.email}`);
  return userView(user);
}

async function setRole(actor, id, role) {
  const user = await targetUser(actor, id);
  const before = user.role || 'student';
  user.role = role;
  await user.save();
  await audit.record(actor, 'user.role', 'user', user._id, `${user.email}: ${before} -> ${role}`);
  return userView(user);
}

async function setStatus(actor, id, isActive) {
  const user = await targetUser(actor, id);
  user.isActive = isActive;
  await user.save();
  await audit.record(actor, isActive ? 'user.activate' : 'user.deactivate', 'user', user._id, user.email);
  return userView(user);
}

async function deleteUser(actor, id) {
  const user = await targetUser(actor, id);
  const uid = user._id;
  await Promise.all(PERSONAL_MODELS.map((M) => M.deleteMany({ userId: uid })));
  await Enrollment.deleteMany({ studentId: uid });
  await Submission.deleteMany({ studentId: uid });
  // A deleted lecturer's courses stay (students keep their history) but become unassigned.
  await OfficialCourse.updateMany({ lecturerId: uid }, { $set: { lecturerId: null } });
  await user.deleteOne();
  await audit.record(actor, 'user.delete', 'user', uid, `Deleted ${user.email} and their data`);
}

// ------------------------------------------------------------------ courses
async function courseViews(courses) {
  const lecturerIds = [...new Set(courses.map((c) => idStr(c.lecturerId)).filter(Boolean))];
  const lecturers = lecturerIds.length ? await User.find({ _id: { $in: lecturerIds } }) : [];
  const byId = new Map(lecturers.map((l) => [String(l._id), l]));
  return Promise.all(courses.map(async (c) => {
    const lec = c.lecturerId ? byId.get(String(c.lecturerId)) : null;
    return {
      id: String(c._id), code: c.code, name: c.name, description: c.description || '', joinCode: c.joinCode,
      lecturer: lec ? { id: String(lec._id), name: lec.name, email: lec.email } : null,
      studentCount: await Enrollment.countDocuments({ courseId: c._id }),
      assignmentCount: await ClassAssignment.countDocuments({ courseId: c._id }),
      createdAt: c.createdAt,
    };
  }));
}

async function listCourses(query) {
  const { page, limit, skip } = pageParams(query);
  const filter = {};
  if (query.search && String(query.search).trim()) {
    const rx = new RegExp(escapeRegex(String(query.search).trim().slice(0, 60)), 'i');
    filter.$or = [{ name: rx }, { code: rx }];
  }
  const [courses, total] = await Promise.all([
    OfficialCourse.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    OfficialCourse.countDocuments(filter),
  ]);
  return { items: await courseViews(courses), page, limit, total };
}

async function getCourse(id) {
  assertObjectId(id, 'course id');
  const course = await OfficialCourse.findById(id);
  if (!course) throw ApiError.notFound('Course not found');
  return course;
}

async function createCourse(actor, body) {
  const code = body.code.toUpperCase();
  if (await OfficialCourse.exists({ code })) throw ApiError.conflict('A course with this code already exists');
  const course = await OfficialCourse.create({
    code, name: body.name, description: body.description || '', joinCode: await uniqueJoinCode(), createdBy: actor._id,
  });
  await audit.record(actor, 'course.create', 'course', course._id, `${code} ${body.name}`);
  return (await courseViews([course]))[0];
}

async function updateCourse(actor, id, body) {
  const course = await getCourse(id);
  const code = body.code.toUpperCase();
  if (code !== course.code && (await OfficialCourse.exists({ code }))) throw ApiError.conflict('A course with this code already exists');
  Object.assign(course, { code, name: body.name, description: body.description || '' });
  await course.save();
  await audit.record(actor, 'course.update', 'course', course._id, `${code} ${body.name}`);
  return (await courseViews([course]))[0];
}

async function deleteCourse(actor, id) {
  const course = await getCourse(id);
  const cid = course._id;
  await Submission.deleteMany({ courseId: cid });
  await ClassAssignment.deleteMany({ courseId: cid });
  await Announcement.deleteMany({ courseId: cid });
  await Enrollment.deleteMany({ courseId: cid });
  await course.deleteOne();
  await audit.record(actor, 'course.delete', 'course', cid, `${course.code} ${course.name}`);
}

async function assignLecturer(actor, id, lecturerId) {
  const course = await getCourse(id);
  if (lecturerId) {
    const lecturer = await User.findById(lecturerId);
    if (!lecturer || lecturer.role !== 'lecturer') throw ApiError.badRequest('Selected user is not a lecturer');
    if (lecturer.isActive === false) throw ApiError.badRequest('Selected lecturer is deactivated');
  }
  course.lecturerId = lecturerId || null;
  await course.save();
  await audit.record(actor, 'course.assign', 'course', course._id, `${course.code} -> ${lecturerId || 'nobody'}`);
  return (await courseViews([course]))[0];
}

async function courseStudents(id) {
  const course = await getCourse(id);
  const enrolments = await Enrollment.find({ courseId: course._id });
  const students = enrolments.length ? await User.find({ _id: { $in: enrolments.map((e) => e.studentId) } }) : [];
  return students.map(userView);
}

async function enroll(actor, courseId, studentId) {
  const course = await getCourse(courseId);
  const student = await User.findById(studentId);
  if (!student || (student.role && student.role !== 'student')) throw ApiError.badRequest('Selected user is not a student');
  if (student.isActive === false) throw ApiError.badRequest('Selected student is deactivated');
  try {
    await Enrollment.create({ courseId: course._id, studentId: student._id });
  } catch (err) {
    if (err.code !== 11000) throw err; // already enrolled -> idempotent
  }
  await audit.record(actor, 'enrollment.add', 'course', course._id, `${student.email} -> ${course.code}`);
  return userView(student);
}

async function unenroll(actor, courseId, studentId) {
  const course = await getCourse(courseId);
  assertObjectId(studentId, 'student id');
  await Enrollment.deleteMany({ courseId: course._id, studentId });
  await Submission.deleteMany({ courseId: course._id, studentId });
  await audit.record(actor, 'enrollment.remove', 'course', course._id, `student ${studentId} removed from ${course.code}`);
}

module.exports = {
  overview, listAudit, listUsers, createUser, updateUser, setRole, setStatus, deleteUser,
  listCourses, createCourse, updateCourse, deleteCourse, assignLecturer, courseStudents, enroll, unenroll,
  courseViews, userView,
};
