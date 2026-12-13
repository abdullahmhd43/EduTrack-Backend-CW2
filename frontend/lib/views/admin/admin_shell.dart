import 'package:flutter/material.dart';

import '../profile/profile_screen.dart';
import 'admin_courses_screen.dart';
import 'admin_dashboard_screen.dart';
import 'admin_users_screen.dart';
import 'audit_log_screen.dart';

/// Admin panel: Dashboard, Users, Courses, More (audit log, account). Online only.
class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _index = 0;
  int _refresh = 0;

  void _go(int i) => setState(() {
        if (i != _index && i < 3) _refresh++;
        _index = i;
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: IndexedStack(index: _index, children: [
          AdminDashboardScreen(key: ValueKey('dash$_refresh')),
          AdminUsersScreen(key: ValueKey('users$_refresh')),
          AdminCoursesScreen(key: ValueKey('courses$_refresh')),
          const _AdminMore(),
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
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people),
              label: 'Users'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Courses'),
          NavigationDestination(
              icon: Icon(Icons.apps_outlined),
              selectedIcon: Icon(Icons.apps),
              label: 'More'),
        ],
      ),
    );
  }
}

class _AdminMore extends StatelessWidget {
  const _AdminMore();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(
          elevation: 0,
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.history),
              title: const Text('Audit log'),
              subtitle: const Text('Recent administrative actions'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const AuditLogScreen())),
            ),
            ListTile(
              leading: const Icon(Icons.person_outline),
              title: const Text('Account & settings'),
              subtitle: const Text('Profile, server address, log out'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const ProfileScreen())),
            ),
          ]),
        ),
      ]),
    );
  }
}
