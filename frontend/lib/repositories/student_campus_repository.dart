import '../core/errors/app_exception.dart';
import '../models/campus.dart';
import '../services/api/api_client.dart';
import '../services/database/api_cache.dart';

/// A result that may come from the local cache when the server could not be reached.
class Cached<T> {
  final T data;
  final bool fromCache;
  final DateTime? savedAt;
  const Cached(this.data, {this.fromCache = false, this.savedAt});
}

/// Student side of the institution features.
///  - READ: classes, assignments and announcements are cached in SQLite, so they open offline (read-only).
///  - WRITE: joining a class, leaving and submitting work need the server (submissions are not queued offline).
class StudentCampusRepository {
  final ApiClient api;
  final ApiCache cache;
  final String? Function() userId;
  StudentCampusRepository(this.api, this.cache, this.userId);

  String _key(String path) => '${userId() ?? 'anon'}|$path';

  Future<Cached<dynamic>> _read(String path) async {
    final key = _key(path);
    try {
      final res = await api.get(path);
      final data = res['data'];
      await cache.put(key, data);
      return Cached(data);
    } on NetworkException {
      final hit = await cache.get(key);
      if (hit == null) rethrow;
      return Cached(hit.value, fromCache: true, savedAt: hit.savedAt);
    }
  }

  List<Map<String, dynamic>> _maps(dynamic v) => ((v as List?) ?? const []).whereType<Map>().map((e) => e.cast<String, dynamic>()).toList();

  Future<Cached<List<CampusCourse>>> courses() async {
    final r = await _read('/student/courses');
    return Cached(_maps(r.data).map(CampusCourse.fromJson).toList(), fromCache: r.fromCache, savedAt: r.savedAt);
  }

  Future<Cached<List<CampusAssignment>>> assignments(String courseId) async {
    final r = await _read('/student/courses/$courseId/assignments');
    return Cached(_maps(r.data).map(CampusAssignment.fromJson).toList(), fromCache: r.fromCache, savedAt: r.savedAt);
  }

  Future<Cached<List<CampusAnnouncement>>> announcements() async {
    final r = await _read('/student/announcements');
    return Cached(_maps(r.data).map(CampusAnnouncement.fromJson).toList(), fromCache: r.fromCache, savedAt: r.savedAt);
  }

  Future<CampusCourse> enroll(String joinCode) async {
    final res = await api.post('/student/enroll', {'joinCode': joinCode.trim().toUpperCase()});
    return CampusCourse.fromJson((res['data'] as Map).cast<String, dynamic>());
  }

  Future<void> leave(String courseId) async {
    await api.delete('/student/courses/$courseId');
  }

  Future<void> submit(String assignmentId, String text) async {
    await api.put('/student/assignments/$assignmentId/submission', {'text': text.trim()});
  }
}
