import 'package:edutrack/core/network/api_config.dart';
import 'package:edutrack/models/user.dart';
import 'package:edutrack/repositories/admin_repository.dart';
import 'package:edutrack/repositories/auth_repository.dart';
import 'package:edutrack/repositories/lecturer_repository.dart';
import 'package:edutrack/services/storage/secure_storage_service.dart';
import 'package:edutrack/services/sync/sync_service.dart';
import 'package:edutrack/viewmodels/auth_view_model.dart';
import 'package:edutrack/views/auth/auth_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'helpers/scripted_api.dart';
import 'helpers/test_env.dart';

/// The AuthGate must show a different panel per role and never show another role's menu.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpGate(WidgetTester tester, {required UserRole? role}) async {
    FlutterSecureStorage.setMockInitialValues({});
    final storage = SecureStorageService();
    final api = ScriptedApi()
      ..online =
          false; // every request fails with a network error: screens show their error state
    final auth = AuthViewModel(
        repo: AuthRepository(api, storage),
        storage: storage,
        apiConfig: ApiConfig('http://stub/api'));
    if (role != null) {
      auth.user = User.fromJson(userJson(role: role.name));
      auth.status = AuthStatus.authenticated;
    } else {
      auth.status = AuthStatus.unauthenticated;
    }
    final env = TestEnv.create();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>.value(value: auth),
        ChangeNotifierProvider<SyncService>.value(value: env.sync),
        Provider<AdminRepository>.value(value: AdminRepository(api)),
        Provider<LecturerRepository>.value(value: LecturerRepository(api)),
      ],
      child: const MaterialApp(home: AuthGate()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    addTearDown(() => env.db.close());
  }

  testWidgets('signed out -> login screen', (tester) async {
    await pumpGate(tester, role: null);
    expect(find.text('Welcome back'), findsOneWidget);
  });

  testWidgets(
      'admin -> admin panel with Users and Courses tabs, no lecturer/student menus',
      (tester) async {
    await pumpGate(tester, role: UserRole.admin);
    expect(find.text('Users'), findsWidgets);
    expect(find.text('Courses'), findsWidgets);
    expect(find.text('Admin dashboard'), findsOneWidget);
    expect(find.text('Planner'), findsNothing); // student tab
    expect(find.text('Lecturer dashboard'), findsNothing);
  });

  testWidgets('lecturer -> lecturer panel, no admin or student menus',
      (tester) async {
    await pumpGate(tester, role: UserRole.lecturer);
    expect(find.text('Lecturer dashboard'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Users'), findsNothing);
    expect(find.text('Planner'), findsNothing);
  });
}
