import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../repositories/lecturer_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/form_dialog.dart';
import '../../widgets/common/notify.dart';
import '../../widgets/common/states.dart';
import '../../widgets/custom/join_code_chip.dart';
import 'lecturer_course_screen.dart';

class LecturerCoursesScreen extends StatefulWidget {
  const LecturerCoursesScreen({super.key});

  @override
  State<LecturerCoursesScreen> createState() => _LecturerCoursesScreenState();
}

class _LecturerCoursesScreenState extends State<LecturerCoursesScreen> {
  final _view = GlobalKey<AsyncViewState<List<CampusCourse>>>();

  Future<void> _create() async {
    final repo = context.read<LecturerRepository>();
    final code = TextEditingController();
    final name = TextEditingController();
    final desc = TextEditingController();
    final saved = await showFormDialog(
      context,
      title: 'New course',
      fields: [
        AppTextField(controller: code, label: 'Course code', icon: Icons.tag, validator: (v) => Validators.required(v, 'Code')),
        AppTextField(controller: name, label: 'Course name', icon: Icons.menu_book_outlined, validator: (v) => Validators.required(v, 'Name')),
        AppTextField(controller: desc, label: 'Description (optional)', icon: Icons.notes, maxLines: 3),
      ],
      onSubmit: () => repo.createCourse(code: code.text, name: name.text, description: desc.text),
    );
    if (saved && mounted) {
      Notify.success(context, 'Course created');
      _view.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<LecturerRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('My courses')),
      floatingActionButton: FloatingActionButton.extended(onPressed: _create, icon: const Icon(Icons.add), label: const Text('New course')),
      body: AsyncView<List<CampusCourse>>(
        key: _view,
        loader: repo.courses,
        builder: (context, courses, reload) {
          if (courses.isEmpty) {
            return const EmptyState(
              icon: Icons.menu_book_outlined,
              title: 'No courses assigned',
              message: 'An administrator can assign courses to you, or you can create your own with the button below.',
            );
          }
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              itemCount: courses.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final c = courses[i];
                return AppCard(
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => LecturerCourseScreen(course: c)));
                    reload();
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(c.code, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
                    Text(c.name, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Icon(Icons.groups_outlined, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Text('${c.studentCount} students'),
                      const SizedBox(width: 12),
                      Icon(Icons.assignment_outlined, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                      const SizedBox(width: 4),
                      Text('${c.assignmentCount} assignments'),
                      const Spacer(),
                      if (c.joinCode != null) JoinCodeChip(c.joinCode!),
                    ]),
                  ]),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
