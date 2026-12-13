import 'package:flutter/material.dart';

import '../../core/errors/app_exception.dart';

/// Shows a modal form. (Callers do not dispose their controllers: the dialog is still animating out when this
/// returns, and disposing then would throw. They are plain Dart objects and are garbage-collected.)
/// [onSubmit] runs after the form validates; throw an [AppException] to show its
/// message inside the dialog (the dialog stays open). Returns true when saved.
Future<bool> showFormDialog(
  BuildContext context, {
  required String title,
  required List<Widget> fields,
  required Future<void> Function() onSubmit,
  String submitLabel = 'Save',
  GlobalKey<FormState>? formKey,
}) async {
  final key = formKey ?? GlobalKey<FormState>();
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      var busy = false;
      String? error;
      return StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(title),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Form(
                key: key,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(error!,
                          style: TextStyle(
                              color: Theme.of(ctx).colorScheme.error)),
                    ),
                  for (final f in fields)
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12), child: f),
                ]),
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
              onPressed: busy
                  ? null
                  : () async {
                      if (!key.currentState!.validate()) return;
                      setState(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await onSubmit();
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } on AppException catch (e) {
                        setState(() {
                          busy = false;
                          error = e.message;
                        });
                      } catch (_) {
                        setState(() {
                          busy = false;
                          error = 'Something went wrong. Please try again.';
                        });
                      }
                    },
              child: busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(submitLabel),
            ),
          ],
        ),
      );
    },
  );
  return saved ?? false;
}
