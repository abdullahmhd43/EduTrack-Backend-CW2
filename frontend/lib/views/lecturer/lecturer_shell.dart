import 'package:flutter/material.dart';

import '../profile/profile_screen.dart';
import 'lecturer_courses_screen.dart';
import 'lecturer_dashboard_screen.dart';

/// Lecturer panel: Dashboard, My courses, Account. Online only (lecturer actions are never queued offline).
class LecturerShell extends StatefulWidget {
  const LecturerShell({super.key});

  @override
  State<LecturerShell> createState() => _LecturerShellState();
}

class _LecturerShellState extends State<LecturerShell> {
  int _index = 0;
  int _refresh = 0; // bumped when returning to a data tab so it reloads

  void _go(int i) => setState(() {
        if (i != _index && i < 2) _refresh++;
        _index = i;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: [
          LecturerDashboardScreen(
              key: ValueKey('dash$_refresh'), onOpenCourses: () => _go(1)),
          LecturerCoursesScreen(key: ValueKey('courses$_refresh')),
          const ProfileScreen(),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _go,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Courses'),
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Account'),
        ],
      ),
    );
  }
}
