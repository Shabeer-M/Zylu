import 'package:flutter/widgets.dart';

import 'app_colors.dart';

/// Soft, cheap shadows (no large blurs, so lists stay smooth).
abstract final class AppShadows {
  static final List<BoxShadow> none = <BoxShadow>[];

  static final List<BoxShadow> subtle = [
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.04), blurRadius: 2, offset: const Offset(0, 1)),
  ];

  static final List<BoxShadow> card = [
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.04), blurRadius: 3, offset: const Offset(0, 1)),
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
  ];

  static final List<BoxShadow> hover = [
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.05), blurRadius: 4, offset: const Offset(0, 2)),
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.07), blurRadius: 18, offset: const Offset(0, 8)),
  ];

  static final List<BoxShadow> overlay = [
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, 4)),
    BoxShadow(color: AppColors.shadow.withValues(alpha: 0.12), blurRadius: 36, offset: const Offset(0, 16)),
  ];
}
