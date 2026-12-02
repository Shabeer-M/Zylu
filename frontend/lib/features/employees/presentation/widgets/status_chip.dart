import 'package:flutter/material.dart';

import '../../../../core/widgets/app_status_chip.dart';

/// FF-05: inactive employees show text and an icon, never colour alone.
class InactiveChip extends StatelessWidget {
  const InactiveChip({super.key});

  @override
  Widget build(BuildContext context) => const AppStatusChip(label: 'Inactive', icon: Icons.pause_circle_outline_rounded, tone: AppChipTone.neutral, semanticLabel: 'Inactive employee');
}

class ActiveChip extends StatelessWidget {
  const ActiveChip({super.key});

  @override
  Widget build(BuildContext context) => const AppStatusChip(label: 'Active', icon: Icons.check_circle_outline_rounded, tone: AppChipTone.success, semanticLabel: 'Active employee');
}
