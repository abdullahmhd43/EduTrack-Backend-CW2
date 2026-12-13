import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../repositories/student_campus_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/form_dialog.dart';
import '../../widgets/common/notify.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/custom/offline_notice.dart';
import 'student_class_screen.dart';

class _ClassesData {
  final Cached<List<CampusCourse>> courses;
  final Cached<List<CampusAnnouncement>> news;
  const _ClassesData(this.courses, this.news);
}

/// Classes the student joined (read from the server, cached for offline viewing) + announcements.
class StudentClassesScreen extends StatefulWidget {
  const StudentClassesScreen({super.key});

  @override
  State<StudentClassesScreen> createState() => _StudentClassesScreenState();
}

class _StudentClassesScreenState extends State<StudentClassesScreen> {
  final _view = GlobalKey<AsyncViewState<_ClassesData>>();

  Future<_ClassesData> _load() async {
    final repo = context.read<StudentCampusRepository>();
    final courses = repo.courses(); // both requests run in parallel
    final news = repo.announcements();
    return _ClassesData(await courses, await news);
  }

  Future<void> _join() async {
    final repo = context.read<StudentCampusRepository>();
    final code = TextEditingController();
    CampusCourse? joined;
    final saved = await showFormDialog(
      context,
      title: 'Join a class',
      submitLabel: 'Join',
      fields: [
        AppTextField(
          controller: code,
          label: 'Join code',
          hint: 'e.g. K7M2QX',
          icon: Icons.key_outlined,
          maxLength: 6,
          validator: (v) => (v == null || v.trim().length != 6) ? 'The join code has 6 characters' : null,
        ),
      ],
      onSubmit: () async => joined = await repo.enroll(code.text),
    );
    if (saved && mounted) {
      Notify.success(context, 'Joined ${joined?.code ?? 'class'}');
      _view.currentState?.reload();
    }
  }

  Future<void> _leave(CampusCourse c) async {
    final repo = context.read<StudentCampusRepository>();
    final ok = await confirmDialog(context,
        title: 'Leave ${c.code}?', message: 'Your submissions for this class will no longer be visible to you. You can rejoin with the join code.', confirmLabel: 'Leave', destructive: true);
    if (!ok) return;
    try {
      await repo.leave(c.id);
      if (mounted) {
        Notify.success(context, 'You left ${c.code}');
        _view.currentState?.reload();
      }
    } on AppException catch (e) {
      if (mounted) Notify.error(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('My classes'), actions: [IconButton(tooltip: 'Join a class', icon: const Icon(Icons.add), onPressed: _join)]),
      body: AsyncView<_ClassesData>(
        key: _view,
        loader: _load,
        builder: (context, data, reload) {
          final courses = data.courses.data;
          final news = data.news.data;
          final cachedAt = data.courses.fromCache ? data.courses.savedAt : null;
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              if (data.courses.fromCache || data.news.fromCache) OfflineNotice(savedAt: cachedAt),
              if (courses.isEmpty)
                AppCard(
                  child: Column(children: [
                    const Icon(Icons.school_outlined, size: 40),
                    const SizedBox(height: 8),
                    Text('You have not joined any class yet', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text('Ask your lecturer for the 6-character join code.', textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton.icon(onPressed: _join, icon: const Icon(Icons.key_outlined), label: const Text('Join with code')),
                  ]),
                )
              else
                for (final c in courses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => StudentClassScreen(course: c)));
                        reload();
                      },
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(c.code, style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
                            Text(c.name, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                            if (c.lecturerName != null) Text('Lecturer: ${c.lecturerName}'),
                          ]),
                        ),
                        PopupMenuButton<String>(onSelected: (_) => _leave(c), itemBuilder: (_) => const [PopupMenuItem(value: 'leave', child: Text('Leave class'))]),
                      ]),
                    ),
                  ),
              if (news.isNotEmpty) ...[
                const SectionHeader('Announcements'),
                for (final a in news)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${a.courseCode} · ${a.title}', style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                        Text(Fmt.dateTime(a.createdAt), style: t.textTheme.bodySmall),
                        const SizedBox(height: 6),
                        Text(a.message),
                      ]),
                    ),
                  ),
              ],
            ]),
          );
        },
      ),
    );
  }
}
