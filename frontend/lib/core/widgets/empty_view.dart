import 'package:flutter/material.dart';

import 'app_empty_state.dart';

/// A generic empty state with a custom message and action (the app-wide convenience for
/// [AppEmptyState] when none of its preset kinds fit).
class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.message, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => AppEmptyState(kind: EmptyStateKind.noData, title: message, description: '', action: action);
}
