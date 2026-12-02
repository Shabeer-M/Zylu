import 'package:flutter/material.dart';

import '../theme/breakpoints.dart';

/// Builds a child for the current window size class (FF-13).
class ResponsiveLayout extends StatelessWidget {
  const ResponsiveLayout({super.key, required this.builder});

  final Widget Function(BuildContext context, WindowSize size) builder;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) => builder(context, Breakpoints.of(constraints.maxWidth)));
}
