import 'package:flutter/material.dart';

import '../../core/utils/date_utils.dart';

/// Shown above cached (offline) campus data so the student knows it may be out of date.
class OfflineNotice extends StatelessWidget {
  final DateTime? savedAt;
  const OfflineNotice({super.key, this.savedAt});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: s.secondaryContainer, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.cloud_off, size: 18, color: s.onSecondaryContainer),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            savedAt == null
                ? 'Offline: showing saved data.'
                : 'Offline: showing data saved ${Fmt.dateTime(savedAt!)}. Submitting work needs a connection.',
            style: TextStyle(color: s.onSecondaryContainer),
          ),
        ),
      ]),
    );
  }
}
