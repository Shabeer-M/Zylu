import 'package:flutter/material.dart';

import '../../../../core/theme/app_animations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_dropdown.dart';
import '../../../../core/widgets/app_search_field.dart';
import '../../../departments/domain/entities/department.dart';
import '../../domain/entities/employee_query.dart';
import '../../domain/entities/employment_status.dart';

typedef FiltersChanged = void Function({required EmploymentStatus? status, required int? departmentId, required bool highlightedOnly, required EmployeeSort sort});

/// Search + status + department + sort + long-service, adapted to the available width:
/// * list (phones): search with a Filters button that opens a bottom sheet, plus chips for the
///   active filters;
/// * grid and table (tablets, desktop, web): search on its own row, the controls wrapping beneath.
class EmployeeFilterBar extends StatelessWidget {
  const EmployeeFilterBar({
    super.key,
    required this.query,
    required this.departments,
    required this.departmentsLoading,
    required this.searchController,
    required this.layout,
    required this.onSearchChanged,
    required this.onChanged,
    required this.onCleared,
  });

  final EmployeeQuery query;
  final List<Department> departments;
  final bool departmentsLoading;
  final TextEditingController searchController;
  final ContentLayout layout;
  final ValueChanged<String> onSearchChanged;
  final FiltersChanged onChanged;
  final VoidCallback onCleared;

  static const _searchHint = 'Search by name, email or employee code';

  int get _activeFilterCount => (query.status != null ? 1 : 0) + (query.departmentId != null ? 1 : 0) + (query.highlightedOnly ? 1 : 0) + (query.sort != EmployeeSort.name ? 1 : 0);

  void _emit({EmploymentStatus? Function()? status, int? Function()? departmentId, bool? highlightedOnly, EmployeeSort? sort}) => onChanged(
        status: status != null ? status() : query.status,
        departmentId: departmentId != null ? departmentId() : query.departmentId,
        highlightedOnly: highlightedOnly ?? query.highlightedOnly,
        sort: sort ?? query.sort,
      );

  Widget get _search => AppSearchField(key: const Key('employee-search'), controller: searchController, onChanged: onSearchChanged, hint: _searchHint);

  Widget _statusDropdown() => AppDropdown<EmploymentStatus?>(
        key: const Key('filter-status'),
        label: 'Status',
        inlineLabel: true,
        value: query.status,
        items: [
          const DropdownMenuItem(value: null, child: Text('All statuses')),
          for (final s in EmploymentStatus.values) DropdownMenuItem(value: s, child: Text(s.label)),
        ],
        onChanged: (v) => _emit(status: () => v),
      );

  Widget _departmentDropdown() => AppDropdown<int?>(
        key: ValueKey('filter-department-${departments.length}'),
        label: departmentsLoading ? 'Department (loading…)' : 'Department',
        inlineLabel: true,
        value: departments.any((d) => d.id == query.departmentId) ? query.departmentId : null,
        items: [
          const DropdownMenuItem(value: null, child: Text('All departments')),
          for (final d in departments) DropdownMenuItem(value: d.id, child: Text(d.name, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: departmentsLoading ? null : (v) => _emit(departmentId: () => v),
      );

  Widget _sortDropdown() => AppDropdown<EmployeeSort>(
        key: const Key('filter-sort'),
        label: 'Sort by',
        inlineLabel: true,
        value: query.sort,
        items: [for (final s in EmployeeSort.values) DropdownMenuItem(value: s, child: Text(s.label))],
        onChanged: (v) => _emit(sort: v),
      );

  Widget _longServiceChip() => FilterChip(
        key: const Key('filter-highlighted'),
        avatar: Icon(Icons.workspace_premium_rounded, size: 18, color: query.highlightedOnly ? AppColors.successText : AppColors.textSecondary),
        label: const Text('More than 5 years'),
        selected: query.highlightedOnly,
        showCheckmark: false,
        selectedColor: AppColors.successSoft,
        side: BorderSide(color: query.highlightedOnly ? AppColors.successBorder : AppColors.border),
        labelStyle: AppTypography.label.copyWith(color: query.highlightedOnly ? AppColors.successText : AppColors.textPrimary),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md, horizontal: AppSpacing.xs),
        onSelected: (v) => _emit(highlightedOnly: v),
      );

  Widget _clearButton() => AppButton(key: const Key('filter-clear'), label: 'Clear filters', icon: Icons.close_rounded, variant: AppButtonVariant.ghost, compact: true, onPressed: onCleared);

  @override
  Widget build(BuildContext context) {
    if (layout == ContentLayout.list) return _compact(context);

    // Search on its own row, the controls wrapping beneath. A single stable arrangement: it never
    // jumps when a filter (and its Clear button) appears, and it cannot overflow.
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _search,
      const SizedBox(height: AppSpacing.md),
      Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(width: 168, child: _statusDropdown()),
          SizedBox(width: 216, child: _departmentDropdown()),
          SizedBox(width: 196, child: _sortDropdown()),
          _longServiceChip(),
          if (query.hasFilters) _clearButton(),
        ],
      ),
    ]);
  }

  Widget _compact(BuildContext context) {
    final count = _activeFilterCount;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: _search),
        const SizedBox(width: AppSpacing.sm),
        Badge(
          isLabelVisible: count > 0,
          label: Text('$count'),
          backgroundColor: AppColors.primary,
          child: IconButton.outlined(
            key: const Key('filter-open'),
            tooltip: 'Filters',
            icon: const Icon(Icons.tune_rounded),
            style: IconButton.styleFrom(minimumSize: const Size(AppSpacing.touchTarget, AppSpacing.touchTarget + 2), side: const BorderSide(color: AppColors.border), backgroundColor: AppColors.surface),
            onPressed: () => _openSheet(context),
          ),
        ),
      ]),
      AnimatedSize(
        duration: AppAnimations.of(context, AppAnimations.base),
        curve: AppAnimations.standard,
        alignment: Alignment.topCenter,
        child: count == 0
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
                  if (query.status != null) _ActiveChip(label: query.status!.label, onRemove: () => _emit(status: () => null)),
                  if (query.departmentId != null) _ActiveChip(label: departments.where((d) => d.id == query.departmentId).map((d) => d.name).firstOrNull ?? 'Department', onRemove: () => _emit(departmentId: () => null)),
                  if (query.highlightedOnly) _ActiveChip(label: 'More than 5 years', onRemove: () => _emit(highlightedOnly: false)),
                  if (query.sort != EmployeeSort.name) _ActiveChip(label: 'Sort: ${query.sort.label}', onRemove: () => _emit(sort: EmployeeSort.name)),
                ]),
              ),
      ),
    ]);
  }

  Future<void> _openSheet(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheetContext) => _FilterSheet(
          query: query,
          departments: departments,
          departmentsLoading: departmentsLoading,
          onApply: ({required status, required departmentId, required highlightedOnly, required sort}) =>
              onChanged(status: status, departmentId: departmentId, highlightedOnly: highlightedOnly, sort: sort),
        ),
      );
}

