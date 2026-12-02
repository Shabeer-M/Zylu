import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/breakpoints.dart';

/// Centres [child] with a maximum width and responsive side padding, so content is never
/// stretched across a wide monitor.
class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({super.key, required this.child, this.maxWidth = AppSpacing.pageMaxWidth, this.padding, this.verticalPadding = true});

  final Widget child;
  final double maxWidth;

  /// Overrides the default page padding.
  final EdgeInsetsGeometry? padding;
  final bool verticalPadding;

  /// The horizontal inset that centres a [maxWidth] column inside [availableWidth] (for slivers,
  /// which cannot be centred with a box widget).
  static double horizontalInset(double availableWidth, {double maxWidth = AppSpacing.pageMaxWidth}) {
    final gutter = AppSpacing.pageGutter(Breakpoints.of(availableWidth));
    return math.max(gutter, (availableWidth - maxWidth) / 2 + gutter);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final size = Breakpoints.of(constraints.maxWidth);
          final resolved = padding ?? (verticalPadding ? AppSpacing.pagePadding(size) : EdgeInsets.symmetric(horizontal: AppSpacing.pageGutter(size)));
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth + resolved.horizontal), child: Padding(padding: resolved, child: child)),
          );
        },
      );
}
