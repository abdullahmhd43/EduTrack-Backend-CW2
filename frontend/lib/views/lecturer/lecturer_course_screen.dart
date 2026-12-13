import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../repositories/lecturer_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/confirm_dialog.dart';
import '../../widgets/common/form_dialog.dart';
import '../../widgets/common/notify.dart';
import '../../widgets/common/pickers.dart';
import '../../widgets/common/states.dart';
import 'student_performance_screen.dart';
import '../../widgets/custom/status_chip.dart';
import 'submissions_screen.dart';

/// One course: Assignments | Students | Announcements.
class LecturerCourseScreen extends StatelessWidget {
  final CampusCourse course;
  const LecturerCourseScreen({super.key, required this.course});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(course.code),
          bottom: const TabBar(tabs: [
            Tab(text: 'Assignments'),
            Tab(text: 'Students'),
            Tab(text: 'Announcements')
          ]),
        ),
        body: TabBarView(children: [
          _AssignmentsTab(course: course),
          _StudentsTab(course: course),
          _AnnouncementsTab(course: course),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------- assignments
class _AssignmentsTab extends StatefulWidget {
  final CampusCourse course;
  const _AssignmentsTab({required this.course});

  @override
  State<_AssignmentsTab> createState() => _AssignmentsTabState();
}

class _AssignmentsTabState extends State<_AssignmentsTab>
    with AutomaticKeepAliveClientMixin {
  final _view = GlobalKey<AsyncViewState<List<CampusAssignment>>>();

  @override
  bool get wantKeepAlive => true;

  Future<void> _form([CampusAssignment? existing]) async {
    final repo = context.read<LecturerRepository>();
    final title = TextEditingController(text: existing?.title ?? '');
    final desc = TextEditingController(text: existing?.description ?? '');
    final marks = TextEditingController(text: '${existing?.maxMarks ?? 100}');
    DateTime? due = existing?.dueDate;
    final saved = await showFormDialog(
      context,
      title: existing == null ? 'New assignment' : 'Edit assignment',
      fields: [
        AppTextField(
            controller: title,
            label: 'Title',
            icon: Icons.assignment_outlined,
            validator: (v) => Validators.required(v, 'Title')),
        AppTextField(controller: desc, label: 'Description', maxLines: 3),
        DateField(
          label: 'Due date',
          value: due,
          onChanged: (d) => due = d,
          validator: (d) => d == null ? 'Due date is required' : null,
          firstDate: DateTime.now().subtract(const Duration(days: 365)),
          lastDate: DateTime.now().add(const Duration(days: 365 * 3)),
        ),
        AppTextField(
          controller: marks,
          label: 'Maximum marks',
          icon: Icons.score,
          keyboardType: TextInputType.number,
          validator: (v) {
            final n = int.tryParse((v ?? '').trim());
            return (n == null || n < 1 || n > 1000)
                ? 'Enter a whole number from 1 to 1000'
                : null;
          },
        ),
      ],
      onSubmit: () {
        final d = due!;
        final deadline = DateTime(
            d.year, d.month, d.day, 23, 59); // due at the end of the chosen day
        final max = int.parse(marks.text.trim());
        return existing == null
            ? repo.createAssignment(widget.course.id,
                title: title.text,
                description: desc.text,
                due: deadline,
                maxMarks: max)
            : repo.updateAssignment(existing.id,
                title: title.text,
                description: desc.text,
                due: deadline,
                maxMarks: max);
      },
    );
    if (saved && mounted) {
      Notify.success(context,
          existing == null ? 'Assignment created' : 'Assignment updated');
      _view.currentState?.reload();
    }
  }

  Future<void> _delete(CampusAssignment a) async {
    final repo = context.read<LecturerRepository>();
    final ok = await confirmDialog(context,
        title: 'Delete assignment?',
        message:
            'This also deletes ${a.submissionCount} submission(s) for "${a.title}".',
        confirmLabel: 'Delete',
        destructive: true);
    if (!ok) return;
    try {
      await repo.deleteAssignment(a.id);
      if (mounted) {
        Notify.success(context, 'Assignment deleted');
        _view.currentState?.reload();
      }
    } on AppException catch (e) {
      if (mounted) Notify.error(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final repo = context.read<LecturerRepository>();
    return AsyncView<List<CampusAssignment>>(
      key: _view,
      loader: () => repo.assignments(widget.course.id),
      builder: (context, items, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          FilledButton.icon(
              onPressed: _form,
              icon: const Icon(Icons.add),
              label: const Text('New assignment')),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Padding(
                padding: EdgeInsets.only(top: 40),
                child: EmptyState(
                    icon: Icons.assignment_outlined,
                    title: 'No assignments',
                    message:
                        'Create an assignment to share it with the enrolled students.'))
          else
            for (final a in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => SubmissionsScreen(assignment: a)));
                    reload();
                  },
                  child: Row(children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.title,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(
                                'Due ${Fmt.dateTime(a.dueDate)} · ${a.maxMarks} marks'),
                            const SizedBox(height: 6),
                            Wrap(spacing: 6, runSpacing: 4, children: [
                              StatusChip(
                                  label: '${a.submissionCount} submitted',
                                  color: AppColors.info,
                                  icon: Icons.upload_file),
                              if (a.pendingCount > 0)
                                StatusChip(
                                    label: '${a.pendingCount} to grade',
                                    color: AppColors.warning,
                                    icon: Icons.rate_review),
                              if (a.overdue)
                                const StatusChip(
                                    label: 'Closed',
                                    color: Colors.blueGrey,
                                    icon: Icons.lock_clock),
                            ]),
                          ]),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) => v == 'edit' ? _form(a) : _delete(a),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ]),
                ),
              ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------- students
class _StudentsTab extends StatelessWidget {
  final CampusCourse course;
  const _StudentsTab({required this.course});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<LecturerRepository>();
    return AsyncView<(List<RosterEntry>, int)>(
      loader: () => repo.students(course.id),
      builder: (context, data, reload) {
        final (students, total) = data;
        if (students.isEmpty) {
          return EmptyState(
            icon: Icons.groups_outlined,
            title: 'No students enrolled',
            message: 'An administrator enrols students in this course.',
          );
        }
        return RefreshIndicator(
          onRefresh: reload,
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: students.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final s = students[i];
              return AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                          builder: (_) => StudentPerformanceScreen(
                              course: course, student: s))),
                  leading: CircleAvatar(
                      child:
                          Text(s.name.isEmpty ? '?' : s.name[0].toUpperCase())),
                  title: Text(s.name),
                  subtitle: Text([
                    s.email,
                    if (s.studentId.isNotEmpty) 'ID ${s.studentId}'
                  ].join(' · ')),
                  trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${s.submitted}/$total submitted',
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                        Text(
                            '${s.graded} graded · avg ${s.averagePercent == null ? '–' : '${s.averagePercent!.toStringAsFixed(1)}%'}',
                            style: Theme.of(context).textTheme.bodySmall),
                      ]),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------------------- announcements
class _AnnouncementsTab extends StatefulWidget {
  final CampusCourse course;
  const _AnnouncementsTab({required this.course});

  @override
  State<_AnnouncementsTab> createState() => _AnnouncementsTabState();
}

class _AnnouncementsTabState extends State<_AnnouncementsTab>
    with AutomaticKeepAliveClientMixin {
  final _view = GlobalKey<AsyncViewState<List<CampusAnnouncement>>>();

  @override
  bool get wantKeepAlive => true;

  Future<void> _form([CampusAnnouncement? existing]) async {
    final repo = context.read<LecturerRepository>();
    final title = TextEditingController(text: existing?.title ?? '');
    final message = TextEditingController(text: existing?.message ?? '');
    final saved = await showFormDialog(
      context,
      title: existing == null ? 'New announcement' : 'Edit announcement',
      fields: [
        AppTextField(
            controller: title,
            label: 'Title',
            icon: Icons.campaign_outlined,
            validator: (v) => Validators.required(v, 'Title')),
        AppTextField(
            controller: message,
            label: 'Message',
            maxLines: 4,
            validator: (v) => Validators.required(v, 'Message')),
      ],
      onSubmit: () => existing == null
          ? repo.createAnnouncement(widget.course.id,
              title: title.text, message: message.text)
          : repo.updateAnnouncement(existing.id,
              title: title.text, message: message.text),
    );
    if (saved && mounted) {
      Notify.success(context,
          existing == null ? 'Announcement posted' : 'Announcement updated');
      _view.currentState?.reload();
    }
  }

  Future<void> _delete(CampusAnnouncement a) async {
    final repo = context.read<LecturerRepository>();
    final ok = await confirmDialog(context,
        title: 'Delete announcement?',
        message: '"${a.title}" will disappear for all students.',
        confirmLabel: 'Delete',
        destructive: true);
    if (!ok) return;
    try {
      await repo.deleteAnnouncement(a.id);
      if (mounted) {
        Notify.success(context, 'Announcement deleted');
        _view.currentState?.reload();
      }
    } on AppException catch (e) {
      if (mounted) Notify.error(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final repo = context.read<LecturerRepository>();
    return AsyncView<List<CampusAnnouncement>>(
      key: _view,
      loader: () => repo.announcements(widget.course.id),
      builder: (context, items, reload) => RefreshIndicator(
        onRefresh: reload,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          FilledButton.icon(
              onPressed: _form,
              icon: const Icon(Icons.add),
              label: const Text('New announcement')),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Padding(
                padding: EdgeInsets.only(top: 40),
                child: EmptyState(
                    icon: Icons.campaign_outlined,
                    title: 'No announcements',
                    message:
                        'Post an announcement to notify the enrolled students.'))
          else
            for (final a in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                            fontWeight: FontWeight.w700)),
                                Text(Fmt.dateTime(a.createdAt),
                                    style:
                                        Theme.of(context).textTheme.bodySmall),
                                const SizedBox(height: 6),
                                Text(a.message),
                              ]),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (v) =>
                              v == 'edit' ? _form(a) : _delete(a),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                                value: 'delete', child: Text('Delete')),
                          ],
                        ),
                      ]),
                ),
              ),
        ]),
      ),
    );
  }
}
