import '../models/campus.dart';
import '../services/api/api_client.dart';

/// Admin-only calls (online only: administrative actions are never queued offline).
class AdminRepository {
  final ApiClient api;
  AdminRepository(this.api);

  Map<String, dynamic> _data(Map<String, dynamic> res) =>
      (res['data'] as Map?)?.cast<String, dynamic>() ?? {};
  List<Map<String, dynamic>> _items(Map<String, dynamic> res) =>
      ((_data(res)['items'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => e.cast<String, dynamic>())
          .toList();

  Future<Map<String, dynamic>> overview() async =>
      _data(await api.get('/admin/overview'));

  Future<Paged<AuditEntry>> auditLogs({int page = 1}) async {
    final res = await api
        .get('/admin/audit-logs', query: {'page': '$page', 'limit': '30'});
    return Paged(_items(res).map(AuditEntry.fromJson).toList(),
        (_data(res)['total'] as num?)?.toInt() ?? 0, page);
  }

  // ----------------------------------------------------------- users
  Future<Paged<CampusUser>> users(
      {String search = '', String? role, int page = 1}) async {
    final q = <String, String>{'page': '$page', 'limit': '30'};
    if (search.trim().isNotEmpty) q['search'] = search.trim();
    if (role != null) q['role'] = role;
    final res = await api.get('/admin/users', query: q);
    return Paged(_items(res).map(CampusUser.fromJson).toList(),
        (_data(res)['total'] as num?)?.toInt() ?? 0, page);
  }

  Future<CampusUser> createUser({
    required String name,
    required String email,
    required String password,
    required String role,
    String studentId = '',
    String program = '',
  }) async {
    final body = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      'role': role
    };
    if (studentId.trim().isNotEmpty) body['studentId'] = studentId.trim();
    if (program.trim().isNotEmpty) body['program'] = program.trim();
    return CampusUser.fromJson(_data(await api.post('/admin/users', body)));
  }

  Future<CampusUser> updateUser(String id,
          {required String name,
          String studentId = '',
          String program = ''}) async =>
      CampusUser.fromJson(_data(await api.put('/admin/users/$id', {
        'name': name.trim(),
        'studentId': studentId.trim(),
        'program': program.trim()
      })));

  Future<CampusUser> setRole(String id, String role) async =>
      CampusUser.fromJson(
          _data(await api.patch('/admin/users/$id/role', {'role': role})));

  Future<CampusUser> setActive(String id, bool active) async =>
      CampusUser.fromJson(_data(
          await api.patch('/admin/users/$id/status', {'isActive': active})));

  Future<void> deleteUser(String id) async {
    await api.delete('/admin/users/$id');
  }

  // ----------------------------------------------------------- courses
  Future<Paged<CampusCourse>> courses(
      {String search = '', int page = 1}) async {
    final q = <String, String>{'page': '$page', 'limit': '30'};
    if (search.trim().isNotEmpty) q['search'] = search.trim();
    final res = await api.get('/admin/courses', query: q);
    return Paged(_items(res).map(CampusCourse.fromJson).toList(),
        (_data(res)['total'] as num?)?.toInt() ?? 0, page);
  }

  Future<CampusCourse> createCourse(
          {required String code,
          required String name,
          String description = ''}) async =>
      CampusCourse.fromJson(_data(await api.post('/admin/courses', {
        'code': code.trim(),
        'name': name.trim(),
        'description': description.trim()
      })));

  Future<CampusCourse> updateCourse(String id,
          {required String code,
          required String name,
          String description = ''}) async =>
      CampusCourse.fromJson(_data(await api.put('/admin/courses/$id', {
        'code': code.trim(),
        'name': name.trim(),
        'description': description.trim()
      })));

  Future<void> deleteCourse(String id) async {
    await api.delete('/admin/courses/$id');
  }

  Future<CampusCourse> assignLecturer(
          String courseId, String? lecturerId) async =>
      CampusCourse.fromJson(_data(await api.patch(
          '/admin/courses/$courseId/lecturer', {'lecturerId': lecturerId})));

  Future<List<CampusUser>> courseStudents(String courseId) async {
    final res = await api.get('/admin/courses/$courseId/students');
    return ((res['data'] as List?) ?? const [])
        .whereType<Map>()
        .map((e) => CampusUser.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  Future<void> enroll(String courseId, String studentId) async {
    await api
        .post('/admin/courses/$courseId/enrollments', {'studentId': studentId});
  }

  Future<void> unenroll(String courseId, String studentId) async {
    await api.delete('/admin/courses/$courseId/enrollments/$studentId');
  }
}
