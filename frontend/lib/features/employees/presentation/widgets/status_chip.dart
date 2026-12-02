import 'package:flutter/material.dart';

import '../../../../core/theme/status_colors.dart';

/// FF-05: inactive employees show text + icon, not colour alone.
class InactiveChip extends StatelessWidget {
  const InactiveChip({super.key});

  @override
  Widget build(BuildContext context) {
    final color = context.statusColors.inactive;
    return Semantics(
      label: 'Inactive employee',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(border: Border.all(color: color), borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.pause_circle_outline, size: 14, color: color),
          const SizedBox(width: 4),
          Text('Inactive', style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}
