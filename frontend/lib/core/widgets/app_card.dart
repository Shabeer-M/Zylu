import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadows.dart';
import '../theme/app_spacing.dart';

/// A white surface with a soft border and shadow. With [onTap] it becomes interactive: hover
/// lifts it, pressing scales it slightly, and keyboard focus draws a visible ring.
/// [indicatorColor] paints a clear status bar on the leading edge.
class AppCard extends StatefulWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.color = AppColors.surface,
    this.hoverColor,
    this.indicatorColor,
    this.borderRadius = AppRadius.lgAll,
    this.semanticLabel,
    this.flat = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color color;
  final Color? hoverColor;
  final Color? indicatorColor;
  final BorderRadius borderRadius;
  final String? semanticLabel;

  /// No shadow (cards that sit inside other surfaces).
  final bool flat;

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _interactive => widget.onTap != null;

  @override
  Widget build(BuildContext context) {
    final duration = AppAnimations.of(context, AppAnimations.fast);
    final raised = _interactive && _hovered;
    final decoration = BoxDecoration(
      color: raised ? (widget.hoverColor ?? widget.color) : widget.color,
      borderRadius: widget.borderRadius,
      border: Border.all(color: _focused ? AppColors.primary : (raised ? AppColors.borderStrong : AppColors.border), width: _focused ? 2 : 1),
      boxShadow: widget.flat ? AppShadows.none : (raised ? AppShadows.hover : AppShadows.card),
    );

    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (widget.indicatorColor != null) {
      content = Stack(children: [
        content,
        Positioned(left: 0, top: 0, bottom: 0, width: 4, child: ColoredBox(color: widget.indicatorColor!)),
      ]);
    }

    final surface = AnimatedContainer(
      duration: duration,
      curve: AppAnimations.standard,
      decoration: decoration,
      child: ClipRRect(
        borderRadius: widget.borderRadius - BorderRadius.circular(1),
        child: _interactive
            ? Material(
                type: MaterialType.transparency,
                child: InkWell(
                  onTap: widget.onTap,
                  hoverColor: Colors.transparent,
                  focusColor: Colors.transparent,
                  onHover: (value) => setState(() => _hovered = value),
                  onFocusChange: (value) => setState(() => _focused = value),
                  onHighlightChanged: (value) => setState(() => _pressed = value),
                  child: content,
                ),
              )
            : content,
      ),
    );

    final animated = _interactive
        ? AnimatedScale(scale: _pressed ? 0.985 : 1, duration: duration, curve: AppAnimations.standard, child: surface)
        : surface;

    return Semantics(container: true, label: widget.semanticLabel, child: animated);
  }
}
