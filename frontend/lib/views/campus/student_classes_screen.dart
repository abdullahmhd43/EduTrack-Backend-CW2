import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../repositories/student_campus_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/custom/offline_notice.dart';
import 'student_class_screen.dart';

class _ClassesData {
  final Cached<List<CampusCourse>> courses;
  final Cached<List<CampusAnnouncement>> news;
  const _ClassesData(this.courses, this.news);
}

/// Courses the admin enrolled the student in (read from the server, cached for offline viewing) + announcements.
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

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('My classes')),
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
              if (data.courses.fromCache || data.news.fromCache)
                OfflineNotice(savedAt: cachedAt),
              if (courses.isEmpty)
                AppCard(
                  child: Column(children: [
                    const Icon(Icons.school_outlined, size: 40),
                    const SizedBox(height: 8),
                    Text('You are not enrolled in any course yet',
                        style: t.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text(
                        'An administrator enrols students in courses. Contact the academic office if one is missing.',
                        textAlign: TextAlign.center),
                  ]),
                )
              else
                for (final c in courses)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () async {
                        await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                                builder: (_) => StudentClassScreen(course: c)));
                        reload();
                      },
                      child: Row(children: [
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.code,
                                    style: t.textTheme.labelLarge?.copyWith(
                                        color: t.colorScheme.primary,
                                        fontWeight: FontWeight.w700)),
                                Text(c.name,
                                    style: t.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700)),
                                if (c.lecturerName != null)
                                  Text('Lecturer: ${c.lecturerName}'),
                              ]),
                        ),
                        const Icon(Icons.chevron_right),
                      ]),
                    ),
                  ),
              if (news.isNotEmpty) ...[
                const SectionHeader('Announcements'),
                for (final a in news)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${a.courseCode} · ${a.title}',
                                style: t.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            Text(Fmt.dateTime(a.createdAt),
                                style: t.textTheme.bodySmall),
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
