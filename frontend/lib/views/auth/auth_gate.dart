import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/user.dart';
import '../../viewmodels/auth_view_model.dart';
import '../admin/admin_shell.dart';
import '../lecturer/lecturer_shell.dart';
import '../shell/main_shell.dart';
import 'login_screen.dart';
import 'splash_screen.dart';

/// Chooses the root screen from the authentication state (session management).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final status = context.select<AuthViewModel, AuthStatus>((a) => a.status);
    // The role comes from the server. Each role gets its own panel; the server still checks every request.
    final role = context.select<AuthViewModel, UserRole>(
        (a) => a.user?.role ?? UserRole.student);
    switch (status) {
      case AuthStatus.unknown:
        return const SplashScreen();
      case AuthStatus.authenticated:
        return switch (role) {
          UserRole.student => const MainShell(),
          UserRole.lecturer => const LecturerShell(),
          UserRole.admin => const AdminShell(),
        };
      case AuthStatus.unauthenticated:
        return const LoginScreen();
    }
  }
}
