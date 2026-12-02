import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/widgets/empty_view.dart';
import '../../../../core/widgets/error_view.dart';
import '../../../../core/widgets/loading_view.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../auth/presentation/bloc/auth/auth_bloc.dart';
import '../../../departments/presentation/bloc/department_options/department_options_bloc.dart';
import '../../domain/entities/employee.dart';
import '../bloc/employee_list/employee_list_bloc.dart';
import '../widgets/employee_card.dart';
import '../widgets/employee_filters.dart';
import '../widgets/employee_table.dart';
import '../widgets/load_more_footer.dart';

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

  /// Detail, create and edit pages pop with `true` when data changed; the list then refreshes.
  Future<void> _open(String location) async {
    final changed = await context.push<bool>(location);
    if (changed == true && mounted) context.read<EmployeeListBloc>().add(const EmployeeListRefreshed());
  }

  @override
  Widget build(BuildContext context) {
    final user = context.select((AuthBloc bloc) => bloc.state is Authenticated ? (bloc.state as Authenticated).user : null);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Employees'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<EmployeeListBloc>().add(const EmployeeListRefreshed()),
          ),
          PopupMenuButton<String>(
            tooltip: 'Account',
            icon: const Icon(Icons.account_circle_outlined),
            itemBuilder: (context) => [
              if (user != null) PopupMenuItem(enabled: false, child: Text('${user.name}\n${user.email}')),
              const PopupMenuItem(value: 'logout', child: ListTile(leading: Icon(Icons.logout), title: Text('Sign out'), contentPadding: EdgeInsets.zero)),
            ],
            onSelected: (value) {
              if (value == 'logout') context.read<AuthBloc>().add(const AuthLogoutRequested());
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-employee'),
        onPressed: () => _open(Routes.newEmployee),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add employee'),
      ),
      body: ResponsiveLayout(
        builder: (context, size) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280),
            child: RefreshIndicator(
              onRefresh: () async {
                final bloc = context.read<EmployeeListBloc>()..add(const EmployeeListRefreshed());
                await bloc.stream.firstWhere((s) => s.status != EmployeeListStatus.loading);
              },
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, size == WindowSize.compact ? 8 : 16),
                    sliver: SliverToBoxAdapter(child: _Header(search: _search)),
                  ),
                  _Body(size: size, onOpen: (employee) => _open(Routes.employee(employee.id))),
                  const SliverToBoxAdapter(child: SizedBox(height: 88)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.search});

  final TextEditingController search;

  @override
  Widget build(BuildContext context) {
    final query = context.select((EmployeeListBloc bloc) => bloc.state.query);
    final departments = context.watch<DepartmentOptionsBloc>().state;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        key: const Key('employee-search'),
        controller: search,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search by name, email or employee code',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: search.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    search.clear();
                    context.read<EmployeeListBloc>().add(const EmployeeSearchChanged(''));
                  },
                ),
        ),
        onChanged: (text) => context.read<EmployeeListBloc>().add(EmployeeSearchChanged(text)),
      ),
      const SizedBox(height: 12),
      EmployeeFilters(
        query: query,
        departments: departments.departments,
        departmentsLoading: departments.status == DepartmentOptionsStatus.loading,
        onChanged: ({required status, required departmentId, required highlightedOnly, required sort}) => context
            .read<EmployeeListBloc>()
            .add(EmployeeFiltersChanged(status: status, departmentId: departmentId, highlightedOnly: highlightedOnly, sort: sort)),
        onCleared: () {
          search.clear();
          context.read<EmployeeListBloc>().add(const EmployeeFiltersCleared());
        },
      ),
      if (departments.status == DepartmentOptionsStatus.failure)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Expanded(child: Text('Departments could not be loaded: ${departments.failure!.message}')),
            TextButton(onPressed: () => context.read<DepartmentOptionsBloc>().add(const DepartmentOptionsRequested()), child: const Text('Retry')),
          ]),
        ),
    ]);
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.size, required this.onOpen});

  final WindowSize size;
  final ValueChanged<Employee> onOpen;

  @override
  Widget build(BuildContext context) => BlocBuilder<EmployeeListBloc, EmployeeListState>(
        builder: (context, state) {
          switch (state.status) {
            case EmployeeListStatus.initial:
            case EmployeeListStatus.loading:
              return const SliverFillRemaining(hasScrollBody: false, child: LoadingView());
            case EmployeeListStatus.failure:
              return SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(failure: state.failure!, onRetry: () => context.read<EmployeeListBloc>().add(const EmployeeListRefreshed())),
              );
            case EmployeeListStatus.empty:
              return SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyView(
                  message: state.query.hasFilters ? 'No employees match your filters' : 'No employees yet',
                  action: state.query.hasFilters
                      ? TextButton(onPressed: () => context.read<EmployeeListBloc>().add(const EmployeeFiltersCleared()), child: const Text('Clear filters'))
                      : null,
                ),
              );
            case EmployeeListStatus.success:
              final footer = LoadMoreFooter(
                isLoading: state.isLoadingMore,
                failure: state.loadMoreFailure,
                hasMore: !state.hasReachedEnd,
                total: state.meta?.total ?? state.items.length,
                onLoadMore: () => context.read<EmployeeListBloc>().add(const EmployeeNextPageRequested()),
              );
              if (size == WindowSize.expanded) {
                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.list(children: [EmployeeTable(employees: state.items, onTap: onOpen), footer]),
                );
              }
              final columns = size == WindowSize.medium ? 2 : 1;
              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverMainAxisGroup(slivers: [
                  SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: columns, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: 150),
                    itemCount: state.items.length,
                    itemBuilder: (context, index) => EmployeeCard(employee: state.items[index], onTap: () => onOpen(state.items[index])),
                  ),
                  SliverToBoxAdapter(child: footer),
                ]),
              );
          }
        },
      );
}
