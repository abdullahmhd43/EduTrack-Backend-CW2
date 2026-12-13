import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../repositories/admin_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/form_dialog.dart';
import '../../widgets/common/notify.dart';
import '../../widgets/common/states.dart';
import 'admin_course_screen.dart';

class AdminCoursesScreen extends StatefulWidget {
  const AdminCoursesScreen({super.key});

  @override
  State<AdminCoursesScreen> createState() => _AdminCoursesScreenState();
}

class _AdminCoursesScreenState extends State<AdminCoursesScreen> {
  final _search = TextEditingController();
  String _query = '';
  int _version = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final repo = context.read<AdminRepository>();
    final code = TextEditingController();
    final name = TextEditingController();
    final desc = TextEditingController();
    final saved = await showFormDialog(
      context,
      title: 'New course',
      fields: [
        AppTextField(
            controller: code,
            label: 'Course code',
            icon: Icons.tag,
            validator: (v) => Validators.required(v, 'Code')),
        AppTextField(
            controller: name,
            label: 'Course name',
            icon: Icons.menu_book_outlined,
            validator: (v) => Validators.required(v, 'Name')),
        AppTextField(
            controller: desc, label: 'Description (optional)', maxLines: 3),
      ],
      onSubmit: () => repo.createCourse(
          code: code.text, name: name.text, description: desc.text),
    );
    if (saved && mounted) {
      Notify.success(context, 'Course created');
      setState(() => _version++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AdminRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Courses')),
      floatingActionButton: FloatingActionButton.extended(
          onPressed: _create,
          icon: const Icon(Icons.add),
          label: const Text('New course')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search code or name',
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
        Expanded(
          child: AsyncView<Paged<CampusCourse>>(
            key: ValueKey('$_query|$_version'),
            loader: () => repo.courses(search: _query),
            builder: (context, page, reload) {
              if (page.items.isEmpty) {
                return const EmptyState(
                    icon: Icons.menu_book_outlined,
                    title: 'No courses',
                    message:
                        'Create a course, then assign a lecturer and enrol students.');
              }
              return RefreshIndicator(
                onRefresh: reload,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                  itemCount: page.items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final c = page.items[i];
                    return AppCard(
                      onTap: () async {
                        await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => AdminCourseScreen(course: c)));
                        reload();
                      },
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.code,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                        fontWeight: FontWeight.w700)),
                            Text(c.name,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(
                                c.lecturerName == null
                                    ? 'No lecturer assigned'
                                    : 'Lecturer: ${c.lecturerName}',
                                style: TextStyle(
                                    color: c.lecturerName == null
                                        ? AppColors.warning
                                        : null)),
                            const SizedBox(height: 6),
                            Row(children: [
                              const Icon(Icons.groups_outlined, size: 16),
                              const SizedBox(width: 4),
                              Text(
                                  '${c.studentCount} students · ${c.assignmentCount} assignments'),
                              const Spacer(),
                            ]),
                          ]),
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
