import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';

/// One shimmer clock shared by every [AppSkeleton] below it, so a screen full of placeholders
/// costs a single animation controller. With reduced motion the placeholders are static.
class AppShimmerScope extends StatefulWidget {
  const AppShimmerScope({super.key, required this.child});

  final Widget child;

  @override
  State<AppShimmerScope> createState() => _AppShimmerScopeState();
}

class _AppShimmerScopeState extends State<AppShimmerScope> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: AppAnimations.shimmerLoop);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppAnimations.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ShimmerClock(animation: _controller, child: widget.child);
}

class _ShimmerClock extends InheritedWidget {
  const _ShimmerClock({required this.animation, required super.child});

  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_ShimmerClock>()?.animation;

  @override
  bool updateShouldNotify(_ShimmerClock oldWidget) => animation != oldWidget.animation;
}

/// A placeholder block (text line, avatar, chip) that shimmers gently.
class AppSkeleton extends StatelessWidget {
  const AppSkeleton({super.key, this.width, this.height = 14, this.radius = AppRadius.sm, this.circle = false});

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final clock = _ShimmerClock.maybeOf(context);
    final box = clock == null
        ? _block(0.5)
        : AnimatedBuilder(animation: clock, builder: (context, _) => _block(clock.value));
    return ExcludeSemantics(child: box);
  }

  Widget _block(double t) => Container(
        width: circle ? height : width,
        height: height,
        decoration: BoxDecoration(
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(radius),
          gradient: LinearGradient(
            begin: Alignment(-1.5 + 3 * t, 0),
            end: Alignment(-0.5 + 3 * t, 0),
            colors: const [AppColors.divider, AppColors.surfaceHover, AppColors.divider],
          ),
        ),
      );
}
