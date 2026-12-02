import 'package:flutter/material.dart';

import '../../../../core/error/failure.dart';

/// Pagination states (FF-03, FF-12): loading more, a load-more error with retry, an explicit
/// "Load more" fallback, or the end of the list.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({super.key, required this.isLoading, required this.failure, required this.hasMore, required this.total, required this.onLoadMore});

  final bool isLoading;
  final Failure? failure;
  final bool hasMore;
  final int total;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (isLoading) {
      child = const SizedBox(height: 32, width: 32, child: CircularProgressIndicator(strokeWidth: 3));
    } else if (failure != null) {
      child = Column(children: [
        Text(failure!.message, textAlign: TextAlign.center),
        TextButton.icon(onPressed: onLoadMore, icon: const Icon(Icons.refresh), label: const Text('Retry')),
      ]);
    } else if (hasMore) {
      child = OutlinedButton(key: const Key('load-more'), onPressed: onLoadMore, child: const Text('Load more'));
    } else {
      child = Text('$total employee${total == 1 ? '' : 's'}', style: Theme.of(context).textTheme.bodySmall);
    }
    return Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Center(child: child));
  }
}
