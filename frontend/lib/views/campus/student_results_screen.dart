import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/campus.dart';
import '../../repositories/student_campus_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/custom/offline_notice.dart';
import '../../widgets/custom/progress_widgets.dart';

/// The student's own academic results: overall, per course and every assignment mark with feedback.
class StudentResultsScreen extends StatelessWidget {
  const StudentResultsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<StudentCampusRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('My results')),
      body: AsyncView<Cached<StudentProgress>>(
        loader: repo.progress,
        builder: (context, res, reload) {
          final p = res.data;
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              if (res.fromCache) OfflineNotice(savedAt: res.savedAt),
              AppCard(child: ProgressStats(p.overall)),
              if (p.courses.isNotEmpty) const SectionHeader('By course'),
              for (final c in p.courses)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${c.code} · ${c.name}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          ProgressStats(c.summary),
                        ]),
                  ),
                ),
              const SectionHeader('All assignments'),
              if (p.overall.items.isEmpty)
                const AppCard(
                    child: Text(
                        'No assignments yet. They appear once you are enrolled in a course.')),
              for (final i in p.overall.items)
                Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ProgressItemTile(i)),
            ]),
          );
        },
      ),
    );
  }
}
