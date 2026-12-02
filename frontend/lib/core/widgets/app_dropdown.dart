import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'app_text_field.dart';

/// A labelled dropdown that matches [AppTextField]. With [inlineLabel] the label floats inside
/// the control instead (compact filter bars).
class AppDropdown<T> extends StatelessWidget {
  const AppDropdown({
    super.key,
    required this.label,
    required this.items,
    required this.onChanged,
    this.value,
    this.hint,
    this.isRequired = false,
    this.validator,
    this.errorText,
    this.inlineLabel = false,
    this.prefixIcon,
  });

  final String label;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final T? value;
  final String? hint;
  final bool isRequired;
  final FormFieldValidator<T>? validator;
  final String? errorText;
  final bool inlineLabel;
  final IconData? prefixIcon;

  @override
  Widget build(BuildContext context) {
    final field = DropdownButtonFormField<T>(
      initialValue: value,
      items: items,
      onChanged: onChanged,
      validator: validator,
      isExpanded: true,
      borderRadius: AppRadius.mdAll,
      dropdownColor: AppColors.surface,
      menuMaxHeight: 360,
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textTertiary),
      decoration: InputDecoration(
        labelText: inlineLabel ? label : null,
        hintText: hint,
        errorText: errorText,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
        fillColor: onChanged == null ? AppColors.surfaceMuted : AppColors.surface,
        contentPadding: inlineLabel ? const EdgeInsets.symmetric(horizontal: AppSpacing.md + 2, vertical: AppSpacing.sm + 2) : null,
      ),
    );
    if (inlineLabel) return field;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FieldLabel(label: label, isRequired: isRequired),
          const SizedBox(height: AppSpacing.sm - 2),
          field,
        ],
      ),
    );
  }
}
