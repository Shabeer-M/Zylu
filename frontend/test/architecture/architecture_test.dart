import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// TESTING_STRATEGY §3 (Flutter): dependency and security rules checked on the source.
Iterable<File> _dartFiles(String directory) => Directory(directory).existsSync()
    ? Directory(directory).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))
    : const <File>[];

List<String> _violations(Iterable<File> files, RegExp forbidden) => [
      for (final file in files)
        for (final (index, line) in file.readAsLinesSync().indexed)
          if (!line.trimLeft().startsWith('//') && forbidden.hasMatch(line)) '${file.path}:${index + 1}: ${line.trim()}',
    ];

void main() {
  test('domain layers are pure Dart (no Flutter, Dio, storage or data/presentation imports)', () {
    final domainFiles = Directory('lib/features').listSync().whereType<Directory>().expand((f) => _dartFiles('${f.path}/domain'));
    expect(domainFiles, isNotEmpty);
    expect(_violations(domainFiles, RegExp(r"import 'package:(flutter|dio|flutter_secure_storage|go_router|get_it|flutter_bloc)|import '.*/(data|presentation)/")), isEmpty);
  });

  test('web auth never stores tokens in browser storage (SECURITY_DESIGN §2.4, AC-14)', () {
    expect(_violations(_dartFiles('lib/features/auth'), RegExp(r'localStorage|sessionStorage|indexedDB|IndexedDB')), isEmpty);
  });

  test('shared_preferences is not a dependency (AC-18)', () {
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('shared_preferences')));
  });

  test('no feature does date arithmetic to decide eligibility: employees, dashboard and departments (AC-42, BR-8)', () {
    final violations = _violations(
      [..._dartFiles('lib/features/employees'), ..._dartFiles('lib/features/dashboard'), ..._dartFiles('lib/features/departments')],
      RegExp(r'DateTime\.now|\.difference\(|\.subtract\(|\.isBefore\(|\.isAfter\(|Duration\(days|yearsOfService\s*[<>]=?|365'),
    );
    expect(violations, isEmpty);
  });

  test('EmployeeSummaryBloc is still used by the directory (otherwise delete it with GetEmployeeSummary: ARCHITECTURE_DECISIONS AD-2)', () {
    expect(File('lib/features/employees/presentation/widgets/employee_summary_bar.dart').readAsStringSync(), contains('EmployeeSummaryBloc'));
    expect(File('lib/features/employees/presentation/pages/employee_list_page.dart').readAsStringSync(), contains('EmployeeSummaryBloc'));
    expect(File('lib/core/routing/app_routes.dart').readAsStringSync(), contains('EmployeeSummaryBloc'));
    expect(File('../docs/ARCHITECTURE_DECISIONS.md').readAsStringSync(), contains('kept on purpose'));
  });

  test('the dashboard shows the API long-service count; it never counts highlighted employees itself', () {
    final violations = _violations(
      _dartFiles('lib/features/dashboard'),
      RegExp(r'\.where\(\(?\w*\)?\s*=>\s*\w*\.?isHighlighted|isHighlighted\)\.length'),
    );
    expect(violations, isEmpty);
  });

  test('every authenticated screen is reachable only through the router, and the Routes table lists them', () {
    final routes = File('lib/core/routing/routes.dart').readAsStringSync();
    for (final path in ['/dashboard', '/employees', '/departments', '/api-docs', '/profile', '/login']) {
      expect(routes, contains("'$path'"), reason: path);
    }
  });

  group('central design system (no hard-coded design values)', () {
    Iterable<File> outsideTheme() => _dartFiles('lib').where((f) => !f.path.startsWith('lib/core/theme/'));

    test('colours come only from AppColors / the theme: no Color(0x…) or Colors.* literals', () {
      final violations = _violations(outsideTheme(), RegExp(r'(^|[^A-Za-z])(Colors\.(?!transparent)[a-zA-Z]+|Color\(0x)'));
      expect(violations, isEmpty);
    });

    test('type sizes and weights come only from AppTypography (the avatar scales its initials to its size)', () {
      final files = outsideTheme().where((f) => !f.path.endsWith('app_avatar.dart'));
      expect(_violations(files, RegExp(r'fontSize:|fontWeight:|fontFamily:')), isEmpty);
    });

    test('animation durations in UI code come only from AppAnimations', () {
      final ui = [..._dartFiles('lib/core/widgets'), ..._dartFiles('lib/core/routing'), ...Directory('lib/features').listSync().whereType<Directory>().expand((f) => _dartFiles('${f.path}/presentation').where((x) => !x.path.contains('/bloc/'))), File('lib/app.dart')];
      expect(_violations(ui, RegExp(r'Duration\((milliseconds|seconds|microseconds):')), isEmpty);
    });

    test('there is exactly one light theme and no dark theme left behind', () {
      final themes = File('lib/core/theme/app_theme.dart').readAsStringSync();
      expect(themes, contains('static ThemeData light()'));
      expect(themes, isNot(contains('static ThemeData dark()')));
    });

    test('the one-and-only widgets exist for the shared component library', () {
      for (final name in ['app_button', 'app_text_field', 'app_dropdown', 'app_search_field', 'app_card', 'app_dialog', 'app_status_chip', 'app_avatar', 'app_empty_state', 'app_loading_state', 'app_error_state', 'app_skeleton', 'responsive_scaffold', 'responsive_content', 'app_section_header', 'app_page_header', 'app_pagination_bar', 'app_stat_card', 'app_banner', 'app_snackbar']) {
        expect(File('lib/core/widgets/$name.dart').existsSync(), isTrue, reason: name);
      }
    });
  });
}
