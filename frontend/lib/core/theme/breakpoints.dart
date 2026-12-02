/// FF-13: compact < 600 dp, medium 600–1023 dp, expanded ≥ 1024 dp.
enum WindowSize { compact, medium, expanded }

abstract final class Breakpoints {
  static const double medium = 600;
  static const double expanded = 1024;

  static WindowSize of(double width) => width >= expanded
      ? WindowSize.expanded
      : width >= medium
          ? WindowSize.medium
          : WindowSize.compact;
}
