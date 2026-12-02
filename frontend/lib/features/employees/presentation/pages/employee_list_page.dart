import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_animations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/widgets/animated_items_sliver.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_empty_state.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/responsive_content.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../../../departments/presentation/bloc/department_options/department_options_bloc.dart';
import '../../domain/entities/employee.dart';
import '../bloc/employee_list/employee_list_bloc.dart';
import '../bloc/employee_summary/employee_summary_bloc.dart';
import '../widgets/employee_card.dart';
import '../widgets/employee_filters.dart';
import '../widgets/employee_list_item.dart';
import '../widgets/employee_list_skeleton.dart';
import '../widgets/employee_summary_bar.dart';
import '../widgets/employee_table.dart';
import '../widgets/load_more_footer.dart';

/// The employee directory (FF-03 – FF-07, FF-12, FF-13): header, headline figures, search and
/// filters, and an animated list that adapts to the width available.
class EmployeeListPage extends StatefulWidget {
  const EmployeeListPage({super.key});

  @override
  State<EmployeeListPage> createState() => _EmployeeListPageState();
}

class _EmployeeListPageState extends State<EmployeeListPage> {
  final _scroll = ScrollController();
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
        context.read<EmployeeListBloc>().add(const EmployeeNextPageRequested());
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _search.dispose();
    super.dispose();
  }

  void _refresh() {
    context.read<EmployeeListBloc>().add(const EmployeeListRefreshed());
    context.read<EmployeeSummaryBloc>().add(const EmployeeSummaryRequested());
  }

  /// Detail, create and edit pages pop with `true` when data changed; the directory then refreshes.
  Future<void> _open(String location) async {
    final changed = await context.push<bool>(location);
    if (changed == true && mounted) _refresh();
  }

  void _clearSearch() {
    _search.clear();
    context.read<EmployeeListBloc>().add(const EmployeeSearchChanged(''));
  }

  void _clearFilters() {
    _search.clear();
    context.read<EmployeeListBloc>().add(const EmployeeFiltersCleared());
  }

  @override
  Widget build(BuildContext context) => ResponsiveScaffold(
        title: 'Employees',
        compactActions: [IconButton(key: const Key('refresh'), tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: _refresh)],
        compactFloatingActionButton: FloatingActionButton.extended(
          key: const Key('add-employee'),
          onPressed: () => _open(Routes.newEmployee),
          icon: const Icon(Icons.person_add_alt_1_rounded),
          label: const Text('Add employee'),
        ),
        body: LayoutBuilder(builder: (context, constraints) => _buildDirectory(context, constraints.maxWidth)),
      );

  Widget _buildDirectory(BuildContext context, double width) {
    final list = context.watch<EmployeeListBloc>().state;
    final departments = context.watch<DepartmentOptionsBloc>().state;

    final inset = ResponsiveContent.horizontalInset(width);
    final layout = ContentLayout.of(width - 2 * inset);
    final size = Breakpoints.of(width);
    final dimmed = list.status == EmployeeListStatus.loading && list.items.isNotEmpty;
    final showResults = list.items.isNotEmpty;
    final table = layout == ContentLayout.table;

    return RefreshIndicator(
      onRefresh: () async {
        _refresh();
        await context.read<EmployeeListBloc>().stream.firstWhere((s) => s.status != EmployeeListStatus.loading);
      },
      child: CustomScrollView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(inset, size.isCompact ? AppSpacing.lg : AppSpacing.xl + AppSpacing.sm, inset, AppSpacing.xxxl + AppSpacing.xxl),
            sliver: SliverMainAxisGroup(slivers: [
              SliverToBoxAdapter(
                key: const ValueKey('header'),
                child: _Header(compact: size.isCompact, onAdd: () => _open(Routes.newEmployee), onRefresh: _refresh),
              ),
              const SliverToBoxAdapter(key: ValueKey('stats'), child: Padding(padding: EdgeInsets.only(top: AppSpacing.lg), child: EmployeeSummaryBar())),
              SliverToBoxAdapter(
                key: const ValueKey('filters'),
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xl),
                  child: EmployeeFilterBar(
                    query: list.query,
                    departments: departments.departments,
                    departmentsLoading: departments.status == DepartmentOptionsStatus.loading,
                    searchController: _search,
                    layout: layout,
                    onSearchChanged: (text) => context.read<EmployeeListBloc>().add(EmployeeSearchChanged(text)),
                    onChanged: ({required status, required departmentId, required highlightedOnly, required sort}) => context
                        .read<EmployeeListBloc>()
                        .add(EmployeeFiltersChanged(status: status, departmentId: departmentId, highlightedOnly: highlightedOnly, sort: sort)),
                    onCleared: _clearFilters,
                  ),
                ),
              ),
              SliverToBoxAdapter(key: const ValueKey('meta'), child: _ResultsMeta(state: list)),
              SliverToBoxAdapter(
                key: const ValueKey('status'),
                child: _StateArea(
                  state: list,
                  layout: layout,
                  onRetry: _refresh,
                  onAdd: () => _open(Routes.newEmployee),
                  onClearSearch: _clearSearch,
                  onClearFilters: _clearFilters,
                ),
              ),
              SliverToBoxAdapter(key: const ValueKey('table-header'), child: table && showResults ? const EmployeeTableHeader() : const SizedBox.shrink()),
              SliverAnimatedOpacity(
                key: const ValueKey('results-fade'),
                opacity: dimmed ? 0.5 : 1,
                duration: AppAnimations.of(context, AppAnimations.base),
                sliver: AnimatedItemsSliver<Employee>(
                  key: const ValueKey('results'),
                  items: list.items,
                  idOf: (e) => e.id,
                  crossAxisCount: layout == ContentLayout.grid ? 2 : 1,
                  gridMainAxisExtent: MediaQuery.textScalerOf(context).scale(EmployeeCard.gridExtent),
                  spacing: table ? 0 : AppSpacing.md,
                  itemBuilder: (context, employee, _) => EmployeeListItem(employee: employee, layout: layout, onTap: () => _open(Routes.employee(employee.id))),
                ),
              ),
              SliverToBoxAdapter(
                key: const ValueKey('footer'),
                child: !showResults || list.status == EmployeeListStatus.failure
                    ? const SizedBox.shrink()
                    : _Footer(state: list, table: table, onLoadMore: () => context.read<EmployeeListBloc>().add(const EmployeeNextPageRequested())),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.compact, required this.onAdd, required this.onRefresh});

  final bool compact;
  final VoidCallback onAdd;
  final VoidCallback onRefresh;

  static const _description = 'Manage your team, roles and long-service status.';

  @override
  Widget build(BuildContext context) {
    if (compact) return Text(_description, style: AppTypography.secondary);
    return AppSectionHeader(
      large: true,
      title: 'Employees',
      description: _description,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton.outlined(
          key: const Key('refresh'),
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh_rounded),
          style: IconButton.styleFrom(side: const BorderSide(color: AppColors.border), backgroundColor: AppColors.surface),
          onPressed: onRefresh,
        ),
        const SizedBox(width: AppSpacing.md),
        AppButton(key: const Key('add-employee'), label: 'Add employee', icon: Icons.person_add_alt_1_rounded, onPressed: onAdd),
      ]),
    );
  }
}

