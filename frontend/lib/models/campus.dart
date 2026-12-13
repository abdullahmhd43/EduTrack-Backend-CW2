import 'user.dart';

/// Models for the institution-managed (online) part of EduTrack: official courses, lecturer assignments,
/// submissions and announcements. They are separate from the student's private offline planner models.

String _s(Map<String, dynamic> j, String k) => (j[k] ?? '').toString();
int _i(Map<String, dynamic> j, String k) => (j[k] is num) ? (j[k] as num).toInt() : 0;
DateTime _d(Map<String, dynamic> j, String k) => DateTime.tryParse(_s(j, k))?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0);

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
  final String? joinCode; // only admins/lecturers receive it
  final String? lecturerId, lecturerName;
  final int studentCount, assignmentCount;
  const CampusCourse({
    required this.id,
    required this.code,
    required this.name,
    this.description = '',
    this.joinCode,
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
      joinCode: j['joinCode']?.toString(),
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
  final CampusSubmission? submission; // the signed-in student's own work (student view only)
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
        submission: j['submission'] is Map<String, dynamic> ? CampusSubmission.fromJson(j['submission'] as Map<String, dynamic>) : null,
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

  factory CampusAnnouncement.fromJson(Map<String, dynamic> j) => CampusAnnouncement(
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
  final int submitted, graded;
  const RosterEntry({
    required this.id,
    required this.name,
    required this.email,
    this.studentId = '',
    this.program = '',
    this.submitted = 0,
    this.graded = 0,
  });

  factory RosterEntry.fromJson(Map<String, dynamic> j) => RosterEntry(
        id: _s(j, 'id'),
        name: _s(j, 'name'),
        email: _s(j, 'email'),
        studentId: _s(j, 'studentId'),
        program: _s(j, 'program'),
        submitted: _i(j, 'submitted'),
        graded: _i(j, 'graded'),
      );
}

class AuditEntry {
  final String actorName, action, details;
  final DateTime createdAt;
  const AuditEntry({required this.actorName, required this.action, this.details = '', required this.createdAt});

  factory AuditEntry.fromJson(Map<String, dynamic> j) =>
      AuditEntry(actorName: _s(j, 'actorName'), action: _s(j, 'action'), details: _s(j, 'details'), createdAt: _d(j, 'createdAt'));
}

/// A page of results from a paginated admin endpoint.
class Paged<T> {
  final List<T> items;
  final int total, page;
  const Paged(this.items, this.total, this.page);
}
