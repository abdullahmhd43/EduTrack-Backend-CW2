import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/errors/app_exception.dart';
import '../core/network/api_config.dart';
import '../models/user.dart';
import '../repositories/auth_repository.dart';
import '../services/storage/secure_storage_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthViewModel extends ChangeNotifier {
  final AuthRepository repo;
  final SecureStorageService storage;
  final ApiConfig apiConfig;

  /// Wired by AppDependencies: reacts to login/logout (scope repositories to the user, load data, sync).
  Future<void> Function(User? user)? onSessionChanged;

  AuthStatus status = AuthStatus.unknown;
  User? user;
  bool loading = false;
  String? error;
  Map<String, String> fieldErrors = {};

  AuthViewModel(
      {required this.repo, required this.storage, required this.apiConfig});

  /// Restore the session from secure storage. Works fully offline: the cached user is enough.
  Future<void> restore() async {
    final savedUrl = await storage.readApiUrl();
    if (savedUrl != null && ApiConfig.isValid(savedUrl))
      apiConfig.baseUrl = savedUrl;
    final token = await repo.readToken();
    final cached = await repo.cachedUser();
    if (token != null && cached != null) {
      user = cached;
      status = AuthStatus.authenticated;
      await onSessionChanged?.call(user);
      notifyListeners();
      _verifyInBackground();
    } else {
      status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  Future<void> _verifyInBackground() async {
    try {
      final fresh = await repo.fetchMe();
      final roleChanged = fresh.role != user?.role;
      user = fresh;
      // An admin may have changed this account's role: reopen the session so the right panel is shown.
      if (roleChanged) await onSessionChanged?.call(user);
      notifyListeners();
    } on UnauthorizedException {
      await logout();
    } on ForbiddenException {
      await logout(); // account deactivated by an administrator
    } catch (_) {
      // offline or server down: keep working with the cached profile
    }
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('[auth] $message');
  }

  Future<bool> login(String email, String password) =>
      _auth(() => repo.login(email, password));

  /// Public registration (always creates a student).
  /// If the answer is lost (timeout) the account may still have been created. We never repeat the registration
  /// blindly (that would end in "email already exists" or a duplicate); we log in with the same credentials instead.
  Future<bool> register(
          {required String name,
          required String email,
          required String password,
          String studentId = '',
          String program = ''}) =>
      _auth(
          () => repo.register(
              name: name,
              email: email,
              password: password,
              studentId: studentId,
              program: program),
          recoverWith: () => repo.login(email, password));

  Future<bool> _auth(Future<User> Function() action,
      {Future<User> Function()? recoverWith}) async {
    loading = true;
    error = null;
    fieldErrors = {};
    notifyListeners();
    final sw = Stopwatch()..start();
    try {
      User signedIn;
      try {
        signedIn = await action();
        _log('server answered in ${sw.elapsedMilliseconds}ms');
      } on NetworkException catch (original) {
        if (recoverWith == null) rethrow;
        _log(
            'no answer after ${sw.elapsedMilliseconds}ms, checking whether the account was created');
        try {
          signedIn = await recoverWith();
        } on UnauthorizedException {
          throw NetworkException(
              '${original.message} Your account was not created. Please try again.');
        } on NetworkException {
          throw const NetworkException(
              'The server did not answer. Your account may have been created: try logging in before registering again.');
        }
      }
      user = signedIn;
      status = AuthStatus.authenticated;
      loading = false;
      notifyListeners();
      // Opening the session loads local data and starts a sync. It must not delay (or fail) the sign-in.
      unawaited(_openSession(signedIn));
      return true;
    } on ValidationException catch (e) {
      error = e.message;
      fieldErrors = e.fieldErrors;
    } on AppException catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Unexpected error. Please try again.';
    }
    loading = false;
    notifyListeners();
    return false;
  }

  Future<void> _openSession(User u) async {
    final sw = Stopwatch()..start();
    try {
      await onSessionChanged?.call(u);
      _log('session opened in ${sw.elapsedMilliseconds}ms');
    } catch (e) {
      _log('session setup failed (sign-in is still valid): $e');
    }
  }

  Future<String?> updateProfile(
      {required String name,
      required String studentId,
      required String program}) async {
    try {
      user = await repo.updateProfile(
          name: name, studentId: studentId, program: program);
      notifyListeners();
      return null;
    } on AppException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not update profile.';
    }
  }

  Future<void> logout() async {
    if (status != AuthStatus.authenticated) return;
    await repo.logout();
    user = null;
    status = AuthStatus.unauthenticated;
    error = null;
    await onSessionChanged?.call(null);
    notifyListeners();
  }

  Future<void> setApiUrl(String url) async {
    apiConfig.baseUrl = url;
    await storage.saveApiUrl(apiConfig.baseUrl);
    notifyListeners();
  }

  void clearError() {
    error = null;
    fieldErrors = {};
    notifyListeners();
  }
}
