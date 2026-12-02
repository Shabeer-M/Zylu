import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/app_stat_card.dart';
import '../bloc/employee_summary/employee_summary_bloc.dart';

/// Four headline figures (all, active, inactive, long-service) from the API. A failure just
/// leaves the cards quiet: the directory below still works.
class EmployeeSummaryBar extends StatelessWidget {
  const EmployeeSummaryBar({super.key});

  @override
  Widget build(BuildContext context) => BlocBuilder<EmployeeSummaryBloc, EmployeeSummaryState>(
        builder: (context, state) {
          final s = state.summary;
          final loading = s == null && state.status == EmployeeSummaryStatus.loading;
          final cards = [
            AppStatCard(key: const Key('stat-total'), label: 'Total employees', value: s?.total, icon: Icons.groups_rounded, isLoading: loading),
            AppStatCard(key: const Key('stat-active'), label: 'Active', value: s?.active, icon: Icons.check_circle_outline_rounded, tone: AppStatTone.success, isLoading: loading),
            AppStatCard(key: const Key('stat-inactive'), label: 'Inactive', value: s?.inactive, icon: Icons.pause_circle_outline_rounded, tone: AppStatTone.neutral, isLoading: loading),
            AppStatCard(key: const Key('stat-long-service'), label: 'More than 5 years', value: s?.longService, icon: Icons.workspace_premium_rounded, tone: AppStatTone.success, isLoading: loading),
          ];
          return LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 720) {
                return Row(children: [for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(width: AppSpacing.md), Expanded(child: cards[i])]]);
              }
              return Column(children: [
                Row(children: [Expanded(child: cards[0]), const SizedBox(width: AppSpacing.md), Expanded(child: cards[1])]),
                const SizedBox(height: AppSpacing.md),
                Row(children: [Expanded(child: cards[2]), const SizedBox(width: AppSpacing.md), Expanded(child: cards[3])]),
              ]);
            },
          );
        },
      );
}
