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

  test('the employees feature does no date arithmetic to decide highlighting (AC-42, BR-8)', () {
    final violations = _violations(
      _dartFiles('lib/features/employees'),
      RegExp(r'DateTime\.now|\.difference\(|\.subtract\(|\.isBefore\(|\.isAfter\(|Duration\(days|yearsOfService\s*[<>]=?|365'),
    );
    expect(violations, isEmpty);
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
      for (final name in ['app_button', 'app_text_field', 'app_dropdown', 'app_search_field', 'app_card', 'app_dialog', 'app_status_chip', 'app_avatar', 'app_empty_state', 'app_loading_state', 'app_error_state', 'app_skeleton', 'responsive_scaffold', 'responsive_content', 'app_section_header']) {
        expect(File('lib/core/widgets/$name.dart').existsSync(), isTrue, reason: name);
      }
    });
  });
}
