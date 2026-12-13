import 'package:edutrack/core/core_exports.dart';
import 'package:edutrack/models/campus.dart';
import 'package:edutrack/models/user.dart';
import 'package:edutrack/repositories/admin_repository.dart';
import 'package:edutrack/repositories/lecturer_repository.dart';
import 'package:edutrack/repositories/student_campus_repository.dart';
import 'package:edutrack/services/database/api_cache.dart';
import 'package:edutrack/services/database/app_database.dart';
import 'package:edutrack/services/database/entity_spec.dart';
import 'package:edutrack/widgets/custom/progress_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/scripted_api.dart';

void main() {
  sqfliteFfiInit();

  group('campus models', () {
    test('course: lecturer name is read from the nested object', () {
      final c = CampusCourse.fromJson({
        'id': 'c1',
        'code': 'CI6330',
        'name': 'Mobile',
        'lecturer': {'name': 'Dr X'},
        'studentCount': 3,
      });
      expect(c.lecturerName, 'Dr X');
      expect(c.studentCount, 3);
    });

    test('assignment with and without a submission', () {
      final a = CampusAssignment.fromJson({
        'id': 'a1',
        'courseId': 'c1',
        'title': 'Report',
        'dueDate': '2030-01-01T10:00:00.000Z',
        'maxMarks': 20,
        'submission': {
          'id': 's1',
          'text': 'x',
          'status': 'graded',
          'marks': 17,
          'feedback': 'good',
          'updatedAt': '2030-01-01T10:00:00.000Z'
        },
      });
      expect(a.submission!.graded, isTrue);
      expect(a.submission!.marks, 17);
      expect(a.overdue, isFalse);
      expect(
          CampusAssignment.fromJson({
            'id': 'a2',
            'courseId': 'c1',
            'title': 'T',
            'dueDate': '2000-01-01T00:00:00.000Z'
          }).overdue,
          isTrue);
    });

    test(
        'user list entry: missing role means student, isActive defaults to true',
        () {
      final u =
          CampusUser.fromJson({'id': '1', 'name': 'A', 'email': 'a@b.co'});
      expect(u.role, UserRole.student);
      expect(u.isActive, isTrue);
      expect(
          CampusUser.fromJson({
            'id': '2',
            'name': 'B',
            'email': 'b@b.co',
            'isActive': false
          }).isActive,
          isFalse);
    });
  });

  group('offline cache for the student campus data', () {
    late AppDatabase db;
    late ApiCache cache;
    late ScriptedApi api;
    late StudentCampusRepository repo;

    setUp(() {
      db = AppDatabase(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      cache = ApiCache(db);
      api = ScriptedApi();
      repo = StudentCampusRepository(api, cache, () => 'u1');
      api.routes['GET /student/courses'] = (_, __) async => {
            'success': true,
            'data': [
              {
                'id': 'c1',
                'code': 'CI6330',
                'name': 'Mobile',
                'lecturer': {'name': 'Dr X'}
              },
            ],
          };
    });

    tearDown(() => db.close());

    test('online: returns fresh data and saves it', () async {
      final r = await repo.courses();
      expect(r.fromCache, isFalse);
      expect(r.data.single.code, 'CI6330');
      expect(await cache.get('u1|/student/courses'), isNotNull);
    });

    test('offline: returns the saved copy, marked as cached', () async {
      await repo.courses();
      api.online = false;
      final r = await repo.courses();
      expect(r.fromCache, isTrue);
      expect(r.savedAt, isNotNull);
      expect(r.data.single.name, 'Mobile');
    });

    test(
        'offline with nothing saved: the network error is reported (not an empty list)',
        () async {
      api.online = false;
      await expectLater(repo.courses(), throwsA(isA<NetworkException>()));
    });

    test(
        'a server answer other than "unreachable" (e.g. 403) is NOT hidden by the cache',
        () async {
      await repo.courses();
      api.routes['GET /student/courses'] =
          (_, __) async => throw const ForbiddenException();
      await expectLater(repo.courses(), throwsA(isA<ForbiddenException>()));
    });

    test('cache is per user and can be cleared', () async {
      await repo.courses();
      await cache.put('u2|/student/courses', []);
      await cache.clearUser('u1');
      expect(await cache.get('u1|/student/courses'), isNull);
      expect(await cache.get('u2|/student/courses'), isNotNull);
    });

    test(
        'submitting work is online-only: offline it fails instead of being queued',
        () async {
      api.online = false;
      await expectLater(
          repo.submit('a1', 'my work'), throwsA(isA<NetworkException>()));
    });

    test(
        'progress is parsed (average, completion, marks, feedback) and cached for offline use',
        () async {
      api.routes['GET /student/progress'] = (_, __) async => {
            'success': true,
            'data': {
              'overall': {
                'totalAssignments': 2,
                'submitted': 2,
                'graded': 1,
                'completionPercent': 100,
                'averagePercent': 75.0,
                'averageMarks': 15,
                'items': [
                  {
                    'assignmentId': 'a1',
                    'courseCode': 'CI1',
                    'title': 'Report',
                    'status': 'graded',
                    'marks': 15,
                    'maxMarks': 20,
                    'feedback': 'Good',
                    'dueDate': '2030-01-01T10:00:00.000Z'
                  },
                  {
                    'assignmentId': 'a2',
                    'courseCode': 'CI1',
                    'title': 'Quiz',
                    'status': 'submitted',
                    'marks': null,
                    'maxMarks': 10,
                    'feedback': ''
                  },
                ],
              },
              'courses': [
                {
                  'id': 'c1',
                  'code': 'CI1',
                  'name': 'Intro',
                  'totalAssignments': 2,
                  'submitted': 2,
                  'graded': 1,
                  'completionPercent': 100,
                  'averagePercent': 75.0,
                  'items': []
                },
              ],
            },
          };
      final live = await repo.progress();
      expect(live.fromCache, isFalse);
      expect(live.data.overall.averagePercent, 75.0);
      expect(live.data.overall.completionPercent, 100);
      expect(live.data.overall.items.first.percent, 75.0);
      expect(live.data.overall.items.first.feedback, 'Good');
      expect(live.data.overall.items.last.percent, isNull); // not graded yet
      expect(live.data.courses.single.code, 'CI1');

      api.online = false;
      final offline = await repo.progress();
      expect(offline.fromCache, isTrue);
      expect(offline.data.overall.graded, 1);
    });

    test('progress with nothing graded: average is null, not zero', () {
      final p = ProgressSummary.fromJson({
        'totalAssignments': 1,
        'submitted': 0,
        'graded': 0,
        'completionPercent': 0,
        'averagePercent': null,
        'items': []
      });
      expect(p.averagePercent, isNull);
      expect(percentText(p.averagePercent), '–');
    });

    test('lecturer student-performance response is parsed', () {
      final p = StudentPerformance.fromJson({
        'student': {'id': 's1', 'name': 'Stu', 'email': 's@x.co'},
        'course': {'id': 'c1', 'code': 'CI1', 'name': 'Intro'},
        'totalAssignments': 1,
        'submitted': 1,
        'graded': 1,
        'completionPercent': 100,
        'averagePercent': 90.0,
        'averageMarks': 18,
        'items': [
          {
            'assignmentId': 'a1',
            'title': 'R',
            'status': 'graded',
            'marks': 18,
            'maxMarks': 20,
            'feedback': 'Great'
          }
        ],
      });
      expect(p.student.name, 'Stu');
      expect(p.courseCode, 'CI1');
      expect(p.summary.items.single.feedback, 'Great');
      expect(p.summary.averagePercent, 90.0);
    });
  });

  group('database upgrade v1 -> v2 keeps existing planner data', () {
    test('file-based: v1 file is upgraded in place', () async {
      final dir = await databaseFactoryFfi.getDatabasesPath();
      final path =
          '$dir/upgrade_test_${DateTime.now().microsecondsSinceEpoch}.db';
      final old = await databaseFactoryFfi.openDatabase(path,
          options: OpenDatabaseOptions(version: 1));
      await old.execute(AppDatabase.createTableSql(Specs.course));
      await old.insert('courses', {
        'localId': 'l1',
        'userId': 'u1',
        'name': 'Kept',
        'code': 'K1',
        'createdAt': '2026-01-01T00:00:00Z',
        'updatedAt': '2026-01-01T00:00:00Z',
      });
      await old.close();

      final db = AppDatabase(factory: databaseFactoryFfi, path: path);
      final d = await db.database;
      expect((await d.query('courses')).single['name'], 'Kept');
      await ApiCache(db).put('k', {'a': 1});
      expect((await ApiCache(db).get('k'))!.value, {'a': 1});
      await db.close();
      await databaseFactoryFfi.deleteDatabase(path);
    });
  });

  group('repositories talk to the right endpoints', () {
    test('admin: role change, deactivate and enrol use PATCH/POST on /admin',
        () async {
      final api = ScriptedApi();
      final user = {
        'id': 'u9',
        'name': 'N',
        'email': 'n@b.co',
        'role': 'lecturer',
        'isActive': true
      };
      api.routes['PATCH /admin/users/u9/role'] = (_, body) async => {
            'success': true,
            'data': {...user, 'role': body!['role']}
          };
      api.routes['PATCH /admin/users/u9/status'] = (_, body) async => {
            'success': true,
            'data': {...user, 'isActive': body!['isActive']}
          };
      api.routes['POST /admin/courses/c1/enrollments'] =
          (_, __) async => {'success': true, 'data': user};
      final repo = AdminRepository(api);
      expect((await repo.setRole('u9', 'lecturer')).role, UserRole.lecturer);
      expect((await repo.setActive('u9', false)).isActive, isFalse);
      await repo.enroll('c1', 'u9');
      expect(api.calls, [
        'PATCH /admin/users/u9/role',
        'PATCH /admin/users/u9/status',
        'POST /admin/courses/c1/enrollments'
      ]);
    });

    test(
        'lecturer: assignment due date is sent as UTC ISO text and marks as a number',
        () async {
      final api = ScriptedApi();
      Map<String, dynamic>? sent;
      api.routes['POST /lecturer/courses/c1/assignments'] = (_, body) async {
        sent = body;
        return {'success': true, 'data': {}};
      };
      await LecturerRepository(api).createAssignment('c1',
          title: ' Essay ', due: DateTime(2030, 5, 1, 23, 59), maxMarks: 50);
      expect(sent!['title'], 'Essay');
      expect(sent!['maxMarks'], 50);
      expect((sent!['dueDate'] as String).endsWith('Z'), isTrue);
    });
  });
}
