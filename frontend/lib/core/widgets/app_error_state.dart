import 'package:flutter/material.dart';

import '../error/failure.dart';
import 'app_empty_state.dart';

/// An error shown with the same care as an empty state. Connection problems get the "offline"
/// treatment; everything else shows the failure's own message.
class AppErrorState extends StatelessWidget {
  const AppErrorState({super.key, required this.failure, this.onRetry, this.compact = false});

  final Failure failure;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final offline = failure is NetworkFailure;
    return AppEmptyState(
      kind: offline ? EmptyStateKind.offline : EmptyStateKind.error,
      title: offline ? null : _titleFor(failure),
      description: failure.message,
      actionLabel: onRetry == null ? null : 'Retry',
      actionIcon: Icons.refresh_rounded,
      onAction: onRetry,
      compact: compact,
    );
  }

  String? _titleFor(Failure failure) => switch (failure) {
        NotFoundFailure() => 'Not found',
        UnauthorizedFailure() => 'Session expired',
        RateLimitedFailure() => 'Too many attempts',
        _ => null,
      };
}
