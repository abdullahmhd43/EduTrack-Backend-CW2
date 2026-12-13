import 'user.dart';

/// Models for the institution-managed (online) part of EduTrack: official courses, lecturer assignments,
/// submissions and announcements. They are separate from the student's private offline planner models.

String _s(Map<String, dynamic> j, String k) => (j[k] ?? '').toString();
int _i(Map<String, dynamic> j, String k) =>
    (j[k] is num) ? (j[k] as num).toInt() : 0;
DateTime _d(Map<String, dynamic> j, String k) =>
    DateTime.tryParse(_s(j, k))?.toLocal() ??
    DateTime.fromMillisecondsSinceEpoch(0);

/// A user as listed by the administrator.
class CampusUser {
  final String id, name, email, studentId, program;
  final UserRole role;
  final bool isActive;
  const CampusUser({
    required this.id,
    required this.name,
    required this.email,
    this.studentId = '',
    this.program = '',
    this.role = UserRole.student,
    this.isActive = true,
  });

  factory CampusUser.fromJson(Map<String, dynamic> j) => CampusUser(
        id: _s(j, 'id'),
        name: _s(j, 'name'),
        email: _s(j, 'email'),
        studentId: _s(j, 'studentId'),
        program: _s(j, 'program'),
        role: roleFromString(_s(j, 'role')),
        isActive: j['isActive'] != false,
      );
}

class CampusCourse {
  final String id, code, name, description;
  final String? lecturerId, lecturerName;
  final int studentCount, assignmentCount;
  const CampusCourse({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
    this.lecturerId,
    this.lecturerName,
    this.studentCount = 0,
    this.assignmentCount = 0,
  });

  factory CampusCourse.fromJson(Map<String, dynamic> j) {
    final lec = j['lecturer'];
    return CampusCourse(
      id: _s(j, 'id'),
      code: _s(j, 'code'),
      name: _s(j, 'name'),
      description: _s(j, 'description'),
      lecturerId: lec is Map ? lec['id']?.toString() : null,
      lecturerName: lec is Map ? lec['name']?.toString() : null,
      studentCount: _i(j, 'studentCount'),
      assignmentCount: _i(j, 'assignmentCount'),
    );
  }
}

class CampusSubmission {
  final String id, text, status, feedback, studentName, studentEmail;
  final num? marks;
  final DateTime updatedAt;
  const CampusSubmission({
    required this.id,
    required this.text,
    required this.status,
    this.feedback = '',
    this.studentName = '',
    this.studentEmail = '',
    this.marks,
    required this.updatedAt,
  });

  bool get graded => status == 'graded';

  factory CampusSubmission.fromJson(Map<String, dynamic> j) => CampusSubmission(
        id: _s(j, 'id'),
        text: _s(j, 'text'),
        status: _s(j, 'status'),
        feedback: _s(j, 'feedback'),
        studentName: _s(j, 'studentName'),
        studentEmail: _s(j, 'studentEmail'),
        marks: j['marks'] is num ? j['marks'] as num : null,
        updatedAt: _d(j, 'updatedAt'),
      );
}

class CampusAssignment {
  final String id, courseId, title, description;
  final DateTime dueDate;
  final int maxMarks, submissionCount, pendingCount;
  final CampusSubmission?
      submission; // the signed-in student's own work (student view only)
  const CampusAssignment({
    required this.id,
    required this.courseId,
    required this.title,
    this.description = '',
    required this.dueDate,
    this.maxMarks = 100,
    this.submissionCount = 0,
    this.pendingCount = 0,
    this.submission,
  });

  bool get overdue => dueDate.isBefore(DateTime.now());

  factory CampusAssignment.fromJson(Map<String, dynamic> j) => CampusAssignment(
        id: _s(j, 'id'),
        courseId: _s(j, 'courseId'),
        title: _s(j, 'title'),
        description: _s(j, 'description'),
        dueDate: _d(j, 'dueDate'),
        maxMarks: j['maxMarks'] is num ? (j['maxMarks'] as num).toInt() : 100,
        submissionCount: _i(j, 'submissionCount'),
        pendingCount: _i(j, 'pendingCount'),
        submission: j['submission'] is Map<String, dynamic>
            ? CampusSubmission.fromJson(j['submission'] as Map<String, dynamic>)
            : null,
      );
}

class CampusAnnouncement {
  final String id, courseId, courseCode, title, message;
  final DateTime createdAt;
  const CampusAnnouncement({
    required this.id,
    required this.courseId,
    this.courseCode = '',
    required this.title,
    required this.message,
    required this.createdAt,
  });

  factory CampusAnnouncement.fromJson(Map<String, dynamic> j) =>
      CampusAnnouncement(
        id: _s(j, 'id'),
        courseId: _s(j, 'courseId'),
        courseCode: _s(j, 'courseCode'),
        title: _s(j, 'title'),
        message: _s(j, 'message'),
        createdAt: _d(j, 'createdAt'),
      );
}

/// One enrolled student as seen by a lecturer (submission counts only, never private planner data).
class RosterEntry {
  final String id, name, email, studentId, program;
  final int submitted, graded, completionPercent;
  final double? averagePercent;
  const RosterEntry({
    required this.id,
    required this.name,
    required this.email,
    this.studentId = '',
    this.program = '',
    this.submitted = 0,
    this.graded = 0,
    this.completionPercent = 0,
    this.averagePercent,
  });

