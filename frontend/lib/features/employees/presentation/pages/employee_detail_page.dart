import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/responsive_content.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../../domain/entities/employee.dart';
import '../bloc/employee_detail/employee_detail_bloc.dart';
import '../widgets/employee_avatar.dart';
import '../widgets/long_service_badge.dart';
import '../widgets/status_chip.dart';

/// FF-08 details, FF-10 hard delete with confirmation. Pops `true` when data changed, so the
/// directory refreshes.
class EmployeeDetailPage extends StatefulWidget {
  const EmployeeDetailPage({super.key});

  @override
  State<EmployeeDetailPage> createState() => _EmployeeDetailPageState();
}

class _EmployeeDetailPageState extends State<EmployeeDetailPage> {
  bool _changed = false;

  void _leave() {
    if (context.canPop()) {
      context.pop(_changed);
    } else {
      context.go(Routes.employees);
    }
  }

  Future<void> _edit(Employee employee) async {
    final saved = await context.push<bool>(Routes.editEmployee(employee.id));
    if (saved == true && mounted) {
      _changed = true;
      context.read<EmployeeDetailBloc>().add(const EmployeeDetailRequested());
    }
  }

  Future<void> _delete(Employee employee) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${employee.fullName}?',
      message: '${employee.fullName} (${employee.employeeCode}) will be permanently deleted. This cannot be undone.',
      confirmLabel: 'Delete permanently',
      destructive: true,
      subject: Row(children: [
        EmployeeAvatar(employee: employee, size: 40, hero: false),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(employee.fullName, style: AppTypography.cardTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('${employee.designation} · ${employee.employeeCode}', style: AppTypography.caption, maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        ),
      ]),
    );
    if (confirmed && mounted) context.read<EmployeeDetailBloc>().add(const EmployeeDeleteConfirmed());
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _leave();
        },
        child: BlocConsumer<EmployeeDetailBloc, EmployeeDetailState>(
          listener: (context, state) {
            if (state.status == EmployeeDetailStatus.deleted) {
              AppSnackbar.show(context, '${state.employee?.fullName ?? 'Employee'} was deleted.', tone: AppSnackTone.success);
              _changed = true;
              _leave();
            } else if (state.deleteFailure != null) {
              AppSnackbar.show(context, state.deleteFailure!.message, tone: AppSnackTone.error);
            }
          },
          builder: (context, state) {
            final employee = state.employee;
            final busy = state.status == EmployeeDetailStatus.deleting;
            return ResponsiveScaffold(
              title: employee?.fullName ?? 'Employee',
              showBack: true,
              onBack: _leave,
              body: switch (state.status) {
                EmployeeDetailStatus.loading => const _DetailSkeleton(),
                EmployeeDetailStatus.notFound => AppEmptyState(
                    kind: EmptyStateKind.noData,
                    title: 'Employee not found',
                    description: 'This employee no longer exists. They may have been deleted.',
                    actionLabel: 'Back to employees',
                    actionIcon: Icons.arrow_back_rounded,
                    onAction: () => context.go(Routes.employees),
                  ),
                EmployeeDetailStatus.failure => AppErrorState(failure: state.failure!, onRetry: () => context.read<EmployeeDetailBloc>().add(const EmployeeDetailRequested())),
                _ => employee == null
                    ? const _DetailSkeleton()
                    : SingleChildScrollView(
                        child: ResponsiveContent(
                          maxWidth: AppSpacing.detailMaxWidth,
                          child: _Details(employee: employee, busy: busy, onEdit: () => _edit(employee), onDelete: () => _delete(employee)),
                        ),
                      ),
              },
            );
          },
        ),
      );
}

class _Details extends StatelessWidget {
  const _Details({required this.employee, required this.busy, required this.onEdit, required this.onDelete});

  final Employee employee;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final e = employee;
    final colors = context.statusColors;

