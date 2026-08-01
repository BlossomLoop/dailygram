import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generate_database_fixtures.dart' as fixture_tool;

void main() {
  late Directory temporaryDirectory;
  late String originalWorkingDirectory;

  setUp(() {
    temporaryDirectory = Directory.systemTemp.createTempSync(
      'dailygram-fixture-generator-test-',
    );
    originalWorkingDirectory = Directory.current.path;
    _copySnapshots(temporaryDirectory);
    Directory.current = temporaryDirectory.path;
  });

  tearDown(() {
    Directory.current = originalWorkingDirectory;
    if (temporaryDirectory.existsSync()) {
      temporaryDirectory.deleteSync(recursive: true);
    }
  });

  test('generation failure removes temporary database and sidecars', () {
    _appendInvalidStatement(File('test/drift/drift_schema_v1.json'));

    expect(() => fixture_tool.main(const []), throwsA(anything));

    _expectNoTemporaryDatabaseFiles('schema_v1.sqlite');
    expect(
      File('test/fixtures/database/schema_v1.sqlite').existsSync(),
      isFalse,
    );
  });

  test('normal generation and check mode leave no temporary files', () {
    fixture_tool.main(const []);
    final expectedBytes = {
      for (final name in _fixtureNames)
        name: File('test/fixtures/database/$name').readAsBytesSync(),
    };

    fixture_tool.main(const []);

    fixture_tool.main(const ['--check']);

    for (final name in _fixtureNames) {
      expect(
        File('test/fixtures/database/$name').readAsBytesSync(),
        expectedBytes[name],
      );
      _expectNoTemporaryDatabaseFiles(name);
      _expectNoBackupDatabaseFiles(name);
    }
  });

  test('replacement failure preserves the existing fixture', () {
    fixture_tool.main(const []);
    final existing = File('test/fixtures/database/schema_v1.sqlite');
    final existingBytes = existing.readAsBytesSync();
    var replacementAttempted = false;

    expect(
      () => fixture_tool.generateDatabaseFixtures(
        const [],
        replaceFixtureFile: (temporary, output) {
          replacementAttempted = true;
          expect(temporary.existsSync(), isTrue);
          expect(output.path, existing.path);
          if (output.existsSync()) {
            output.deleteSync();
          }
          throw const FileSystemException('Injected replacement failure');
        },
      ),
      throwsA(isA<FileSystemException>()),
    );

    expect(replacementAttempted, isTrue);
    expect(existing.existsSync(), isTrue);
    expect(existing.readAsBytesSync(), existingBytes);
    _expectNoTemporaryDatabaseFiles('schema_v1.sqlite');
    _expectNoBackupDatabaseFiles('schema_v1.sqlite');
  });
}

const _fixtureNames = [
  'schema_v1.sqlite',
  'schema_v2.sqlite',
  'future_schema.sqlite',
];

void _copySnapshots(Directory destination) {
  final driftDirectory = Directory('${destination.path}/test/drift')
    ..createSync(recursive: true);
  Directory(
    '${destination.path}/test/fixtures/database',
  ).createSync(recursive: true);
  for (final name in ['drift_schema_v1.json', 'drift_schema_v2.json']) {
    File('test/drift/$name').copySync('${driftDirectory.path}/$name');
  }
}

void _appendInvalidStatement(File snapshotFile) {
  final snapshot =
      jsonDecode(snapshotFile.readAsStringSync()) as Map<String, Object?>;
  (snapshot['fixed_sql']! as List<Object?>).add({
    'sql': [
      {'dialect': 'sqlite', 'sql': 'THIS IS NOT VALID SQLITE'},
    ],
  });
  snapshotFile.writeAsStringSync(jsonEncode(snapshot));
}

void _expectNoTemporaryDatabaseFiles(String fixtureName) {
  final base = 'test/fixtures/database/$fixtureName.tmp';
  for (final suffix in ['', '-journal', '-wal', '-shm']) {
    expect(File('$base$suffix').existsSync(), isFalse, reason: '$base$suffix');
  }
}

void _expectNoBackupDatabaseFiles(String fixtureName) {
  final base = 'test/fixtures/database/$fixtureName.backup';
  for (final suffix in ['', '-journal', '-wal', '-shm']) {
    expect(File('$base$suffix').existsSync(), isFalse, reason: '$base$suffix');
  }
}
