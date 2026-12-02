import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

enum AppButtonVariant { primary, secondary, ghost, danger, dangerSoft }

/// The application's only button. One widget, four variants, with hover, pressed, keyboard-focus,
/// disabled and loading states styled consistently.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = AppButtonVariant.primary,
    this.isLoading = false,
    this.expand = false,
    this.compact = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final AppButtonVariant variant;

  /// Shows a spinner and ignores presses while keeping the enabled look.
  final bool isLoading;

  /// Fills the available width (mobile forms and dialogs).
  final bool expand;
  final bool compact;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final style = _style();
    final callback = isLoading ? () {} : onPressed;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedSwitcher(
          duration: AppAnimations.of(context, AppAnimations.fast),
          transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: SizeTransition(sizeFactor: animation, axis: Axis.horizontal, child: child)),
          child: isLoading
              ? const Padding(padding: EdgeInsets.only(right: AppSpacing.sm), child: SizedBox(key: ValueKey('loading'), width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textOnPrimary)))
              : icon != null
                  ? Padding(padding: const EdgeInsets.only(right: AppSpacing.sm), child: Icon(icon, size: 18, key: const ValueKey('icon')))
                  : const SizedBox.shrink(key: ValueKey('none')),
        ),
        Flexible(child: Text(label, overflow: TextOverflow.ellipsis, maxLines: 1)),
      ],
    );

    final Widget button = switch (variant) {
      AppButtonVariant.primary || AppButtonVariant.danger => FilledButton(onPressed: callback, style: style, child: content),
      AppButtonVariant.secondary => OutlinedButton(onPressed: callback, style: style, child: content),
      AppButtonVariant.ghost => TextButton(onPressed: callback, style: style, child: content),
      AppButtonVariant.dangerSoft => FilledButton(onPressed: callback, style: style, child: content),
    };

    return Semantics(
      container: true,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      button: true,
      enabled: callback != null,
      child: expand ? SizedBox(width: double.infinity, child: button) : button,
    );
  }

  ButtonStyle _style() {
    final (base, hover, pressed) = switch (variant) {
      AppButtonVariant.primary => (AppColors.primary, AppColors.primaryHover, AppColors.primaryPressed),
      AppButtonVariant.danger => (AppColors.error, AppColors.errorText, AppColors.errorText),
      AppButtonVariant.secondary => (AppColors.surface, AppColors.surfaceMuted, AppColors.surfaceHover),
      AppButtonVariant.ghost => (Colors.transparent, AppColors.surfaceHover, AppColors.divider),
      AppButtonVariant.dangerSoft => (AppColors.errorSoft, AppColors.errorBorder, AppColors.errorBorder),
    };
    final filled = variant == AppButtonVariant.primary || variant == AppButtonVariant.danger;
    final foreground = filled
        ? AppColors.textOnPrimary
        : switch (variant) {
            AppButtonVariant.ghost => AppColors.textSecondary,
            AppButtonVariant.dangerSoft => AppColors.errorText,
            _ => AppColors.textPrimary,
          };

    return ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(0, compact ? 36 : AppSpacing.controlHeight)),
      padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: compact ? AppSpacing.md : AppSpacing.lg + 2, vertical: compact ? AppSpacing.sm : AppSpacing.md)),
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: AppRadius.mdAll)),
      textStyle: WidgetStatePropertyAll(AppTypography.button),
      elevation: const WidgetStatePropertyAll(0),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      backgroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled) && !isLoading) return filled || variant == AppButtonVariant.dangerSoft ? AppColors.borderStrong.withValues(alpha: 0.5) : AppColors.surfaceMuted;
        if (states.contains(WidgetState.pressed)) return pressed;
        if (states.contains(WidgetState.hovered)) return hover;
        return base;
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) => states.contains(WidgetState.disabled) && !isLoading ? AppColors.textTertiary : foreground),
      side: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.focused)) return const BorderSide(color: AppColors.primary, width: 2);
        if (variant == AppButtonVariant.secondary) return BorderSide(color: states.contains(WidgetState.hovered) ? AppColors.borderStrong : AppColors.border);
        return BorderSide.none;
      }),
      animationDuration: AppAnimations.fast,
    );
  }
}
