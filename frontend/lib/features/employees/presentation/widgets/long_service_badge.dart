import 'package:flutter/material.dart';

import '../../../../core/theme/status_colors.dart';

/// FF-04: the non-colour indicator for highlighted employees.
class LongServiceBadge extends StatelessWidget {
  const LongServiceBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.statusColors;
    return Semantics(
      label: 'Long-service employee, more than five years',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: colors.highlightBorder,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.workspace_premium, size: 14, color: Colors.white),
          SizedBox(width: 4),
          Text('More than 5 years', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}
