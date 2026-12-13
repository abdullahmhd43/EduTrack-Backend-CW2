import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../repositories/lecturer_repository.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/custom/stat_card.dart';

class LecturerDashboardScreen extends StatelessWidget {
  final VoidCallback onOpenCourses;
  const LecturerDashboardScreen({super.key, required this.onOpenCourses});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<LecturerRepository>();
    final name =
        context.select<AuthViewModel, String>((a) => a.user?.name ?? '');
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Lecturer dashboard')),
      body: AsyncView<Map<String, dynamic>>(
        loader: repo.dashboard,
        builder: (context, d, reload) {
          final recent = ((d['recentSubmissions'] as List?) ?? const [])
              .whereType<Map>()
              .toList();
          final news = ((d['announcements'] as List?) ?? const [])
              .whereType<Map>()
              .toList();
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Text('Hello, $name',
                  style: t.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.25,
                children: [
                  StatCard(
                      icon: Icons.menu_book,
                      label: 'Assigned courses',
                      value: '${d['courses'] ?? 0}',
                      color: AppColors.info,
                      onTap: onOpenCourses),
                  StatCard(
                      icon: Icons.groups,
                      label: 'Enrolled students',
                      value: '${d['students'] ?? 0}',
                      color: AppColors.success),
                  StatCard(
                      icon: Icons.assignment,
                      label: 'Active assignments',
                      value: '${d['activeAssignments'] ?? 0}',
                      color: AppColors.warning),
                  StatCard(
                      icon: Icons.rate_review,
                      label: 'Pending submissions',
                      value: '${d['pendingSubmissions'] ?? 0}',
                      color: AppColors.danger),
                ],
              ),
              const SectionHeader('Recent submissions'),
              if (recent.isEmpty)
                const AppCard(child: Text('No submissions yet.'))
              else
                for (final s in recent)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.upload_file_outlined),
                        title: Text('${s['student']}'),
                        subtitle: Text('${s['assignment']}'),
                        trailing: Text(
                            s['status'] == 'graded' ? 'Graded' : 'To grade',
                            style: TextStyle(
                                color: s['status'] == 'graded'
                                    ? AppColors.success
                                    : AppColors.warning,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
              const SectionHeader('Latest announcements'),
              if (news.isEmpty)
                const AppCard(
                    child: Text('You have not posted any announcements yet.'))
              else
                for (final a in news)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${a['title']}',
                                style: t.textTheme.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text('${a['message']}',
                                maxLines: 2, overflow: TextOverflow.ellipsis),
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
