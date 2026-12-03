import 'package:flutter/material.dart';

import 'app_animations.dart';
import 'app_colors.dart';
import 'app_radius.dart';
import 'app_shadows.dart';
import 'app_spacing.dart';
import 'app_typography.dart';
import 'status_colors.dart';

/// The one application theme: white-first, minimal, with shared component styling so screens
/// compose widgets instead of restyling them.
abstract final class AppTheme {
  static ThemeData light() {
    const scheme = ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: AppColors.textOnPrimary,
      primaryContainer: AppColors.primarySoft,
      onPrimaryContainer: AppColors.primaryPressed,
      secondary: AppColors.primary,
      onSecondary: AppColors.textOnPrimary,
      secondaryContainer: AppColors.primarySoft,
      onSecondaryContainer: AppColors.primaryPressed,
      tertiary: AppColors.success,
      onTertiary: AppColors.textOnPrimary,
      tertiaryContainer: AppColors.successSoft,
      onTertiaryContainer: AppColors.successText,
      error: AppColors.error,
      onError: AppColors.textOnPrimary,
      errorContainer: AppColors.errorSoft,
      onErrorContainer: AppColors.errorText,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLowest: AppColors.background,
      surfaceContainerLow: AppColors.surfaceMuted,
      surfaceContainer: AppColors.backgroundSecondary,
      surfaceContainerHigh: AppColors.backgroundSecondary,
      surfaceContainerHighest: AppColors.surfaceHover,
      outline: AppColors.borderStrong,
      outlineVariant: AppColors.border,
      shadow: AppColors.shadow,
      scrim: AppColors.scrim,
    );

    final textTheme = AppTypography.textTheme;

    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(borderRadius: AppRadius.mdAll, borderSide: BorderSide(color: color, width: width));

