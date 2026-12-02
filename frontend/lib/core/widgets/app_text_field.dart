import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';

/// A labelled text field. The label sits above the field (never floating inside it), required
/// fields carry an asterisk, and a server-side [errorText] can be forced on the field.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.isRequired = false,
    this.validator,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.obscureText = false,
    this.enabled = true,
    this.errorText,
    this.helperText,
    this.onChanged,
    this.onFieldSubmitted,
    this.textInputAction,
    this.autofillHints,
    this.prefixIcon,
    this.suffix,
    this.autofocus = false,
    this.focusNode,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final bool isRequired;
  final FormFieldValidator<String>? validator;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;
  final bool obscureText;
  final bool enabled;
  final String? errorText;
  final String? helperText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onFieldSubmitted;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final IconData? prefixIcon;
  final Widget? suffix;
  final bool autofocus;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FieldLabel(label: label, isRequired: isRequired),
            const SizedBox(height: AppSpacing.sm - 2),
            TextFormField(
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              autofocus: autofocus,
              obscureText: obscureText,
              keyboardType: keyboardType,
              textCapitalization: textCapitalization,
              inputFormatters: inputFormatters,
              autofillHints: autofillHints,
              textInputAction: textInputAction,
              forceErrorText: errorText,
              onChanged: onChanged,
              onFieldSubmitted: onFieldSubmitted,
              validator: validator,
              style: AppTypography.bodyLarge,
              decoration: InputDecoration(
                hintText: hint,
                helperText: helperText,
                prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
                suffixIcon: suffix,
                fillColor: enabled ? AppColors.surface : AppColors.surfaceMuted,
              ),
            ),
          ],
        ),
      );
}

/// The caption above a form control, with the required-field asterisk.
class FieldLabel extends StatelessWidget {
  const FieldLabel({super.key, required this.label, this.isRequired = false});

  final String label;
  final bool isRequired;

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(text: label, children: [
          if (isRequired) const TextSpan(text: ' *', style: TextStyle(color: AppColors.error)),
        ]),
        style: AppTypography.label.copyWith(color: AppColors.textPrimary),
      );
}
