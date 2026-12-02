import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_shadows.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// Shows [builder] as a centred dialog with a soft fade + scale entrance. Escape closes it.
Future<T?> showAppDialog<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true}) => showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: 'Dismiss',
      barrierColor: AppColors.scrim,
      transitionDuration: AppAnimations.of(context, AppAnimations.base),
      pageBuilder: (context, _, _) => SafeArea(
        child: Center(
          child: CallbackShortcuts(
            bindings: {if (barrierDismissible) const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).maybePop()},
            child: Focus(autofocus: true, child: builder(context)),
          ),
        ),
      ),
      transitionBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(parent: animation, curve: AppAnimations.standard, reverseCurve: AppAnimations.exit);
        return FadeTransition(opacity: curved, child: ScaleTransition(scale: Tween<double>(begin: 0.96, end: 1).animate(curved), child: child));
      },
    );

/// The dialog surface: optional icon, title, body and actions, at a comfortable reading width.
class AppDialog extends StatelessWidget {
  const AppDialog({super.key, required this.title, required this.actions, this.icon, this.iconColor = AppColors.error, this.iconBackground = AppColors.errorSoft, this.content, this.maxWidth = 440});

  final String title;
  final Widget? content;
  final List<Widget> actions;
  final IconData? icon;
  final Color iconColor;
  final Color iconBackground;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: title,
            child: Material(
              color: AppColors.surface,
              borderRadius: AppRadius.xlAll,
              child: DecoratedBox(
                decoration: BoxDecoration(borderRadius: AppRadius.xlAll, boxShadow: AppShadows.overlay),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (icon != null) ...[
                        Container(width: 48, height: 48, decoration: BoxDecoration(color: iconBackground, shape: BoxShape.circle), child: Icon(icon, color: iconColor, size: 24)),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                      Text(title, style: AppTypography.sectionTitle),
                      if (content != null) ...[const SizedBox(height: AppSpacing.sm), content!],
                      const SizedBox(height: AppSpacing.xl),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final stacked = constraints.maxWidth < 360;
                          final children = stacked ? actions.reversed.toList() : actions;
                          // Wrap, so large text or long labels flow onto a second line instead of overflowing.
                          return stacked
                              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final a in children) Padding(padding: const EdgeInsets.only(top: AppSpacing.sm), child: a)])
                              : SizedBox(width: double.infinity, child: Wrap(alignment: WrapAlignment.end, spacing: AppSpacing.md, runSpacing: AppSpacing.sm, children: children));
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
