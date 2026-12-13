import 'package:flutter/material.dart';

import '../../core/errors/app_exception.dart';
import 'states.dart';

String describeFailure(Object? e) =>
    e is AppException ? e.message : 'Something went wrong. Please try again.';

/// Loads data once, shows loading / error (with retry) / content. Call `reload()` through a GlobalKey
/// (or the callback given to the builder) after changing data.
class AsyncView<T> extends StatefulWidget {
  final Future<T> Function() loader;
  final Widget Function(
      BuildContext context, T data, Future<void> Function() reload) builder;
  const AsyncView({super.key, required this.loader, required this.builder});

  @override
  State<AsyncView<T>> createState() => AsyncViewState<T>();
}

class AsyncViewState<T> extends State<AsyncView<T>> {
  late Future<T> _future = widget.loader();

  Future<void> reload() async {
    final f = widget.loader();
    setState(() => _future = f);
    try {
      await f;
    } catch (_) {
      // the error is shown by the FutureBuilder below
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done)
          return const LoadingView();
        if (snap.hasError)
          return ErrorState(
              message: describeFailure(snap.error), onRetry: reload);
        return widget.builder(context, snap.data as T, reload);
      },
    );
  }
}
