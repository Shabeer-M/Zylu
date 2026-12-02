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
}
