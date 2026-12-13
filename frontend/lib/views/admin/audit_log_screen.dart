import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/core_exports.dart';
import '../../models/campus.dart';
import '../../repositories/admin_repository.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/async_view.dart';
import '../../widgets/common/states.dart';

class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key});

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  final _items = <AuditEntry>[];
  int _page = 1;
  int _total = 0;
  bool _loadingMore = false;
  int _version = 0;

  Future<Paged<AuditEntry>> _first() async {
    final p = await context.read<AdminRepository>().auditLogs();
    _items
      ..clear()
      ..addAll(p.items);
    _page = 1;
    _total = p.total;
    return p;
  }

  Future<void> _more() async {
    setState(() => _loadingMore = true);
    try {
      final p =
          await context.read<AdminRepository>().auditLogs(page: _page + 1);
      _items.addAll(p.items);
      _page += 1;
      _total = p.total;
    } catch (_) {
      // keep what we have; the user can try again
    }
    if (mounted) setState(() => _loadingMore = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Audit log')),
      body: AsyncView<Paged<AuditEntry>>(
        key: ValueKey(_version),
        loader: _first,
        builder: (context, _, reload) {
          if (_items.isEmpty) {
            return const EmptyState(
                icon: Icons.history,
                title: 'Nothing recorded yet',
                message:
                    'Administrative actions such as creating users or changing roles appear here.');
          }
          return RefreshIndicator(
            onRefresh: () async => setState(() => _version++),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              for (final e in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: AppCard(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history),
                      title: Text(e.action),
                      subtitle: Text(
                          '${e.actorName} · ${Fmt.dateTime(e.createdAt)}\n${e.details}'),
                      isThreeLine: e.details.isNotEmpty,
                    ),
                  ),
                ),
              if (_items.length < _total)
                Center(
                  child: _loadingMore
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: CircularProgressIndicator())
                      : TextButton(
                          onPressed: _more,
                          child:
                              Text('Load more (${_items.length} of $_total)')),
                ),
            ]),
          );
        },
      ),
    );
  }
}
