import 'package:flutter/widgets.dart';

/// Motion tokens. Every animation in the app takes its duration and curve from here and honours
/// the platform's "reduce motion" setting.
abstract final class AppAnimations {
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration base = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 360);
  static const Duration entrance = Duration(milliseconds: 480);
  static const Duration page = Duration(milliseconds: 280);
  static const Duration stagger = Duration(milliseconds: 45);

  /// Looping effects and transient messages.
  static const Duration shimmerLoop = Duration(milliseconds: 1400);
  static const Duration floatLoop = Duration(milliseconds: 3600);
  static const Duration snackbar = Duration(seconds: 4);

  /// Items beyond this index in one batch appear together, so long lists never feel slow.
  static const int maxStaggered = 8;

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuart;
  static const Curve exit = Curves.easeInCubic;

  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [duration], or zero when the user asked for reduced motion.
  static Duration of(BuildContext context, Duration duration) => reduced(context) ? Duration.zero : duration;
}
