import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Initials on a soft tinted circle. The tint is chosen from [seed] so a person always gets the
/// same colour. Decorative: the name is always shown beside it.
class AppAvatar extends StatelessWidget {
  const AppAvatar({super.key, required this.name, required this.seed, this.size = 44});

  final String name;
  final int seed;
  final double size;

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = AppColors.avatarPalette[seed.abs() % AppColors.avatarPalette.length];
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        child: Text(_initials, style: AppTypography.cardTitle.copyWith(color: fg, fontSize: size * 0.36, letterSpacing: 0.2)),
      ),
    );
  }
}
