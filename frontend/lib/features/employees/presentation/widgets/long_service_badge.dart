import 'package:flutter/material.dart';

import '../../../../core/widgets/app_status_chip.dart';

/// FF-04: the non-colour indicator for highlighted employees. Shown only when the API says
/// `is_highlighted`.
class LongServiceBadge extends StatelessWidget {
  const LongServiceBadge({super.key});

  @override
  Widget build(BuildContext context) => const AppStatusChip(
        label: 'More than 5 years',
        icon: Icons.workspace_premium_rounded,
        tone: AppChipTone.success,
        semanticLabel: 'Long-service employee, more than five years',
      );
}
