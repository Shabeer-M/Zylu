import 'package:flutter/material.dart';

import '../error/failure.dart';
import 'app_error_state.dart';

/// Shows a [Failure] with an optional retry (the app-wide convenience for [AppErrorState]).
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.failure, this.onRetry});

  final Failure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => AppErrorState(failure: failure, onRetry: onRetry);
}
