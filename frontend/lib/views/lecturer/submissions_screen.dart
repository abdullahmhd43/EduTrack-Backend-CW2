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
import '../../widgets/custom/status_chip.dart';

/// Submissions for one assignment, with grading and feedback.
class SubmissionsScreen extends StatefulWidget {
  final CampusAssignment assignment;
  const SubmissionsScreen({super.key, required this.assignment});

  @override
  State<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends State<SubmissionsScreen> {
  final _view = GlobalKey<AsyncViewState<List<CampusSubmission>>>();

  Future<void> _grade(CampusSubmission s) async {
    final repo = context.read<LecturerRepository>();
    final max = widget.assignment.maxMarks;
    final marks =
        TextEditingController(text: s.marks == null ? '' : '${s.marks}');
    final feedback = TextEditingController(text: s.feedback);
    final saved = await showFormDialog(
      context,
      title: 'Grade ${s.studentName}',
      submitLabel: 'Save grade',
      fields: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest
                  .withAlpha(100),
              borderRadius: BorderRadius.circular(12)),
          child: Text(s.text),
        ),
        AppTextField(
          controller: marks,
          label: 'Marks (out of $max)',
          icon: Icons.score,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: (v) {
            final n = num.tryParse((v ?? '').trim());
            if (n == null) return 'Enter the marks';
            return (n < 0 || n > max)
                ? 'Marks must be between 0 and $max'
                : null;
          },
        ),
        AppTextField(
            controller: feedback, label: 'Feedback (optional)', maxLines: 3),
      ],
      onSubmit: () => repo.grade(s.id,
          marks: num.parse(marks.text.trim()), feedback: feedback.text),
    );
    if (saved && mounted) {
      Notify.success(context, 'Grade saved');
      _view.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<LecturerRepository>();
    final a = widget.assignment;
    return Scaffold(
      appBar: AppBar(title: Text(a.title)),
      body: AsyncView<List<CampusSubmission>>(
        key: _view,
        loader: () => repo.submissions(a.id),
        builder: (context, items, reload) {
          if (items.isEmpty) {
            return const EmptyState(
                icon: Icons.inbox_outlined,
                title: 'No submissions yet',
                message: 'Student work will appear here once it is submitted.');
          }
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final s = items[i];
                return AppCard(
                  onTap: () => _grade(s),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text(s.studentName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700))),
                          s.graded
                              ? StatusChip(
                                  label: '${s.marks}/${a.maxMarks}',
                                  color: AppColors.success,
                                  icon: Icons.check_circle_outline)
                              : const StatusChip(
                                  label: 'To grade',
                                  color: AppColors.warning,
                                  icon: Icons.rate_review),
                        ]),
                        Text('${s.studentEmail} · ${Fmt.dateTime(s.updatedAt)}',
                            style: Theme.of(context).textTheme.bodySmall),
                        const SizedBox(height: 6),
                        Text(s.text,
                            maxLines: 3, overflow: TextOverflow.ellipsis),
                        if (s.feedback.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('Feedback: ${s.feedback}',
                              style:
                                  const TextStyle(fontStyle: FontStyle.italic))
                        ],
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
