import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/campus.dart';
import '../../repositories/student_campus_repository.dart';
import '../../views/campus/student_results_screen.dart';
import '../common/app_card.dart';
import 'progress_widgets.dart';

/// Dashboard card: the student's own average marks, completion and latest graded work.
/// Loads independently so a slow or failed request can never block or break the dashboard.
class AcademicResultsCard extends StatefulWidget {
  const AcademicResultsCard({super.key});

  @override
  State<AcademicResultsCard> createState() => _AcademicResultsCardState();
}

class _AcademicResultsCardState extends State<AcademicResultsCard> {
  late Future<Cached<StudentProgress>> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<StudentCampusRepository>().progress();
  }

  void _open() => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const StudentResultsScreen()));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return FutureBuilder<Cached<StudentProgress>>(
      future: _future,
      builder: (context, snap) {
        Widget body;
        if (snap.connectionState != ConnectionState.done) {
          body = const Padding(
              padding: EdgeInsets.all(8),
              child: Center(
                  child: SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))));
        } else if (snap.hasError || snap.data == null) {
          body = const Text(
              'Results are unavailable right now. Tap to try again.');
        } else {
          final o = snap.data!.data.overall;
          final graded = o.items.where((i) => i.graded).toList();
          body = o.totalAssignments == 0
              ? const Text(
                  'No assignments yet. Marks appear here once a lecturer sets and grades work for your courses.')
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ProgressStats(o),
                  if (graded.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    for (final i in graded.reversed.take(3))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(
                            '${i.courseCode} · ${i.title}: ${i.marks}/${i.maxMarks}',
                            style: t.textTheme.bodyMedium),
                      ),
                  ],
                  if (snap.data!.fromCache)
                    Text('Showing saved results (offline).',
                        style: t.textTheme.bodySmall),
                ]);
        }
        return AppCard(
          onTap: snap.hasError
              ? () => setState(() =>
                  _future = context.read<StudentCampusRepository>().progress())
              : _open,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text('Academic results',
                      style: t.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700))),
              const Icon(Icons.chevron_right),
            ]),
            const SizedBox(height: 8),
            body,
          ]),
        );
      },
    );
  }
}
