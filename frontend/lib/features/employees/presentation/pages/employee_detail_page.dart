import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/status_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../domain/entities/employee.dart';
import '../bloc/employee_detail/employee_detail_bloc.dart';
import '../widgets/long_service_badge.dart';
import '../widgets/status_chip.dart';

/// FF-08 details, FF-10 hard delete with confirmation. Pops `true` when data changed.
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
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${state.employee?.fullName ?? 'Employee'} was deleted.')));
              _changed = true;
              _leave();
            } else if (state.deleteFailure != null) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.deleteFailure!.message)));
            }
          },
          builder: (context, state) {
            final employee = state.employee;
            final busy = state.status == EmployeeDetailStatus.deleting;
            return Scaffold(
              appBar: AppBar(
                leading: BackButton(onPressed: _leave),
                title: Text(employee?.fullName ?? 'Employee'),
                actions: [
                  if (employee != null && state.status == EmployeeDetailStatus.loaded) ...[
                    IconButton(key: const Key('edit-employee'), tooltip: 'Edit', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(employee)),
                    IconButton(
                      key: const Key('delete-employee'),
                      tooltip: 'Delete',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: busy ? null : () => _delete(employee),
                    ),
                  ],
                ],
              ),
              body: switch (state.status) {
                EmployeeDetailStatus.loading => const LoadingView(),
                EmployeeDetailStatus.notFound => EmptyView(
                    message: 'This employee no longer exists.',
                    action: FilledButton(onPressed: () => context.go(Routes.employees), child: const Text('Back to employees')),
                  ),
                EmployeeDetailStatus.failure =>
                  ErrorView(failure: state.failure!, onRetry: () => context.read<EmployeeDetailBloc>().add(const EmployeeDetailRequested())),
                _ => employee == null ? const LoadingView() : _Details(employee: employee, busy: busy),
              },
            );
          },
        ),
      );
}

class _Details extends StatelessWidget {
  const _Details({required this.employee, required this.busy});

  final Employee employee;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = context.statusColors;
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (busy) const LinearProgressIndicator(),
            Card(
              color: employee.isHighlighted ? colors.highlightBackground : null,
              clipBehavior: Clip.antiAlias,
              child: Container(
                decoration: employee.isHighlighted ? BoxDecoration(border: Border(left: BorderSide(color: colors.highlightBorder, width: 4))) : null,
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(employee.fullName, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text('${employee.designation} · ${employee.department.name}', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    if (employee.isHighlighted) const LongServiceBadge(),
                    if (!employee.isActive) const InactiveChip(),
                  ]),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(children: [
                _Row(icon: Icons.tag, label: 'Employee code', value: employee.employeeCode),
                _Row(icon: Icons.email_outlined, label: 'Email', value: employee.email),
                _Row(icon: Icons.phone_outlined, label: 'Phone', value: employee.phone ?? '—'),
                _Row(icon: Icons.apartment_outlined, label: 'Department', value: employee.department.name),
                _Row(icon: Icons.event_outlined, label: 'Joining date', value: DateDisplay.long(employee.joiningDate)),
                _Row(
                  icon: Icons.timelapse_outlined,
                  label: 'Years of service',
                  value: '${employee.yearsOfService} completed year${employee.yearsOfService == 1 ? '' : 's'}',
                ),
                _Row(icon: Icons.toggle_on_outlined, label: 'Status', value: employee.status.label),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ListTile(leading: Icon(icon), title: Text(label), subtitle: SelectableText(value));
}
