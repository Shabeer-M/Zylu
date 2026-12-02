import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/routing/routes.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/breakpoints.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_banner.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error_state.dart';
import '../../../../core/widgets/app_page_header.dart';
import '../../../../core/widgets/app_refresh_button.dart';
import '../../../../core/widgets/app_stat_card.dart';
import '../../../../core/widgets/responsive_content.dart';
import '../../../../core/widgets/responsive_scaffold.dart';
import '../bloc/dashboard_bloc.dart';
import '../widgets/recent_employees_panel.dart';

/// The admin overview: headline figures and the newest joiners, all from GET /dashboard/summary.
/// Nothing here decides eligibility; the backend counted it for one business date.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  void _refresh(BuildContext context) => context.read<DashboardBloc>().add(const DashboardRequested());

  @override
  Widget build(BuildContext context) => ResponsiveScaffold(
        title: 'Dashboard',
        section: ShellSection.dashboard,
        compactActions: [IconButton(key: const Key('refresh'), tooltip: 'Refresh', icon: const Icon(Icons.refresh_rounded), onPressed: () => _refresh(context))],
        body: LayoutBuilder(builder: (context, constraints) => _Content(width: constraints.maxWidth, onRefresh: () => _refresh(context))),
      );
}

class _Content extends StatelessWidget {
  const _Content({required this.width, required this.onRefresh});

  final double width;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<DashboardBloc>().state;
    final summary = state.summary;
    final loading = state.status == DashboardStatus.loading && summary == null;
    final inset = ResponsiveContent.horizontalInset(width);
    final size = Breakpoints.of(width);
    final gridWidth = width - 2 * inset;

    final columns = gridWidth >= 1000 ? 5 : (gridWidth >= 640 ? 3 : 2);
    final cards = <Widget>[
      AppStatCard(key: const Key('dash-total'), label: 'Total employees', value: summary?.totalEmployees, icon: Icons.groups_rounded, isLoading: loading),
      AppStatCard(key: const Key('dash-active'), label: 'Active employees', value: summary?.activeEmployees, icon: Icons.check_circle_outline_rounded, tone: AppStatTone.success, isLoading: loading),
      AppStatCard(key: const Key('dash-inactive'), label: 'Inactive employees', value: summary?.inactiveEmployees, icon: Icons.pause_circle_outline_rounded, tone: AppStatTone.neutral, isLoading: loading),
      AppStatCard(key: const Key('dash-departments'), label: 'Departments', value: summary?.totalDepartments, icon: Icons.apartment_rounded, isLoading: loading),
      AppStatCard(key: const Key('dash-long-service'), label: 'More than 5 years', value: summary?.longServiceEmployees, icon: Icons.workspace_premium_rounded, tone: AppStatTone.success, isLoading: loading),
    ];

    return RefreshIndicator(
      onRefresh: () async {
        onRefresh();
        await context.read<DashboardBloc>().stream.firstWhere((s) => s.status != DashboardStatus.loading);
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(inset, size.isCompact ? AppSpacing.lg : AppSpacing.xl + AppSpacing.sm, inset, AppSpacing.xxxl + AppSpacing.xxl),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppPageHeader(
            title: 'Dashboard',
            description: summary == null ? 'An overview of your team.' : 'An overview of your team as of ${DateDisplay.long(DateDisplay.parseIsoDate(summary.asOf))}.',
            compact: size.isCompact,
            actions: [
              AppRefreshButton(onPressed: onRefresh),
              AppButton(key: const Key('dashboard-add-employee'), label: 'Add employee', icon: Icons.person_add_alt_1_rounded, onPressed: () => context.push(Routes.newEmployee)),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          if (state.status == DashboardStatus.failure && summary == null)
            AppErrorState(failure: state.failure!, onRetry: onRefresh)
          else ...[
            if (state.status == DashboardStatus.failure) ...[
              AppBanner(message: '${state.failure!.message} Showing the last figures.', tone: AppBannerTone.error),
              const SizedBox(height: AppSpacing.md),
            ],
            _CardGrid(columns: columns, children: cards),
            const SizedBox(height: AppSpacing.xl),
            RecentEmployeesPanel(
              employees: summary?.recentEmployees,
              isLoading: loading,
              onOpen: (employee) => context.push(Routes.employee(employee.id)),
              onViewAll: () => context.go(Routes.employees),
              onAdd: () => context.push(Routes.newEmployee),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Equal-width cards in [columns] columns, without a scrolling grid inside the scroll view.
class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.columns, required this.children});

  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final slice = children.sublist(i, (i + columns).clamp(0, children.length));
      // IntrinsicHeight lets the cards in a row share the tallest one's height inside a scroll view.
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var j = 0; j < columns; j++) ...[
            if (j > 0) const SizedBox(width: AppSpacing.md),
            Expanded(child: j < slice.length ? slice[j] : const SizedBox.shrink()),
          ],
        ]),
      ));
      if (i + columns < children.length) rows.add(const SizedBox(height: AppSpacing.md));
    }
    return Column(children: rows);
  }
}
