import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../common/notify.dart';

/// Shows a course join code; tapping copies it to the clipboard.
class JoinCodeChip extends StatelessWidget {
  final String code;
  const JoinCodeChip(this.code, {super.key});

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: const Icon(Icons.key_outlined, size: 16),
      label: Text(code, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 2)),
      tooltip: 'Copy join code',
      onPressed: () async {
        await Clipboard.setData(ClipboardData(text: code));
        if (context.mounted) Notify.info(context, 'Join code $code copied');
      },
    );
  }
}
