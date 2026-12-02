import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'app_button.dart';
import 'app_dialog.dart';

/// A confirmation dialog. Returns true only when the user confirms. A [subject] (for example the
/// person being deleted) is shown in a quiet panel so there is no doubt what the action affects.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
  String cancelLabel = 'Cancel',
  Widget? subject,
}) async {
  final confirmed = await showAppDialog<bool>(
    context: context,
    builder: (context) => AppDialog(
      title: title,
      icon: destructive ? Icons.delete_outline_rounded : Icons.help_outline_rounded,
      iconColor: destructive ? AppColors.error : AppColors.primary,
      iconBackground: destructive ? AppColors.errorSoft : AppColors.primarySoft,
      content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (subject != null) ...[
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.md),
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: AppRadius.mdAll, border: Border.all(color: AppColors.border)),
            child: subject,
          ),
        ],
        Text(message, style: AppTypography.secondary),
      ]),
      actions: [
        AppButton(label: cancelLabel, variant: AppButtonVariant.secondary, onPressed: () => Navigator.of(context).pop(false)),
        AppButton(label: confirmLabel, variant: destructive ? AppButtonVariant.danger : AppButtonVariant.primary, onPressed: () => Navigator.of(context).pop(true)),
      ],
    ),
  );
  return confirmed ?? false;
}