class _ActiveChip extends StatelessWidget {
  const _ActiveChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => InputChip(
        label: Text(label),
        labelStyle: AppTypography.label.copyWith(color: AppColors.primaryPressed),
        backgroundColor: AppColors.primarySoft,
        side: const BorderSide(color: AppColors.primarySoftBorder),
        deleteIcon: const Icon(Icons.close_rounded, size: 16),
        deleteIconColor: AppColors.primaryPressed,
        deleteButtonTooltipMessage: 'Remove filter',
        onDeleted: onRemove,
      );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.query, required this.departments, required this.departmentsLoading, required this.onApply});

  final EmployeeQuery query;
  final List<Department> departments;
  final bool departmentsLoading;
  final FiltersChanged onApply;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late EmploymentStatus? _status = widget.query.status;
  late int? _departmentId = widget.query.departmentId;
  late bool _highlighted = widget.query.highlightedOnly;
  late EmployeeSort _sort = widget.query.sort;

  void _apply() {
    widget.onApply(status: _status, departmentId: _departmentId, highlightedOnly: _highlighted, sort: _sort);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Filters', style: AppTypography.sectionTitle),
          const SizedBox(height: AppSpacing.lg),
          AppDropdown<EmploymentStatus?>(
            key: const Key('sheet-status'),
            label: 'Status',
            value: _status,
            items: [const DropdownMenuItem(value: null, child: Text('All statuses')), for (final s in EmploymentStatus.values) DropdownMenuItem(value: s, child: Text(s.label))],
            onChanged: (v) => setState(() => _status = v),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppDropdown<int?>(
            key: ValueKey('sheet-department-${widget.departments.length}'),
            label: widget.departmentsLoading ? 'Department (loading…)' : 'Department',
            value: widget.departments.any((d) => d.id == _departmentId) ? _departmentId : null,
            items: [const DropdownMenuItem(value: null, child: Text('All departments')), for (final d in widget.departments) DropdownMenuItem(value: d.id, child: Text(d.name, overflow: TextOverflow.ellipsis))],
            onChanged: widget.departmentsLoading ? null : (v) => setState(() => _departmentId = v),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppDropdown<EmployeeSort>(
            key: const Key('sheet-sort'),
            label: 'Sort by',
            value: _sort,
            items: [for (final s in EmployeeSort.values) DropdownMenuItem(value: s, child: Text(s.label))],
            onChanged: (v) => setState(() => _sort = v ?? EmployeeSort.name),
          ),
          const SizedBox(height: AppSpacing.md),
          Material(
            color: AppColors.surfaceMuted,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll, side: const BorderSide(color: AppColors.border)),
            child: SwitchListTile(
              key: const Key('sheet-highlighted'),
              value: _highlighted,
              onChanged: (v) => setState(() => _highlighted = v),
              secondary: const Icon(Icons.workspace_premium_rounded, color: AppColors.successText),
              title: const Text('More than 5 years'),
              subtitle: const Text('Only long-service employees'),
              contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(children: [
            Expanded(
              child: AppButton(
                label: 'Clear all',
                variant: AppButtonVariant.secondary,
                onPressed: () => setState(() {
                  _status = null;
                  _departmentId = null;
                  _highlighted = false;
                  _sort = EmployeeSort.name;
                }),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: AppButton(key: const Key('sheet-apply'), label: 'Apply filters', onPressed: _apply)),
          ]),
        ]),
      );
}