  factory RosterEntry.fromJson(Map<String, dynamic> j) => RosterEntry(
        id: _s(j, 'id'),
        name: _s(j, 'name'),
        email: _s(j, 'email'),
        studentId: _s(j, 'studentId'),
        program: _s(j, 'program'),
        submitted: _i(j, 'submitted'),
        graded: _i(j, 'graded'),
        completionPercent: _i(j, 'completionPercent'),
        averagePercent: _dbl(j['averagePercent']),
      );
}

double? _dbl(dynamic v) => v is num ? v.toDouble() : null;

/// One assignment as it appears in a progress report (marks are null until graded).
class ProgressItem {
  final String assignmentId, courseCode, title, status, feedback;
  final DateTime? dueDate;
  final int maxMarks;
  final num? marks;
  const ProgressItem({
    required this.assignmentId,
    this.courseCode = '',
    required this.title,
    required this.status,
    this.feedback = '',
    this.dueDate,
    this.maxMarks = 100,
    this.marks,
  });

  bool get graded => status == 'graded';
  bool get submitted => status != 'not_submitted';
  double? get percent =>
      graded && marks != null && maxMarks > 0 ? marks! / maxMarks * 100 : null;

  factory ProgressItem.fromJson(Map<String, dynamic> j) => ProgressItem(
        assignmentId: _s(j, 'assignmentId'),
        courseCode: _s(j, 'courseCode'),
        title: _s(j, 'title'),
        status: _s(j, 'status'),
        feedback: _s(j, 'feedback'),
        dueDate: j['dueDate'] == null
            ? null
            : DateTime.tryParse(j['dueDate'].toString()),
        maxMarks: j['maxMarks'] is num ? (j['maxMarks'] as num).toInt() : 100,
        marks: j['marks'] is num ? j['marks'] as num : null,
      );
}

/// Totals + per-assignment items. Used for a student's overall/per-course progress and for a lecturer's single-student view.
class ProgressSummary {
  final int totalAssignments, submitted, graded, completionPercent;
  final double? averagePercent, averageMarks;
  final List<ProgressItem> items;
  const ProgressSummary({
    this.totalAssignments = 0,
    this.submitted = 0,
    this.graded = 0,
    this.completionPercent = 0,
    this.averagePercent,
    this.averageMarks,
    this.items = const [],
  });

  factory ProgressSummary.fromJson(Map<String, dynamic> j) => ProgressSummary(
        totalAssignments: _i(j, 'totalAssignments'),
        submitted: _i(j, 'submitted'),
        graded: _i(j, 'graded'),
        completionPercent: _i(j, 'completionPercent'),
        averagePercent: _dbl(j['averagePercent']),
        averageMarks: _dbl(j['averageMarks']),
        items: ((j['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => ProgressItem.fromJson(e.cast<String, dynamic>()))
            .toList(),
      );
}

class CourseProgress {
  final String id, code, name;
  final ProgressSummary summary;
  const CourseProgress(
      {required this.id,
      required this.code,
      required this.name,
      required this.summary});

  factory CourseProgress.fromJson(Map<String, dynamic> j) => CourseProgress(
      id: _s(j, 'id'),
      code: _s(j, 'code'),
      name: _s(j, 'name'),
      summary: ProgressSummary.fromJson(j));
}

/// GET /student/progress
class StudentProgress {
  final ProgressSummary overall;
  final List<CourseProgress> courses;
  const StudentProgress(this.overall, this.courses);

  factory StudentProgress.fromJson(Map<String, dynamic> j) => StudentProgress(
        ProgressSummary.fromJson(
            ((j['overall'] as Map?) ?? const {}).cast<String, dynamic>()),
        ((j['courses'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => CourseProgress.fromJson(e.cast<String, dynamic>()))
            .toList(),
      );
}

/// GET /lecturer/courses/:id/students/:studentId
class StudentPerformance {
  final RosterEntry student;
  final String courseCode, courseName;
  final ProgressSummary summary;
  const StudentPerformance(
      this.student, this.courseCode, this.courseName, this.summary);

  factory StudentPerformance.fromJson(Map<String, dynamic> j) {
    final course = ((j['course'] as Map?) ?? const {}).cast<String, dynamic>();
    final sum = ProgressSummary.fromJson(j);
    final st = RosterEntry.fromJson(
        ((j['student'] as Map?) ?? const {}).cast<String, dynamic>());
    return StudentPerformance(st, _s(course, 'code'), _s(course, 'name'), sum);
  }
}

class AuditEntry {
  final String actorName, action, details;
  final DateTime createdAt;
  const AuditEntry(
      {required this.actorName,
      required this.action,
      this.details = '',
      required this.createdAt});

  factory AuditEntry.fromJson(Map<String, dynamic> j) => AuditEntry(
      actorName: _s(j, 'actorName'),
      action: _s(j, 'action'),
      details: _s(j, 'details'),
      createdAt: _d(j, 'createdAt'));
}

/// A page of results from a paginated admin endpoint.
class Paged<T> {
  final List<T> items;
  final int total, page;
  const Paged(this.items, this.total, this.page);
}