    final buttonShape = WidgetStatePropertyAll<OutlinedBorder>(RoundedRectangleBorder(borderRadius: AppRadius.mdAll));
    const buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(EdgeInsets.symmetric(horizontal: AppSpacing.lg + 2, vertical: AppSpacing.md));
    const buttonMinimum = WidgetStatePropertyAll<Size>(Size(64, AppSpacing.controlHeight));

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.backgroundSecondary,
      canvasColor: AppColors.surface,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      fontFamily: AppTypography.fontFamily,
      fontFamilyFallback: AppTypography.fontFamilyFallback,
      extensions: const [StatusColors.standard],
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      splashFactory: InkRipple.splashFactory,
      splashColor: AppColors.primary.withValues(alpha: 0.06),
      highlightColor: Colors.transparent,
      hoverColor: AppColors.surfaceHover,
      focusColor: AppColors.focusRing,
      dividerColor: AppColors.divider,
      dividerTheme: const DividerThemeData(color: AppColors.divider, thickness: 1, space: 1),
      appBarTheme: AppBarThemeData(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: AppTypography.sectionTitle,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll, side: const BorderSide(color: AppColors.border)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md + 2),
        border: border(AppColors.border),
        enabledBorder: border(AppColors.border),
        focusedBorder: border(AppColors.primary, 1.6),
        errorBorder: border(AppColors.error),
        focusedErrorBorder: border(AppColors.error, 1.6),
        disabledBorder: border(AppColors.divider),
        hintStyle: AppTypography.body.copyWith(color: AppColors.textTertiary),
        labelStyle: AppTypography.body.copyWith(color: AppColors.textSecondary),
        floatingLabelStyle: AppTypography.label.copyWith(color: AppColors.textSecondary),
        errorStyle: AppTypography.caption.copyWith(color: AppColors.errorText),
        helperStyle: AppTypography.caption,
        prefixIconColor: AppColors.textTertiary,
        suffixIconColor: AppColors.textTertiary,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(minimumSize: buttonMinimum, padding: buttonPadding, shape: buttonShape, elevation: const WidgetStatePropertyAll(0), textStyle: WidgetStatePropertyAll(AppTypography.button), animationDuration: AppAnimations.fast),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(minimumSize: buttonMinimum, padding: buttonPadding, shape: buttonShape, elevation: const WidgetStatePropertyAll(0), textStyle: WidgetStatePropertyAll(AppTypography.button), animationDuration: AppAnimations.fast),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(minimumSize: buttonMinimum, padding: buttonPadding, shape: buttonShape, textStyle: WidgetStatePropertyAll(AppTypography.button), animationDuration: AppAnimations.fast),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(AppSpacing.touchTarget, AppSpacing.touchTarget)),
          shape: buttonShape,
          foregroundColor: const WidgetStatePropertyAll(AppColors.textSecondary),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: buttonShape,
          minimumSize: buttonMinimum,
          textStyle: WidgetStatePropertyAll(AppTypography.button),
          side: const WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
          backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primarySoft : AppColors.surface),
          foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        side: const BorderSide(color: AppColors.borderStrong, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primary : Colors.transparent),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(AppColors.surface),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppColors.primary : AppColors.borderStrong),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.primarySoft,
        side: const BorderSide(color: AppColors.border),
        shape: const StadiumBorder(),
        labelStyle: AppTypography.label,
        iconTheme: const IconThemeData(size: 18, color: AppColors.textSecondary),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 3,
        hoverElevation: 5,
        focusElevation: 4,
        highlightElevation: 2,
        extendedTextStyle: AppTypography.button,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xlAll),
        titleTextStyle: AppTypography.sectionTitle,
        contentTextStyle: AppTypography.secondary,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primarySoft,
        height: 64,
        labelPadding: EdgeInsets.zero,
        // Labels stay one short line, even with large system text.
        labelTextStyle: WidgetStateProperty.resolveWith((states) => AppTypography.label.copyWith(
              color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary,
              overflow: TextOverflow.ellipsis,
            )),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(size: 22, color: states.contains(WidgetState.selected) ? AppColors.primary : AppColors.textSecondary)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: AppColors.surface,
        modalBarrierColor: AppColors.scrim,
        showDragHandle: true,
        dragHandleColor: AppColors.borderStrong,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        contentTextStyle: AppTypography.body.copyWith(color: AppColors.textOnPrimary),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
        elevation: 0,
        actionTextColor: AppColors.primarySoft,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shadowColor: AppColors.shadow.withValues(alpha: 0.18),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll, side: const BorderSide(color: AppColors.border)),
        textStyle: AppTypography.body,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: AppColors.textPrimary, borderRadius: AppRadius.smAll),
        textStyle: AppTypography.caption.copyWith(color: AppColors.textOnPrimary),
        waitDuration: const Duration(milliseconds: 500),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: AppColors.textSecondary,
        titleTextStyle: AppTypography.bodyStrong,
        subtitleTextStyle: AppTypography.secondary,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.mdAll),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.primary, linearTrackColor: AppColors.primarySoft, circularTrackColor: AppColors.primarySoft),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.xlAll),
        headerBackgroundColor: AppColors.surface,
        headerForegroundColor: AppColors.textPrimary,
        todayBorder: const BorderSide(color: AppColors.primary),
        dayStyle: AppTypography.body,
      ),
      textSelectionTheme: TextSelectionThemeData(cursorColor: AppColors.primary, selectionColor: AppColors.primary.withValues(alpha: 0.18), selectionHandleColor: AppColors.primary),
      scrollbarTheme: ScrollbarThemeData(thumbColor: WidgetStatePropertyAll(AppColors.borderStrong.withValues(alpha: 0.8)), radius: const Radius.circular(AppRadius.pill), thickness: const WidgetStatePropertyAll(6)),
    );
  }

  /// Subtle elevation used by raised surfaces that are not [Card]s.
  static List<BoxShadow> get raised => AppShadows.card;
}
