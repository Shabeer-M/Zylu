import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../domain/entities/department_detail.dart';

/// What the administrator can do from the details dialog.
enum DepartmentDetailsAction { edit, delete }

/// Read-only details of one department, with the actions that apply to it.
Future<DepartmentDetailsAction?> showDepartmentDetails(BuildContext context, DepartmentDetail department) => showAppDialog<DepartmentDetailsAction>(
      context: context,
      builder: (context) => AppDialog(
        title: department.name,
        icon: Icons.apartment_rounded,
        iconColor: AppColors.primary,
        iconBackground: AppColors.primarySoft,
        maxWidth: 480,
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Description', style: AppTypography.label),
          const SizedBox(height: AppSpacing.xs),
          Text(
            (department.description == null || department.description!.trim().isEmpty) ? 'No description yet.' : department.description!,
            key: const Key('department-details-description'),
            style: AppTypography.secondary,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Employees', style: AppTypography.label),
          const SizedBox(height: AppSpacing.xs),
          Text(
            department.employeesCount == 0 ? 'No employees are assigned.' : '${department.employeesCount} employee${department.employeesCount == 1 ? '' : 's'} assigned.',
            key: const Key('department-details-count'),
            style: AppTypography.secondary,
          ),
        ]),
        actions: [
          AppButton(label: 'Close', variant: AppButtonVariant.secondary, onPressed: () => Navigator.of(context).pop()),
          AppButton(key: const Key('details-delete'), label: 'Delete', icon: Icons.delete_outline_rounded, variant: AppButtonVariant.dangerSoft, onPressed: () => Navigator.of(context).pop(DepartmentDetailsAction.delete)),
          AppButton(key: const Key('details-edit'), label: 'Edit', icon: Icons.edit_outlined, onPressed: () => Navigator.of(context).pop(DepartmentDetailsAction.edit)),
        ],
      ),
    );
