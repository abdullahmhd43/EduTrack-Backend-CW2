import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../repositories/admin_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/form_dialog.dart';
import '../../widgets/common/notify.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/common/states.dart';

/// Course administration: edit/delete, assign a lecturer, see and manage enrolled students.
class AdminCourseScreen extends StatefulWidget {
  final CampusCourse course;
  const AdminCourseScreen({super.key, required this.course});

  @override
  State<AdminCourseScreen> createState() => _AdminCourseScreenState();
}

class _AdminCourseScreenState extends State<AdminCourseScreen> {
  late CampusCourse _course = widget.course;
  int _version = 0;

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) {
        Notify.success(context, done);
        setState(() => _version++);
      }
    } on AppException catch (e) {
      if (mounted) Notify.error(context, e.message);
    }
  }

  Future<void> _edit() async {
    final repo = context.read<AdminRepository>();
    final code = TextEditingController(text: _course.code);
    final name = TextEditingController(text: _course.name);
    final desc = TextEditingController(text: _course.description);
    CampusCourse? updated;
    final saved = await showFormDialog(
      context,
      title: 'Edit course',
      fields: [
        AppTextField(
            controller: code,
            label: 'Course code',
            validator: (v) => Validators.required(v, 'Code')),
        AppTextField(
            controller: name,
            label: 'Course name',
            validator: (v) => Validators.required(v, 'Name')),
        AppTextField(controller: desc, label: 'Description', maxLines: 3),
      ],
      onSubmit: () async => updated = await repo.updateCourse(_course.id,
          code: code.text, name: name.text, description: desc.text),
    );
    if (saved && mounted && updated != null) {
      setState(() => _course = updated!);
      Notify.success(context, 'Course updated');
    }
  }

  Future<void> _delete() async {
    final repo = context.read<AdminRepository>();
    final ok = await confirmDialog(context,
        title: 'Delete course?',
        message:
            'This also deletes its assignments, submissions, announcements and enrolments. This cannot be undone.',
        confirmLabel: 'Delete',
        destructive: true);
    if (!ok) return;
    try {
      await repo.deleteCourse(_course.id);
      if (mounted) {
        Notify.success(context, 'Course deleted');
        Navigator.of(context).pop();
      }
    } on AppException catch (e) {
      if (mounted) Notify.error(context, e.message);
    }
  }

  Future<void> _assignLecturer() async {
    final repo = context.read<AdminRepository>();
    final List<CampusUser> lecturers;
    try {
      lecturers = (await repo.users(role: 'lecturer'))
          .items
          .where((u) => u.isActive)
          .toList();
    } on AppException catch (e) {
      if (mounted) Notify.error(context, e.message);
      return;
    }
    if (!mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Assign lecturer'),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, ''),
              child: const Text('Unassigned',
                  style: TextStyle(fontStyle: FontStyle.italic))),
          if (lecturers.isEmpty)
            const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                    'No active lecturers. Create a lecturer account in the Users tab first.')),
          for (final l in lecturers)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, l.id),
              child: Row(children: [
                Expanded(child: Text('${l.name}\n${l.email}')),
                if (l.id == _course.lecturerId)
                  const Icon(Icons.check, size: 18),
              ]),
            ),
        ],
      ),
    );
    if (picked == null) return;
    await _run(() async {
      final updated =
          await repo.assignLecturer(_course.id, picked.isEmpty ? null : picked);
      if (mounted) setState(() => _course = updated);
    }, picked.isEmpty ? 'Lecturer removed' : 'Lecturer assigned');
  }

  Future<void> _enrol() async {
    final repo = context.read<AdminRepository>();
    final search = TextEditingController();
    final student = await showDialog<CampusUser>(
      context: context,
      builder: (ctx) {
        var results = <CampusUser>[];
        var busy = false;
        String? error;
        return StatefulBuilder(
          builder: (ctx, setState) {
            Future<void> find() async {
              setState(() {
                busy = true;
                error = null;
              });
              try {
                final p =
                    await repo.users(search: search.text, role: 'student');
                setState(() {
                  results = p.items.where((u) => u.isActive).toList();
                  busy = false;
                });
              } on AppException catch (e) {
                setState(() {
                  error = e.message;
                  busy = false;
                });
              }
            }

            return AlertDialog(
              title: const Text('Enrol a student'),
              content: SizedBox(
                width: 420,
                height: 360,
                child: Column(children: [
                  TextField(
                    controller: search,
                    autofocus: true,
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search name, email or student ID',
                      suffixIcon: IconButton(
                          icon: const Icon(Icons.search), onPressed: find),
                    ),
                    onSubmitted: (_) => find(),
                  ),
                  const SizedBox(height: 8),
                  if (busy) const LinearProgressIndicator(),
                  if (error != null)
                    Text(error!,
                        style:
                            TextStyle(color: Theme.of(ctx).colorScheme.error)),
                  Expanded(
                    child: results.isEmpty
                        ? const Center(
                            child: Text('Search for a student to enrol.'))
                        : ListView(children: [
                            for (final u in results)
                              ListTile(
                                  title: Text(u.name),
                                  subtitle: Text(u.email),
                                  onTap: () => Navigator.pop(ctx, u)),
                          ]),
                  ),
                ]),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel'))
              ],
            );
          },
        );
      },
    );
    if (student == null) return;
    await _run(
        () => repo.enroll(_course.id, student.id), '${student.name} enrolled');
  }

  Future<void> _remove(CampusUser s) async {
    final repo = context.read<AdminRepository>();
    final ok = await confirmDialog(context,
        title: 'Remove student?',
        message:
            '${s.name} will lose access to this course and their submissions for it will be deleted.',
        confirmLabel: 'Remove',
        destructive: true);
    if (ok)
      await _run(() => repo.unenroll(_course.id, s.id), 'Student removed');
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AdminRepository>();
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_course.code),
        actions: [
          IconButton(
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _edit),
          IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        AppCard(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_course.name,
                style: t.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800)),
            if (_course.description.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(_course.description)
            ],
            const SizedBox(height: 12),
            Row(children: [
              const Icon(Icons.person_outline, size: 18),
              const SizedBox(width: 6),
              Expanded(
                  child: Text(_course.lecturerName ?? 'No lecturer assigned')),
              TextButton(
                  onPressed: _assignLecturer,
                  child:
                      Text(_course.lecturerName == null ? 'Assign' : 'Change')),
            ]),
          ]),
        ),
        SectionHeader('Enrolled students',
            actionLabel: 'Enrol', onAction: _enrol),
        AsyncView<List<CampusUser>>(
          key: ValueKey(_version),
          loader: () => repo.courseStudents(_course.id),
          builder: (context, students, reload) {
            if (students.isEmpty) {
              return const SizedBox(
                  height: 180,
                  child: EmptyState(
                      icon: Icons.groups_outlined,
                      title: 'No students enrolled',
                      message:
                          'Tap Enrol above to add students to this course.'));
            }
            return Column(children: [
              for (final s in students)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                          child: Text(
                              s.name.isEmpty ? '?' : s.name[0].toUpperCase())),
                      title: Text(s.name),
                      subtitle: Text(s.email),
                      trailing: IconButton(
                          tooltip: 'Remove',
                          icon: const Icon(Icons.person_remove_outlined),
                          onPressed: () => _remove(s)),
                    ),
                  ),
                ),
            ]);
          },
        ),
      ]),
    );
  }
}
