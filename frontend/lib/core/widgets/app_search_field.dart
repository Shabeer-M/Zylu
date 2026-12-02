import 'package:flutter/material.dart';

import '../theme/app_animations.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// The directory's search box: leading icon, animated clear button, search keyboard action.
class AppSearchField extends StatelessWidget {
  const AppSearchField({super.key, required this.controller, required this.onChanged, this.hint = 'Search', this.onCleared});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hint;
  final VoidCallback? onCleared;

  @override
  Widget build(BuildContext context) => Semantics(
        textField: true,
        label: hint,
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          style: AppTypography.bodyLarge,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Icon(Icons.search_rounded, size: 22),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => AnimatedSwitcher(
                duration: AppAnimations.of(context, AppAnimations.fast),
                child: value.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        key: const ValueKey('clear'),
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded, size: 20),
                        color: AppColors.textTertiary,
                        onPressed: () {
                          controller.clear();
                          onChanged('');
                          onCleared?.call();
                        },
                      ),
              ),
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          ),
        ),
      );
}
