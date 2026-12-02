import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zylu_ems/core/theme/app_colors.dart';
import 'package:zylu_ems/core/theme/app_theme.dart';
import 'package:zylu_ems/core/theme/breakpoints.dart';
import 'package:zylu_ems/core/theme/status_colors.dart';

double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('colour contrast (WCAG AA, 4.5:1 for text)', () {
    final pairs = <String, (Color, Color)>{
      'primary text on white': (AppColors.textPrimary, AppColors.background),
      'secondary text on white': (AppColors.textSecondary, AppColors.surface),
      'secondary text on the grey page background': (AppColors.textSecondary, AppColors.backgroundSecondary),
      'tertiary text / hints on white': (AppColors.textTertiary, AppColors.surface),
      'text on the primary button': (AppColors.textOnPrimary, AppColors.primary),
      'text on the hovered primary button': (AppColors.textOnPrimary, AppColors.primaryHover),
      'text on the danger button': (AppColors.textOnPrimary, AppColors.error),
      'active chip': (AppColors.activeForeground, AppColors.activeBackground),
      'long-service chip on its own tint': (AppColors.successText, AppColors.successSoft),
      'long-service text on a highlighted row': (AppColors.highlightForeground, AppColors.highlightBackground),
      'long-service text on a hovered highlighted row': (AppColors.highlightForeground, AppColors.highlightHover),
      'inactive chip': (AppColors.inactiveForeground, AppColors.inactiveBackground),
      'primary text on the soft primary tint': (AppColors.primaryPressed, AppColors.primarySoft),
      'error text on the soft error tint': (AppColors.errorText, AppColors.errorSoft),
      'warning text on the soft warning tint': (AppColors.warningText, AppColors.warningSoft),
      'text on a solid success chip': (AppColors.textOnPrimary, AppColors.successStrong),
      'text on a solid warning chip': (AppColors.textOnPrimary, AppColors.warningStrong),
      'link/label primary on white': (AppColors.primary, AppColors.surface),
      'error text on white': (AppColors.errorText, AppColors.surface),
    };

    for (final entry in pairs.entries) {
      test(entry.key, () => expect(contrast(entry.value.$1, entry.value.$2), greaterThanOrEqualTo(4.5)));
    }

    test('every avatar pair is readable', () {
      for (final (bg, fg) in AppColors.avatarPalette) {
        expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
      }
    });
  });

  group('AppTheme', () {
    final theme = AppTheme.light();

    test('is a white-first light theme built from the central palette', () {
      expect(theme.brightness, Brightness.light);
      expect(theme.colorScheme.surface, AppColors.surface);
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.colorScheme.error, AppColors.error);
      expect(theme.scaffoldBackgroundColor, AppColors.backgroundSecondary);
      expect(AppColors.background, const Color(0xFFFFFFFF));
    });

    test('provides the semantic status colours as a theme extension', () {
      final status = theme.extension<StatusColors>()!;
      expect(status.highlightBackground, AppColors.highlightBackground);
      expect(status.highlightIndicator, AppColors.highlightIndicator);
      expect(status.inactiveBackground, AppColors.inactiveBackground);
    });

    test('uses 48 dp tap targets and rounded inputs', () {
      expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
      expect(theme.inputDecorationTheme.border, isA<OutlineInputBorder>());
    });
  });

  group('breakpoints', () {
    test('window size classes switch at 600 and 1024 dp (FF-13, AC-46)', () {
      expect(Breakpoints.of(599.9), WindowSize.compact);
      expect(Breakpoints.of(600), WindowSize.medium);
      expect(Breakpoints.of(1023.9), WindowSize.medium);
      expect(Breakpoints.of(1024), WindowSize.expanded);
    });

    test('directory layout follows the width left for content', () {
      expect(ContentLayout.of(400), ContentLayout.list);
      expect(ContentLayout.of(600), ContentLayout.grid);
      expect(ContentLayout.of(859), ContentLayout.grid);
      expect(ContentLayout.of(860), ContentLayout.table);
    });
  });
}
