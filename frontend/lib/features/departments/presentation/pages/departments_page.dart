import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_animations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_dialog.dart';
import '../../../../core/widgets/app_dropdown.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/app_page_header.dart';
import '../../../../core/widgets/app_pagination_bar.dart';
import '../../../../core/widgets/app_refresh_button.dart';
import '../../../../core/widgets/app_search_field.dart';
import '../../../../core/widgets/app_skeleton.dart';
import '../../../../core/widgets/app_snackbar.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/responsive_content.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../../domain/entities/department_detail.dart';
import '../bloc/department_list/department_list_bloc.dart';
import '../bloc/department_options/department_options_bloc.dart';
import '../widgets/department_details_dialog.dart';
import '../widgets/department_form_dialog.dart';
import '../widgets/department_row.dart';

/// Departments management: list with search, sort and pagination; create, edit, details and
/// delete. Counts and the delete rule come from the API (409 when employees are assigned).
class DepartmentsPage extends StatefulWidget {
  const DepartmentsPage({super.key});

  @override
  State<DepartmentsPage> createState() => _DepartmentsPageState();
}

class _DepartmentsPageState extends State<DepartmentsPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  DepartmentListBloc get _bloc => context.read<DepartmentListBloc>();

  void _refresh() => _bloc.add(const DepartmentListRefreshed());

  /// The employee screens' department dropdowns must see the change as well.
  void _departmentsChanged() {
    _refresh();
    context.read<DepartmentOptionsBloc>().add(const DepartmentOptionsRequested());
  }

  Future<void> _add() async {
    final saved = await showDepartmentFormDialog(context);
    if (saved != null && mounted) {
      AppSnackbar.show(context, '${saved.name} was added.', tone: AppSnackTone.success);
      _departmentsChanged();
    }
  }

  Future<void> _edit(DepartmentDetail department) async {
    final saved = await showDepartmentFormDialog(context, editing: department);
    if (saved != null && mounted) {
      AppSnackbar.show(context, '${saved.name} was updated.', tone: AppSnackTone.success);
      _departmentsChanged();
    }
  }

  Future<void> _open(DepartmentDetail department) async {
    final action = await showDepartmentDetails(context, department);
    if (!mounted) return;
    if (action == DepartmentDetailsAction.edit) await _edit(department);
    if (action == DepartmentDetailsAction.delete) await _delete(department);
  }

  Future<void> _delete(DepartmentDetail department) async {
    if (department.hasEmployees) {
      // The API would answer 409; explain it up front instead of a round trip that cannot succeed.
      await showAppDialog<void>(
        context: context,
        builder: (context) => AppDialog(
          title: 'Department in use',
          icon: Icons.info_outline_rounded,
          iconColor: AppColors.primary,
          iconBackground: AppColors.primarySoft,
          content: Text('${department.name} still has ${department.employeesCount} employee${department.employeesCount == 1 ? '' : 's'}. Move them to another department or delete them first, then try again.'),
          actions: [AppButton(label: 'Understood', onPressed: () => Navigator.of(context).pop())],
        ),
      );
      return;
    }
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete department?',
      message: 'This permanently removes the department. It cannot be undone.',
      confirmLabel: 'Delete department',
      destructive: true,
      subject: Text(department.name),
    );
    if (confirmed && mounted) _bloc.add(DepartmentDeleteRequested(department));
  }

  @override
  Widget build(BuildContext context) => ResponsiveScaffold(
        title: 'Departments',
        section: ShellSection.departments,
        compactActions: [IconButton(key: const Key('refresh'), tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _refresh)],
        compactFloatingActionButton: FloatingActionButton.extended(key: const Key('add-department'), onPressed: _add, icon: const Icon(Icons.add_rounded), label: const Text('Add department')),
        body: BlocConsumer<DepartmentListBloc, DepartmentListState>(
          listenWhen: (previous, current) => previous.notice != current.notice && current.notice != null,
          listener: (context, state) {
            final notice = state.notice!;
            AppSnackbar.show(context, notice.message, tone: notice.kind == DepartmentNoticeKind.deleted ? AppSnackTone.success : AppSnackTone.error);
            if (notice.kind == DepartmentNoticeKind.deleted) context.read<DepartmentOptionsBloc>().add(const DepartmentOptionsRequested());
          },
          builder: (context, state) => LayoutBuilder(builder: (context, constraints) => _body(context, state, constraints.maxWidth)),
        ),
      );

  Widget _body(BuildContext context, DepartmentListState state, double width) {
    final inset = ResponsiveContent.horizontalInset(width);
    final size = Breakpoints.of(width);
    final searching = state.query.hasFilters;

    return RefreshIndicator(
      onRefresh: () async {
        _refresh();
        await _bloc.stream.firstWhere((s) => !s.isRefreshing && s.status != DepartmentListStatus.loading);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(inset, size.isCompact ? AppSpacing.lg : AppSpacing.xl + AppSpacing.sm, inset, AppSpacing.xxxl + AppSpacing.xxl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppPageHeader(
            title: 'Departments',
            description: 'Organise your teams. A department can be deleted once it has no employees.',
            compact: size.isCompact,
            actions: [
              AppRefreshButton(onPressed: _refresh),
              AppButton(key: const Key('add-department'), label: 'Add department', icon: Icons.add_rounded, onPressed: _add),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          _Toolbar(controller: _search, query: state.query, wide: !size.isCompact, onSearch: (text) => _bloc.add(DepartmentSearchChanged(text)), onSort: (sort) => _bloc.add(DepartmentSortChanged(sort))),
          const SizedBox(height: AppSpacing.lg),
          switch (state.status) {
            DepartmentListStatus.initial || DepartmentListStatus.loading => const _ListSkeleton(),
            DepartmentListStatus.failure when state.items.isEmpty => AppErrorState(failure: state.failure!, onRetry: _refresh),
            DepartmentListStatus.empty => searching
                ? AppEmptyState(
                    kind: EmptyStateKind.noSearchResults,
                    description: 'No department matches "${state.query.search.trim()}". Try a different name.',
                    actionLabel: 'Clear search',
                    onAction: () {
                      _search.clear();
                      _bloc.add(const DepartmentSearchChanged(''));
                    },
                  )
                : AppEmptyState(kind: EmptyStateKind.noDepartments, actionLabel: 'Add department', actionIcon: Icons.add_rounded, onAction: _add),
            _ => _Results(state: state, onOpen: _open, onEdit: _edit, onDelete: _delete, onPage: (page) => _bloc.add(DepartmentPageChanged(page))),
          },
        ]),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.controller, required this.query, required this.wide, required this.onSearch, required this.onSort});

  final TextEditingController controller;
  final DepartmentQuery query;
  final bool wide;
  final ValueChanged<String> onSearch;
  final ValueChanged<DepartmentSort> onSort;

  @override
  Widget build(BuildContext context) {
    final search = AppSearchField(
      controller: controller,
      hint: 'Search departments',
      onChanged: onSearch,
      onCleared: () => onSearch(''),
    );
    final sort = AppDropdown<DepartmentSort>(
      key: const Key('department-sort'),
      label: 'Sort by',
      inlineLabel: true,
      value: query.sort,
      items: [for (final option in DepartmentSort.values) DropdownMenuItem(value: option, child: Text(option.label))],
      onChanged: (value) {
        if (value != null) onSort(value);
      },
    );
    return wide
        ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: search), const SizedBox(width: AppSpacing.md), SizedBox(width: 220, child: sort)])
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [search, const SizedBox(height: AppSpacing.md), sort]);
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.state, required this.onOpen, required this.onEdit, required this.onDelete, required this.onPage});

  final DepartmentListState state;
  final ValueChanged<DepartmentDetail> onOpen;
  final ValueChanged<DepartmentDetail> onEdit;
  final ValueChanged<DepartmentDetail> onDelete;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
        opacity: state.isRefreshing ? 0.55 : 1,
        duration: AppAnimations.of(context, AppAnimations.fast),
        child: AppCard(
          flat: true,
          padding: EdgeInsets.zero,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < state.items.length; i++) ...[
              if (i > 0) const Divider(height: 1),
              DepartmentRow(
                key: ValueKey(state.items[i].id),
                department: state.items[i],
                isDeleting: state.deletingId == state.items[i].id,
                onOpen: () => onOpen(state.items[i]),
                onEdit: () => onEdit(state.items[i]),
                onDelete: () => onDelete(state.items[i]),
              ),
            ],
            if (state.meta != null) ...[
              const Divider(height: 1),
              AppPaginationBar(meta: state.meta!, itemsOnPage: state.items.length, noun: 'departments', busy: state.isRefreshing, onPageChanged: onPage),
            ],
          ]),
        ),
      );
}

class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) => AppShimmerScope(
        child: AppCard(
          flat: true,
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < 5; i++)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
                child: Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AppSkeleton(width: 160, height: 14), SizedBox(height: AppSpacing.sm), AppSkeleton(width: 260, height: 12)])),
                  AppSkeleton(width: 90, height: 24, radius: 12),
                ]),
              ),
          ]),
        ),
      );
}
