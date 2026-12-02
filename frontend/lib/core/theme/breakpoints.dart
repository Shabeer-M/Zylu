import 'package:flutter/widgets.dart';

/// Window size classes (FF-13): compact < 600 dp, medium 600–1023 dp, expanded ≥ 1024 dp.
enum WindowSize {
  compact,
  medium,
  expanded;

  bool get isCompact => this == WindowSize.compact;
  bool get isMedium => this == WindowSize.medium;
  bool get isExpanded => this == WindowSize.expanded;
}

abstract final class Breakpoints {
  static const double medium = 600;
  static const double expanded = 1024;

  static WindowSize of(double width) => width >= expanded
      ? WindowSize.expanded
      : width >= medium
          ? WindowSize.medium
          : WindowSize.compact;

  static WindowSize ofContext(BuildContext context) => of(MediaQuery.sizeOf(context).width);
}

/// How the employee directory lays out its rows, decided from the width actually available to
/// the content (the sidebar takes space away from the window on large screens).
enum ContentLayout {
  list,
  grid,
  table;

  static const double gridFrom = 600;
  static const double tableFrom = 860;

  static ContentLayout of(double contentWidth) => contentWidth >= tableFrom
      ? ContentLayout.table
      : contentWidth >= gridFrom
          ? ContentLayout.grid
          : ContentLayout.list;
}
