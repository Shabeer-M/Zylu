import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// The outlined refresh icon button used in page headers.
class AppRefreshButton extends StatelessWidget {
  const AppRefreshButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.outlined(
        tooltip: 'Refresh',
        icon: const Icon(Icons.refresh_rounded),
        style: IconButton.styleFrom(side: const BorderSide(color: AppColors.border), backgroundColor: AppColors.surface),
        onPressed: onPressed,
      );
}
