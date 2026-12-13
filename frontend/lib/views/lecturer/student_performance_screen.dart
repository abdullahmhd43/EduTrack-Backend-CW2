import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/campus.dart';
import '../../repositories/lecturer_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/custom/progress_widgets.dart';

/// A lecturer's view of ONE student in ONE of their courses: submission status, marks, feedback, average.
class StudentPerformanceScreen extends StatelessWidget {
  final CampusCourse course;
  final RosterEntry student;
  const StudentPerformanceScreen(
      {super.key, required this.course, required this.student});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<LecturerRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(student.name)),
      body: AsyncView<StudentPerformance>(
        loader: () => repo.studentPerformance(course.id, student.id),
        builder: (context, p, reload) => RefreshIndicator(
          onRefresh: reload,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            AppCard(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${p.courseCode} · ${p.courseName}',
                        style: Theme.of(context).textTheme.labelLarge),
                    Text(p.student.email),
                    if (p.student.studentId.isNotEmpty)
                      Text('Student ID: ${p.student.studentId}'),
                    if (p.student.program.isNotEmpty) Text(p.student.program),
                    const SizedBox(height: 12),
                    ProgressStats(p.summary),
                  ]),
            ),
            const SectionHeader('Assignments'),
            if (p.summary.items.isEmpty)
              const AppCard(child: Text('No assignments in this course yet.')),
            for (final i in p.summary.items)
              Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ProgressItemTile(i)),
          ]),
        ),
      ),
    );
  }
}
