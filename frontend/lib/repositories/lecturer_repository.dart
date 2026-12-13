import '../models/campus.dart';
import '../services/api/api_client.dart';

/// Lecturer-only calls. The server only ever returns courses assigned to the signed-in lecturer.
class LecturerRepository {
  final ApiClient api;
  LecturerRepository(this.api);

  dynamic _data(Map<String, dynamic> res) => res['data'];
  List<Map<String, dynamic>> _list(Map<String, dynamic> res) =>
      ((_data(res) as List?) ?? const [])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();

  Future<Map<String, dynamic>> dashboard() async =>
      (_data(await api.get('/lecturer/dashboard')) as Map)
          .cast<String, dynamic>();

  Future<List<CampusCourse>> courses() async =>
      _list(await api.get('/lecturer/courses'))
          .map(CampusCourse.fromJson)
          .toList();

  /// Returns (students, number of assignments in the course).
  Future<(List<RosterEntry>, int)> students(String courseId) async {
    final d =
        (_data(await api.get('/lecturer/courses/$courseId/students')) as Map)
            .cast<String, dynamic>();
    final list = ((d['students'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => RosterEntry.fromJson(e.cast<String, dynamic>()))
        .toList();
    return (list, (d['totalAssignments'] as num?)?.toInt() ?? 0);
  }

  Future<StudentPerformance> studentPerformance(
          String courseId, String studentId) async =>
      StudentPerformance.fromJson((_data(await api
              .get('/lecturer/courses/$courseId/students/$studentId')) as Map)
          .cast<String, dynamic>());

  // ----------------------------------------------------------- assignments
  Future<List<CampusAssignment>> assignments(String courseId) async =>
      _list(await api.get('/lecturer/courses/$courseId/assignments'))
          .map(CampusAssignment.fromJson)
          .toList();

  Map<String, dynamic> _assignmentBody(
          String title, String description, DateTime due, int maxMarks) =>
      {
        'title': title.trim(),
        'description': description.trim(),
        'dueDate': due.toUtc().toIso8601String(),
        'maxMarks': maxMarks
      };

  Future<void> createAssignment(String courseId,
      {required String title,
      String description = '',
      required DateTime due,
      int maxMarks = 100}) async {
    await api.post('/lecturer/courses/$courseId/assignments',
        _assignmentBody(title, description, due, maxMarks));
  }

  Future<void> updateAssignment(String id,
      {required String title,
      String description = '',
      required DateTime due,
      int maxMarks = 100}) async {
    await api.put('/lecturer/assignments/$id',
        _assignmentBody(title, description, due, maxMarks));
  }

  Future<void> deleteAssignment(String id) async {
    await api.delete('/lecturer/assignments/$id');
  }

  Future<List<CampusSubmission>> submissions(String assignmentId) async {
    final d =
        (_data(await api.get('/lecturer/assignments/$assignmentId/submissions'))
                as Map)
            .cast<String, dynamic>();
    return ((d['submissions'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => CampusSubmission.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<void> grade(String submissionId,
      {required num marks, String feedback = ''}) async {
    await api.put('/lecturer/submissions/$submissionId/grade',
        {'marks': marks, 'feedback': feedback.trim()});
  }

  // ----------------------------------------------------------- announcements
  Future<List<CampusAnnouncement>> announcements(String courseId) async =>
      _list(await api.get('/lecturer/courses/$courseId/announcements'))
          .map(CampusAnnouncement.fromJson)
          .toList();

  Future<void> createAnnouncement(String courseId,
      {required String title, required String message}) async {
    await api.post('/lecturer/courses/$courseId/announcements',
        {'title': title.trim(), 'message': message.trim()});
  }

  Future<void> updateAnnouncement(String id,
      {required String title, required String message}) async {
    await api.put('/lecturer/announcements/$id',
        {'title': title.trim(), 'message': message.trim()});
  }

  Future<void> deleteAnnouncement(String id) async {
    await api.delete('/lecturer/announcements/$id');
  }
}
