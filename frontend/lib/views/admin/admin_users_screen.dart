import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../models/user.dart';
import '../../repositories/admin_repository.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/form_dialog.dart';
import '../../widgets/common/notify.dart';
import '../../widgets/common/states.dart';
import '../../widgets/custom/status_chip.dart';

/// User management: search, filter by role, create student/lecturer accounts, edit, change role,
/// activate/deactivate and delete. Administrator accounts are read-only here (no privilege escalation).
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _search = TextEditingController();
  String _query = '';
  String? _role; // null = all
  int _version = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() => setState(() => _version++);

  Future<void> _create() async {
    final repo = context.read<AdminRepository>();
    final name = TextEditingController();
    final email = TextEditingController();
    final password = TextEditingController();
    final studentId = TextEditingController();
    var role = 'student';
    final saved = await showFormDialog(
      context,
      title: 'Create account',
      fields: [
        StatefulBuilder(
          builder: (context, setState) => DropdownButtonFormField<String>(
            value: role,
            decoration: const InputDecoration(
                labelText: 'Role', prefixIcon: Icon(Icons.badge_outlined)),
            items: const [
              DropdownMenuItem(value: 'student', child: Text('Student')),
              DropdownMenuItem(value: 'lecturer', child: Text('Lecturer'))
            ],
            onChanged: (v) => setState(() => role = v ?? 'student'),
          ),
        ),
        AppTextField(
            controller: name,
            label: 'Full name',
            icon: Icons.person_outline,
            validator: Validators.name),
        AppTextField(
            controller: email,
            label: 'Email',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: Validators.email),
        AppTextField(
            controller: password,
            label: 'Temporary password',
            icon: Icons.lock_outline,
            obscure: true,
            validator: Validators.password),
        AppTextField(
            controller: studentId,
            label: 'Student ID (optional)',
            icon: Icons.badge_outlined),
      ],
      onSubmit: () => repo.createUser(
          name: name.text,
          email: email.text,
          password: password.text,
          role: role,
          studentId: studentId.text),
    );
    if (saved && mounted) {
      Notify.success(context, 'Account created');
      _reload();
    }
  }

  Future<void> _edit(CampusUser u) async {
    final repo = context.read<AdminRepository>();
    final name = TextEditingController(text: u.name);
    final studentId = TextEditingController(text: u.studentId);
    final program = TextEditingController(text: u.program);
    final saved = await showFormDialog(
      context,
      title: 'Edit ${u.email}',
      fields: [
        AppTextField(
            controller: name,
            label: 'Full name',
            icon: Icons.person_outline,
            validator: Validators.name),
        AppTextField(
            controller: studentId,
            label: 'Student ID',
            icon: Icons.badge_outlined),
        AppTextField(
            controller: program,
            label: 'Programme',
            icon: Icons.school_outlined),
      ],
      onSubmit: () => repo.updateUser(u.id,
          name: name.text, studentId: studentId.text, program: program.text),
    );
    if (saved && mounted) {
      Notify.success(context, 'Account updated');
      _reload();
    }
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) {
        Notify.success(context, done);
        _reload();
      }
    } on AppException catch (e) {
      if (mounted) Notify.error(context, e.message);
    }
  }

  Future<void> _onAction(CampusUser u, String action) async {
    final repo = context.read<AdminRepository>();
    switch (action) {
      case 'edit':
        return _edit(u);
      case 'role':
        {
          final to = u.role == UserRole.student ? 'lecturer' : 'student';
          final ok = await confirmDialog(context,
              title: 'Change role?',
              message: '${u.name} will become a $to.',
              confirmLabel: 'Change');
          if (ok)
            await _run(() => repo.setRole(u.id, to), 'Role changed to $to');
        }
      case 'status':
        {
          final ok = await confirmDialog(
            context,
            title: u.isActive ? 'Deactivate account?' : 'Activate account?',
            message: u.isActive
                ? '${u.name} will be signed out and cannot log in until reactivated.'
                : '${u.name} will be able to log in again.',
            confirmLabel: u.isActive ? 'Deactivate' : 'Activate',
            destructive: u.isActive,
          );
          if (ok)
            await _run(() => repo.setActive(u.id, !u.isActive),
                u.isActive ? 'Account deactivated' : 'Account activated');
        }
      case 'delete':
        {
          final ok = await confirmDialog(context,
              title: 'Delete account?',
              message:
                  'This permanently deletes ${u.name} and all of their data (planner, enrolments, submissions).',
              confirmLabel: 'Delete',
              destructive: true);
          if (ok) await _run(() => repo.deleteUser(u.id), 'Account deleted');
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AdminRepository>();
    final me = context.read<AuthViewModel>().user?.id;
    return Scaffold(
      appBar: AppBar(title: const Text('Users')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _create,
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('New account')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search name, email or student ID',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _search.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
            onSubmitted: (v) => setState(() => _query = v.trim()),
          ),
        ),
        SizedBox(
          height: 52,
          child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                for (final f in const [
                  (null, 'All'),
                  ('student', 'Students'),
                  ('lecturer', 'Lecturers'),
                  ('admin', 'Admins')
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                        label: Text(f.$2),
                        selected: _role == f.$1,
                        onSelected: (_) => setState(() => _role = f.$1)),
                  ),
              ]),
        ),
        Expanded(
          child: AsyncView<Paged<CampusUser>>(
            key: ValueKey('$_query|$_role|$_version'),
            loader: () => repo.users(search: _query, role: _role),
            builder: (context, page, reload) {
              if (page.items.isEmpty) {
                return const EmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'No users found',
                    message: 'Try a different search or filter.');
              }
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                  itemCount: page.items.length + 1,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    if (i == page.items.length) {
                      return Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                            'Showing ${page.items.length} of ${page.total}. Use search to narrow the list.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall),
                      );
                    }
                    final u = page.items[i];
                    final locked = u.role == UserRole.admin || u.id == me;
                    return AppCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                            child: Text(u.name.isEmpty
                                ? '?'
                                : u.name[0].toUpperCase())),
                        title: Text(u.name),
                        subtitle: Text(u.email,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        trailing:
                            Row(mainAxisSize: MainAxisSize.min, children: [
                          Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                StatusChip(
                                    label: u.role.label,
                                    color: u.role == UserRole.admin
                                        ? AppColors.danger
                                        : (u.role == UserRole.lecturer
                                            ? AppColors.success
                                            : AppColors.info)),
                                if (!u.isActive)
                                  const Padding(
                                      padding: EdgeInsets.only(top: 4),
                                      child: StatusChip(
                                          label: 'Inactive',
                                          color: Colors.blueGrey)),
                              ]),
                          if (locked)
                            const Padding(
                                padding: EdgeInsets.only(left: 8),
                                child: Icon(Icons.lock_outline, size: 18))
                          else
                            PopupMenuButton<String>(
                              onSelected: (a) => _onAction(u, a),
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                    value: 'edit', child: Text('Edit details')),
                                PopupMenuItem(
                                    value: 'role',
                                    child: Text(u.role == UserRole.student
                                        ? 'Make lecturer'
                                        : 'Make student')),
                                PopupMenuItem(
                                    value: 'status',
                                    child: Text(u.isActive
                                        ? 'Deactivate'
                                        : 'Activate')),
                                const PopupMenuItem(
                                    value: 'delete', child: Text('Delete')),
                              ],
                            ),
                        ]),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