/// "Showing 20 of 68 employees" with a quiet "Updating…" while a new result set loads.
class _ResultsMeta extends StatelessWidget {
  const _ResultsMeta({required this.state});

  final EmployeeListState state;

  @override
  Widget build(BuildContext context) {
    final updating = state.status == EmployeeListStatus.loading && state.items.isNotEmpty;
    final total = state.meta?.total;
    final text = updating ? 'Updating…' : (state.status == EmployeeListStatus.success && total != null ? 'Showing ${state.items.length} of $total employee${total == 1 ? '' : 's'}' : null);

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.md),
      child: AnimatedSwitcher(
        duration: AppAnimations.of(context, AppAnimations.base),
        child: text == null
            ? const SizedBox(key: ValueKey('none'), height: 20)
            : Row(key: ValueKey(text), children: [
                if (updating) ...[const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)), const SizedBox(width: AppSpacing.sm)],
                Flexible(child: Text(text, style: AppTypography.caption)),
              ]),
      ),
    );
  }
}

/// Skeleton, empty state or error, cross-fading in and out above the results.
class _StateArea extends StatelessWidget {
  const _StateArea({required this.state, required this.layout, required this.onRetry, required this.onAdd, required this.onClearSearch, required this.onClearFilters});

  final EmployeeListState state;
  final ContentLayout layout;
  final VoidCallback onRetry;
  final VoidCallback onAdd;
  final VoidCallback onClearSearch;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final loadingFirst = (state.status == EmployeeListStatus.initial || state.status == EmployeeListStatus.loading) && state.items.isEmpty;

    final (String key, Widget? child) = switch (state.status) {
      _ when loadingFirst => ('skeleton', EmployeeListSkeleton(layout: layout)),
      EmployeeListStatus.empty => ('empty-${state.query.hasFilters}-${state.query.search.trim().isNotEmpty}', _emptyState()),
      EmployeeListStatus.failure => ('error', Padding(padding: const EdgeInsets.only(top: AppSpacing.lg), child: _card(AppErrorState(failure: state.failure!, onRetry: onRetry)))),
      _ => ('none', null),
    };

    return AnimatedSize(
      duration: AppAnimations.of(context, AppAnimations.base),
      curve: AppAnimations.standard,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: AppAnimations.of(context, AppAnimations.base),
        child: child == null ? const SizedBox(key: ValueKey('none'), width: double.infinity) : KeyedSubtree(key: ValueKey(key), child: child),
      ),
    );
  }

  Widget _emptyState() {
    final q = state.query;
    final searchOnly = q.search.trim().isNotEmpty && q.status == null && q.departmentId == null && !q.highlightedOnly;
    final nothingApplied = !q.hasFilters;
    return _card(
      nothingApplied
          ? AppEmptyState(kind: EmptyStateKind.noEmployees, actionLabel: 'Add employee', actionIcon: Icons.person_add_alt_1_rounded, onAction: onAdd)
          : searchOnly
              ? AppEmptyState(kind: EmptyStateKind.noSearchResults, actionLabel: 'Clear search', actionIcon: Icons.close_rounded, onAction: onClearSearch)
              : AppEmptyState(kind: EmptyStateKind.noFilterMatches, actionLabel: 'Clear filters', actionIcon: Icons.filter_alt_off_outlined, onAction: onClearFilters),
    );
  }

  Widget _card(Widget child) => Container(
        width: double.infinity,
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: AppRadius.lgAll, border: Border.all(color: AppColors.border)),
        child: child,
      );
}

class _Footer extends StatelessWidget {
  const _Footer({required this.state, required this.table, required this.onLoadMore});

  final EmployeeListState state;
  final bool table;
  final VoidCallback onLoadMore;

  @override
  Widget build(BuildContext context) {
    final footer = LoadMoreFooter(
      isLoading: state.isLoadingMore,
      failure: state.loadMoreFailure,
      hasMore: !state.hasReachedEnd,
      total: state.meta?.total ?? state.items.length,
      onLoadMore: onLoadMore,
    );
    if (!table) return footer;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(left: BorderSide(color: AppColors.border), right: BorderSide(color: AppColors.border), bottom: BorderSide(color: AppColors.border)),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(AppRadius.lg)),
      ),
      child: footer,
    );
  }
}