    final contact = _InfoCard(title: 'Contact', icon: Icons.contact_mail_outlined, rows: [
      _InfoRow(icon: Icons.mail_outline_rounded, label: 'Email', value: e.email),
      _InfoRow(icon: Icons.phone_outlined, label: 'Phone', value: e.phone ?? 'Not provided'),
    ]);
    final employment = _InfoCard(title: 'Employment', icon: Icons.work_outline_rounded, rows: [
      _InfoRow(icon: Icons.tag_rounded, label: 'Employee code', value: e.employeeCode),
      _InfoRow(icon: Icons.apartment_rounded, label: 'Department', value: e.department.name),
      _InfoRow(icon: Icons.badge_outlined, label: 'Designation', value: e.designation),
      _InfoRow(icon: Icons.event_outlined, label: 'Joining date', value: DateDisplay.long(e.joiningDate)),
      _InfoRow(icon: Icons.timelapse_rounded, label: 'Years of service', value: '${e.yearsOfService} completed year${e.yearsOfService == 1 ? '' : 's'}'),
      _InfoRow(icon: Icons.toggle_on_outlined, label: 'Status', value: e.status.label),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Built only while busy: an indeterminate indicator animates forever, even when invisible.
      SizedBox(height: 2, child: busy ? const LinearProgressIndicator(minHeight: 2) : null),
      const SizedBox(height: AppSpacing.sm),
      AppCard(
        color: e.isHighlighted ? colors.highlightBackground : AppColors.surface,
        indicatorColor: e.isHighlighted ? colors.highlightIndicator : null,
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, AppSpacing.xl, AppSpacing.xl, AppSpacing.xl),
        child: LayoutBuilder(builder: (context, constraints) {
          final wide = constraints.maxWidth >= 640;
          final identity = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            EmployeeAvatar(employee: e, size: wide ? 72 : 60),
            const SizedBox(width: AppSpacing.lg),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(header: true, child: Text(e.fullName, style: AppTypography.pageTitle)),
                const SizedBox(height: AppSpacing.xs),
                Text('${e.designation} · ${e.department.name}', style: AppTypography.secondary),
                const SizedBox(height: AppSpacing.md),
                Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.xs, children: [
                  if (e.isHighlighted) const LongServiceBadge(),
                  if (e.isActive) const ActiveChip() else const InactiveChip(),
                ]),
              ]),
            ),
          ]);
          final actions = [
            AppButton(key: const Key('edit-employee'), label: 'Edit', icon: Icons.edit_outlined, variant: AppButtonVariant.secondary, expand: !wide, onPressed: busy ? null : onEdit),
            AppButton(key: const Key('delete-employee'), label: 'Delete', icon: Icons.delete_outline_rounded, variant: AppButtonVariant.dangerSoft, expand: !wide, onPressed: busy ? null : onDelete),
          ];
          return wide
              ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: identity), const SizedBox(width: AppSpacing.lg), Row(children: [actions[0], const SizedBox(width: AppSpacing.md), actions[1]])])
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [identity, const SizedBox(height: AppSpacing.lg), Row(children: [Expanded(child: actions[0]), const SizedBox(width: AppSpacing.md), Expanded(child: actions[1])])]);
        }),
      ),
      if (e.isHighlighted) ...[const SizedBox(height: AppSpacing.lg), const _LongServiceNote()],
      const SizedBox(height: AppSpacing.lg),
      LayoutBuilder(builder: (context, constraints) {
        if (constraints.maxWidth >= 720) {
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: employment), const SizedBox(width: AppSpacing.lg), Expanded(child: contact)]);
        }
        return Column(children: [employment, const SizedBox(height: AppSpacing.lg), contact]);
      }),
    ]);
  }
}

class _LongServiceNote extends StatelessWidget {
  const _LongServiceNote();

  @override
  Widget build(BuildContext context) {
    final colors = context.statusColors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(color: colors.highlightBackground, borderRadius: AppRadius.lgAll, border: Border.all(color: AppColors.successBorder)),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: const BoxDecoration(color: AppColors.successSoft, shape: BoxShape.circle), child: Icon(Icons.workspace_premium_rounded, color: colors.highlightForeground)),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Long-service employee', style: AppTypography.cardTitle.copyWith(color: colors.highlightForeground)),
            Text('Active, with more than five years of service.', style: AppTypography.secondary),
          ]),
        ),
      ]),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.icon, required this.rows});

  final String title;
  final IconData icon;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(child: Semantics(header: true, child: Text(title, style: AppTypography.sectionTitle, maxLines: 2, overflow: TextOverflow.ellipsis))),
          ]),
          const SizedBox(height: AppSpacing.lg),
          for (var i = 0; i < rows.length; i++) ...[if (i > 0) const Padding(padding: EdgeInsets.symmetric(vertical: AppSpacing.md), child: Divider()), rows[i]],
        ]),
      );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 36, height: 36, decoration: BoxDecoration(color: AppColors.surfaceMuted, borderRadius: AppRadius.smAll, border: Border.all(color: AppColors.border)), child: Icon(icon, size: 18, color: AppColors.textSecondary)),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: AppTypography.caption),
            const SizedBox(height: 2),
            SelectableText(value, style: AppTypography.bodyStrong),
          ]),
        ),
      ]);
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        label: 'Loading employee',
        child: SingleChildScrollView(
          child: ResponsiveContent(
            maxWidth: AppSpacing.detailMaxWidth,
            child: AppShimmerScope(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.lgAll, border: Border.all(color: AppColors.border)),
                  child: const Row(children: [
                    AppSkeleton(circle: true, height: 64),
                    SizedBox(width: AppSpacing.lg),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AppSkeleton(width: 200, height: 22), SizedBox(height: AppSpacing.md), AppSkeleton(width: 160, height: 14), SizedBox(height: AppSpacing.md), AppSkeleton(width: 120, height: 22, radius: AppRadius.pill)])),
                  ]),
                ),
                const SizedBox(height: AppSpacing.lg),
                for (var i = 0; i < 2; i++)
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.lgAll, border: Border.all(color: AppColors.border)),
                    child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AppSkeleton(width: 110, height: 16), SizedBox(height: AppSpacing.xl), AppSkeleton(width: 240, height: 14), SizedBox(height: AppSpacing.xl), AppSkeleton(width: 180, height: 14), SizedBox(height: AppSpacing.xl), AppSkeleton(width: 210, height: 14)]),
                  ),
              ]),
            ),
          ),
        ),
      );
}
