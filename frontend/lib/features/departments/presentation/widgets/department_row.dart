import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_status_chip.dart';
import '../../domain/entities/department_detail.dart';

/// One department. A single widget for every width: wide rows put the count and actions on the
/// right, narrow rows stack them below, so phones and desktops share one implementation.
class DepartmentRow extends StatelessWidget {
  const DepartmentRow({super.key, required this.department, required this.onOpen, required this.onEdit, required this.onDelete, this.isDeleting = false});

  final DepartmentDetail department;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool isDeleting;

  @override
  Widget build(BuildContext context) {
    final count = department.employeesCount;
    final countLabel = '$count employee${count == 1 ? '' : 's'}';
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(department.name, style: AppTypography.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
      if (department.description != null && department.description!.trim().isNotEmpty)
        Padding(padding: const EdgeInsets.only(top: AppSpacing.xs), child: Text(department.description!, style: AppTypography.secondary, maxLines: 2, overflow: TextOverflow.ellipsis)),
    ]);
    final chip = AppStatusChip(
      key: Key('department-count-${department.id}'),
      label: countLabel,
      icon: Icons.groups_rounded,
      tone: count > 0 ? AppChipTone.primary : AppChipTone.neutral,
    );
    final actions = Row(mainAxisSize: MainAxisSize.min, children: [
      IconButton(key: Key('edit-department-${department.id}'), tooltip: 'Edit ${department.name}', icon: const Icon(Icons.edit_outlined, size: 20), onPressed: isDeleting ? null : onEdit),
      IconButton(
        key: Key('delete-department-${department.id}'),
        tooltip: 'Delete ${department.name}',
        icon: isDeleting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.delete_outline_rounded, size: 20, color: AppColors.errorText),
        onPressed: isDeleting ? null : onDelete,
      ),
    ]);

    return Semantics(
      container: true,
      label: '${department.name}, $countLabel',
      child: InkWell(
        key: Key('department-${department.id}'),
        onTap: onOpen,
        hoverColor: AppColors.surfaceHover,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: LayoutBuilder(
            builder: (context, constraints) => constraints.maxWidth >= 560
                ? Row(children: [Expanded(child: text), const SizedBox(width: AppSpacing.lg), chip, const SizedBox(width: AppSpacing.md), actions])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    text,
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: AppSpacing.xs, children: [chip, actions]),
                  ]),
          ),
        ),
      ),
    );
  }
}
