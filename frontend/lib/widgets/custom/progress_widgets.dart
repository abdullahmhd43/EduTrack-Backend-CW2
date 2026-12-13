import 'package:flutter/material.dart';

import '../../core/utils/date_utils.dart';
import '../../models/campus.dart';
import '../common/app_card.dart';
import 'status_chip.dart';

String percentText(double? v) => v == null ? '–' : '${v.toStringAsFixed(1)}%';

/// Three headline numbers: completion, average marks (%), graded count.
class ProgressStats extends StatelessWidget {
  final ProgressSummary summary;
  const ProgressStats(this.summary, {super.key});

  Widget _cell(BuildContext context, String value, String label) {
    final t = Theme.of(context);
    return Expanded(
      child: Column(children: [
        Text(value,
            style: t.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800, color: t.colorScheme.primary)),
        const SizedBox(height: 2),
        Text(label, style: t.textTheme.bodySmall, textAlign: TextAlign.center),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Row(children: [
        _cell(context, '${summary.completionPercent}%', 'Completion'),
        _cell(context, percentText(summary.averagePercent), 'Average marks'),
        _cell(
            context, '${summary.graded}/${summary.totalAssignments}', 'Graded'),
      ]),
      const SizedBox(height: 12),
      ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: LinearProgressIndicator(
            value: summary.completionPercent / 100, minHeight: 8),
      ),
    ]);
  }
}

/// One assignment row: status, marks / max, feedback.
class ProgressItemTile extends StatelessWidget {
  final ProgressItem item;
  const ProgressItemTile(this.item, {super.key});

  StatusChip _chip() {
    switch (item.status) {
      case 'graded':
        return const StatusChip(
            label: 'Graded',
            color: Colors.green,
            icon: Icons.check_circle_outline);
      case 'submitted':
        return const StatusChip(
            label: 'Submitted',
            color: Colors.blue,
            icon: Icons.upload_file_outlined);
      default:
        final late =
            item.dueDate != null && item.dueDate!.isBefore(DateTime.now());
        return StatusChip(
            label: late ? 'Missing' : 'Not submitted',
            color: late ? Colors.red : Colors.blueGrey,
            icon: Icons.radio_button_unchecked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
                [if (item.courseCode.isNotEmpty) item.courseCode, item.title]
                    .join(' · '),
                style: t.textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
          ),
          _chip(),
        ]),
        const SizedBox(height: 4),
        if (item.dueDate != null)
          Text('Due ${Fmt.pretty(item.dueDate!)}',
              style: t.textTheme.bodySmall),
        if (item.graded) ...[
          const SizedBox(height: 6),
          Text(
              '${item.marks} / ${item.maxMarks}  (${percentText(item.percent)})',
              style: t.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700)),
          if (item.feedback.isNotEmpty) Text('Feedback: ${item.feedback}'),
        ],
      ]),
    );
  }
}
