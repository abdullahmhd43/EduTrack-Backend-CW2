import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../repositories/admin_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/section_header.dart';
import '../../widgets/custom/stat_card.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AdminRepository>();
    return Scaffold(
      appBar: AppBar(title: const Text('Admin dashboard')),
      body: AsyncView<Map<String, dynamic>>(
        loader: repo.overview,
        builder: (context, d, reload) {
          final users = (d['users'] as Map?)?.cast<String, dynamic>() ??
              const <String, dynamic>{};
          final activity = ((d['recentActivity'] as List?) ?? const [])
              .whereType<Map>()
              .toList();
          return RefreshIndicator(
            onRefresh: reload,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.25,
                children: [
                  StatCard(
                      icon: Icons.school,
                      label: 'Students',
                      value: '${users['students'] ?? 0}',
                      color: AppColors.info),
                  StatCard(
                      icon: Icons.co_present,
                      label: 'Lecturers',
                      value: '${users['lecturers'] ?? 0}',
                      color: AppColors.success),
                  StatCard(
                      icon: Icons.menu_book,
                      label: 'Courses',
                      value: '${d['courses'] ?? 0}',
                      color: AppColors.warning),
                  StatCard(
                      icon: Icons.assignment,
                      label: 'Assignments',
                      value: '${d['assignments'] ?? 0}',
                      color: AppColors.danger),
                ],
              ),
              const SectionHeader('System overview'),
              AppCard(
                child: Column(children: [
                  _row('Total accounts', '${users['total'] ?? 0}'),
                  _row('Administrators', '${users['admins'] ?? 0}'),
                  _row('Deactivated accounts', '${users['inactive'] ?? 0}'),
                  _row('Enrolments', '${d['enrollments'] ?? 0}'),
                  _row('Submissions', '${d['submissions'] ?? 0}'),
                ]),
              ),
              const SectionHeader('Recent activity'),
              if (activity.isEmpty)
                const AppCard(
                    child: Text('No administrative activity recorded yet.'))
              else
                for (final a in activity)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 4),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.history),
                        title: Text('${a['action']}'),
                        subtitle: Text(
                            '${a['actorName']} · ${a['details'] ?? ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ),
            ]),
          );
        },
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700))
        ]),
      );
}
