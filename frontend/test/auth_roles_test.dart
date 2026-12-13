import 'package:edutrack/core/errors/app_exception.dart';
import 'package:edutrack/core/network/api_config.dart';
import 'package:edutrack/models/user.dart';
import 'package:edutrack/repositories/auth_repository.dart';
import 'package:edutrack/services/storage/secure_storage_service.dart';
import 'package:edutrack/viewmodels/auth_view_model.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/scripted_api.dart';

AuthViewModel makeAuth(ScriptedApi api) {
  final storage = SecureStorageService();
  return AuthViewModel(
      repo: AuthRepository(api, storage),
      storage: storage,
      apiConfig: ApiConfig('http://stub/api'));
}

Future<bool> register(AuthViewModel a) => a.register(
    name: 'New Student', email: 'new@example.com', password: 'Passw0rd1');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('User role', () {
    test(
        'role is parsed from the server and defaults to student for old cached users',
        () {
      expect(User.fromJson(userJson(role: 'admin')).isAdmin, isTrue);
      expect(User.fromJson(userJson(role: 'lecturer')).isLecturer, isTrue);
      final legacy =
          User.fromJson({'id': '1', 'name': 'Old', 'email': 'old@example.com'});
      expect(legacy.role, UserRole.student);
      expect(legacy.isStudent, isTrue);
    });

    test(
        'role survives toJson/fromJson and copyWith (cached session keeps the right panel)',
        () {
      final u = User.fromJson(userJson(role: 'lecturer'));
      expect(User.fromJson(u.toJson()).role, UserRole.lecturer);
      expect(u.copyWith(name: 'Other').role, UserRole.lecturer);
    });
  });

  group('sign-in', () {
    test('login stores the session and exposes the role', () async {
      final api = ScriptedApi()
        ..routes['POST /auth/login'] =
            (_, __) async => authResponse(role: 'admin');
      final auth = makeAuth(api);
      expect(await auth.login('admin@example.com', 'Passw0rd1'), isTrue);
      expect(auth.status, AuthStatus.authenticated);
      expect(auth.user!.role, UserRole.admin);
      expect(await auth.repo.readToken(), 'jwt-token');
    });

    test('wrong credentials -> error shown, still signed out', () async {
      final api = ScriptedApi()
        ..routes['POST /auth/login'] = (_, __) async =>
            throw const UnauthorizedException('Invalid email or password');
      final auth = makeAuth(api);
      expect(await auth.login('a@b.co', 'bad'), isFalse);
      expect(auth.error, 'Invalid email or password');
      expect(auth.status, isNot(AuthStatus.authenticated));
    });

    test(
        'a failing session set-up (local DB / sync) never turns a successful sign-in into an error',
        () async {
      final api = ScriptedApi()
        ..routes['POST /auth/login'] = (_, __) async => authResponse();
      final auth = makeAuth(api)
        ..onSessionChanged = (_) async => throw StateError('db not ready');
      expect(await auth.login('a@b.co', 'Passw0rd1'), isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(auth.status, AuthStatus.authenticated);
      expect(auth.error, isNull);
    });

    test('sign-in does not wait for the (slow) session set-up', () async {
      final api = ScriptedApi()
        ..routes['POST /auth/login'] = (_, __) async => authResponse();
      var finished = false;
      final auth = makeAuth(api)
        ..onSessionChanged = (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          finished = true;
        };
      expect(await auth.login('a@b.co', 'Passw0rd1'), isTrue);
      expect(finished,
          isFalse); // login() already returned while set-up is still running
    });
  });

  group('registration when the answer is lost (the "took too long" bug)', () {
    test(
        'timeout, but the account was created -> signs in with the same credentials, registers only once',
        () async {
      var created = false;
      final api = ScriptedApi()
        ..routes['POST /auth/register'] = (_, __) async {
          created = true; // the server DID create the account...
          throw const NetworkException(
              'The server took too long to respond.'); // ...but the phone never got the answer
        }
        ..routes['POST /auth/login'] = (_, __) async => created
            ? authResponse()
            : throw const UnauthorizedException('Invalid email or password');
      final auth = makeAuth(api);
      expect(await register(auth), isTrue);
      expect(auth.status, AuthStatus.authenticated);
      expect(auth.error, isNull);
      expect(api.count('POST /auth/register'), 1,
          reason: 'registration must never be retried blindly');
    });

    test('timeout and the account does NOT exist -> clear message, no sign-in',
        () async {
      final api = ScriptedApi()
        ..routes['POST /auth/register'] = (_, __) async { throw const NetworkException('The server took too long to respond.'); }
              ..routes['POST /auth/login'] = (_, __) async =>
                  throw const UnauthorizedException(
                      'Invalid email or password');
      final auth = makeAuth(api);
      expect(await register(auth), isFalse);
      expect(auth.error, contains('not created'));
      expect(auth.status, isNot(AuthStatus.authenticated));
      expect(api.count('POST /auth/register'), 1);
    });

    test(
        'server really unreachable -> says the account may exist and to try logging in',
        () async {
      final api = ScriptedApi()..online = false;
      final auth = makeAuth(api);
      expect(await register(auth), isFalse);
      expect(auth.error, contains('try logging in'));
    });

    test(
        'duplicate e-mail (409/validation) is reported as is, without any recovery attempt',
        () async {
      final api = ScriptedApi()
        ..routes['POST /auth/register'] = (_, __) async =>
            throw const ConflictException(
                'An account with this email already exists');
      final auth = makeAuth(api);
      expect(await register(auth), isFalse);
      expect(auth.error, 'An account with this email already exists');
      expect(api.count('POST /auth/login'), 0);
    });
  });

  group('session restore', () {
    test(
        'a deactivated account (403 from /auth/me) is signed out; an offline start keeps the cached session',
        () async {
      final storage = SecureStorageService();
      await storage.saveToken('jwt-token');
      await storage.saveUser(User.fromJson(userJson(role: 'lecturer')));

      final offline = ScriptedApi()..online = false;
      final a1 = AuthViewModel(
          repo: AuthRepository(offline, storage),
          storage: storage,
          apiConfig: ApiConfig('http://stub/api'));
      await a1.restore();
      await Future<void>.delayed(Duration.zero);
      expect(a1.status, AuthStatus.authenticated);
      expect(a1.user!.role, UserRole.lecturer);

      final deactivated = ScriptedApi()
        ..routes['GET /auth/me'] = (_, __) async =>
            throw const ForbiddenException(
                'Your account has been deactivated.');
      final a2 = AuthViewModel(
          repo: AuthRepository(deactivated, storage),
          storage: storage,
          apiConfig: ApiConfig('http://stub/api'));
      await a2.restore();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(a2.status, AuthStatus.unauthenticated);
    });

    test(
        'when the server says the role changed, the session is re-opened and the new role is used',
        () async {
      final storage = SecureStorageService();
      await storage.saveToken('jwt-token');
      await storage.saveUser(User.fromJson(userJson(role: 'student')));
      final api = ScriptedApi()
        ..routes['GET /auth/me'] = (_, __) async =>
            {'success': true, 'data': userJson(role: 'lecturer')};
      final seen = <UserRole>[];
      final auth = AuthViewModel(
          repo: AuthRepository(api, storage),
          storage: storage,
          apiConfig: ApiConfig('http://stub/api'))
        ..onSessionChanged = (u) async {
          if (u != null) seen.add(u.role);
        };
      await auth.restore();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(auth.user!.role, UserRole.lecturer);
      expect(seen, [UserRole.student, UserRole.lecturer]);
    });
  });
}
