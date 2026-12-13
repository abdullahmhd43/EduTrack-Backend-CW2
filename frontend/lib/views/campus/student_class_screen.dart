import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../repositories/student_campus_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/form_dialog.dart';
import '../../widgets/common/notify.dart';
import '../../widgets/common/states.dart';
import '../../widgets/custom/offline_notice.dart';
import '../../widgets/custom/status_chip.dart';

/// Assignments of one class with the student's own submission status, marks and feedback.
class StudentClassScreen extends StatefulWidget {
  final CampusCourse course;
  const StudentClassScreen({super.key, required this.course});

  @override
  State<StudentClassScreen> createState() => _StudentClassScreenState();
}

class _StudentClassScreenState extends State<StudentClassScreen> {
  final _view = GlobalKey<AsyncViewState<Cached<List<CampusAssignment>>>>();

  Future<void> _submit(CampusAssignment a) async {
    final repo = context.read<StudentCampusRepository>();
    final text = TextEditingController(text: a.submission?.text ?? '');
    final saved = await showFormDialog(
      context,
      title: a.submission == null ? 'Submit work' : 'Update submission',
      submitLabel: 'Submit',
      fields: [
        Text(a.title, style: const TextStyle(fontWeight: FontWeight.w700)),
        AppTextField(
          controller: text,
          label: 'Your answer',
          maxLines: 8,
          maxLength: 5000,
          validator: (v) => Validators.required(v, 'Your answer'),
        ),
      ],
      onSubmit: () => repo.submit(a.id, text.text),
    );
    if (saved && mounted) {
      Notify.success(context, 'Submitted');
      _view.currentState?.reload();
    }
  }

  Widget _status(CampusAssignment a) {
    final s = a.submission;
    if (s == null)
      return a.overdue
          ? const StatusChip(
              label: 'Overdue',
              color: AppColors.danger,
              icon: Icons.warning_amber_rounded)
          : const StatusChip(
              label: 'Not submitted',
              color: Colors.blueGrey,
              icon: Icons.radio_button_unchecked);
    if (s.graded)
      return StatusChip(
          label: '${s.marks}/${a.maxMarks}',
          color: AppColors.success,
          icon: Icons.check_circle_outline);
    return const StatusChip(
        label: 'Submitted', color: AppColors.info, icon: Icons.upload_file);
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.read<StudentCampusRepository>();
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.course.code)),
      body: AsyncView<Cached<List<CampusAssignment>>>(
        key: _view,
        loader: () => repo.assignments(widget.course.id),
        builder: (context, result, reload) {
          final items = result.data;
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text(widget.course.name,
                  style: t.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              if (result.fromCache) OfflineNotice(savedAt: result.savedAt),
              if (items.isEmpty)
                const SizedBox(
                    height: 240,
                    child: EmptyState(
                        icon: Icons.assignment_outlined,
                        title: 'No assignments yet',
                        message:
                            'Your lecturer has not published any assignments.'))
              else
                for (final a in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Text(a.title,
                                      style: t.textTheme.titleMedium?.copyWith(
                                          fontWeight: FontWeight.w700))),
                              _status(a),
                            ]),
                            Text(
                                'Due ${Fmt.dateTime(a.dueDate)} · ${a.maxMarks} marks',
                                style: t.textTheme.bodySmall),
                            if (a.description.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(a.description)
                            ],
                            if (a.submission != null &&
                                a.submission!.feedback.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text('Feedback: ${a.submission!.feedback}',
                                  style: const TextStyle(
                                      fontStyle: FontStyle.italic)),
                            ],
                            if (a.submission == null ||
                                !a.submission!.graded) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: FilledButton.tonalIcon(
                                  style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 40)),
                                  onPressed: result.fromCache
                                      ? null
                                      : () => _submit(a),
                                  icon: const Icon(Icons.upload_file),
                                  label: Text(a.submission == null
                                      ? 'Submit'
                                      : 'Edit submission'),
                                ),
                              ),
                            ],
                          ]),
                    ),
                  ),
            ]),
          );
        },
      ),
    );
  }
}
