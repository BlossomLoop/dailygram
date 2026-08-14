import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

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

  test('future fixture generation never bypasses check constraints', () {
    final source = File(
      '$originalWorkingDirectory/tool/generate_database_fixtures.dart',
    ).readAsStringSync();

    expect(source, isNot(contains('PRAGMA ignore_check_constraints')));
  });

  test('generated future fixture is an internally consistent v6 database', () {
    fixture_tool.main(const []);

    final fixture = sqlite.sqlite3.open(
      'test/fixtures/database/future_schema.sqlite',
    );
    try {
      expect(fixture.select('PRAGMA user_version').single.values.single, 6);
      expect(
        fixture.select('''
          SELECT schema_version, minimum_reader_version
          FROM schema_metadata
          WHERE singleton_id = 1
        ''').single,
        containsPair('schema_version', 6),
      );
      expect(
        fixture.select('''
          SELECT schema_version, minimum_reader_version
          FROM schema_metadata
          WHERE singleton_id = 1
        ''').single,
        containsPair('minimum_reader_version', 6),
      );
      expect(
        fixture
            .select('PRAGMA integrity_check')
            .map((row) => row.values.single)
            .toList(),
        ['ok'],
      );
      fixture.execute(
        'UPDATE reminder_runtime_state SET last_error_code = ? '
        'WHERE singleton_id = 1',
        ['reconcile_retry'],
      );
      for (final code in [
        'alarm.blocked-1',
        'has space',
        'has\nnewline',
        '自由文本',
        '',
      ]) {
        expect(
          () => fixture.execute(
            'UPDATE reminder_runtime_state SET last_error_code = ? '
            'WHERE singleton_id = 1',
            [code],
          ),
          throwsA(anything),
          reason: code,
        );
      }
    } finally {
      fixture.close();
    }
  });

  for (var failurePosition = 1; failurePosition <= 6; failurePosition++) {
    test(
      'replacement failure at position $failurePosition restores fixture set',
      () {
        fixture_tool.main(const []);
        for (var index = 0; index < _fixtureNames.length; index++) {
          File(
            'test/fixtures/database/${_fixtureNames[index]}',
          ).writeAsBytesSync([index + 1], mode: FileMode.append);
        }
        File('test/fixtures/database/schema_v2.sqlite').deleteSync();
        final originals = {
          for (final name in _fixtureNames)
            name: File('test/fixtures/database/$name').existsSync()
                ? File('test/fixtures/database/$name').readAsBytesSync()
                : null,
        };
        var replacementCount = 0;

        expect(
          () => fixture_tool.generateDatabaseFixtures(
            const [],
            replaceFixtureFile: (temporary, output) {
              replacementCount++;
              if (replacementCount == failurePosition) {
                if (output.existsSync()) {
                  output.deleteSync();
                }
                throw const FileSystemException('Injected replacement failure');
              }
              temporary.renameSync(output.path);
            },
          ),
          throwsA(isA<FileSystemException>()),
        );

        expect(replacementCount, failurePosition);
        for (final name in _fixtureNames) {
          final fixture = File('test/fixtures/database/$name');
          final original = originals[name];
          expect(fixture.existsSync(), original != null, reason: name);
          if (original != null) {
            expect(fixture.readAsBytesSync(), original, reason: name);
          }
          _expectNoTemporaryDatabaseFiles(name);
          _expectNoBackupDatabaseFiles(name);
        }
        expect(
          Directory('test/fixtures/database').listSync().whereType<Directory>(),
          isEmpty,
        );
      },
    );
  }

  for (var failurePosition = 1; failurePosition <= 6; failurePosition++) {
    test(
      'backup rename failure at position $failurePosition preserves fixture set',
      () {
        fixture_tool.main(const []);
        for (var index = 0; index < _fixtureNames.length; index++) {
          File(
            'test/fixtures/database/${_fixtureNames[index]}',
          ).writeAsBytesSync([index + 11], mode: FileMode.append);
        }
        final originals = {
          for (final name in _fixtureNames)
            name: File('test/fixtures/database/$name').readAsBytesSync(),
        };
        var backupCount = 0;

        expect(
          () => fixture_tool.generateDatabaseFixtures(
            const [],
            backupFixtureFile: (output, backup) {
              backupCount++;
              if (backupCount == failurePosition) {
                throw const FileSystemException(
                  'Injected backup rename failure',
                );
              }
              output.renameSync(backup.path);
            },
          ),
          throwsA(isA<FileSystemException>()),
        );
        expect(backupCount, failurePosition);

        for (final name in _fixtureNames) {
          final fixture = File('test/fixtures/database/$name');
          expect(fixture.existsSync(), isTrue, reason: name);
          expect(fixture.readAsBytesSync(), originals[name], reason: name);
          _expectNoTemporaryDatabaseFiles(name);
          _expectNoBackupDatabaseFiles(name);
        }
        expect(
          Directory('test/fixtures/database').listSync().whereType<Directory>(),
          isEmpty,
        );
      },
    );
  }
}

const _fixtureNames = [
  'schema_v1.sqlite',
  'schema_v2.sqlite',
  'schema_v3.sqlite',
  'schema_v4.sqlite',
  'schema_v5.sqlite',
  'future_schema.sqlite',
];

void _copySnapshots(Directory destination) {
  final driftDirectory = Directory('${destination.path}/test/drift')
    ..createSync(recursive: true);
  Directory(
    '${destination.path}/test/fixtures/database',
  ).createSync(recursive: true);
  for (final name in [
    'drift_schema_v1.json',
    'drift_schema_v2.json',
    'drift_schema_v3.json',
    'drift_schema_v4.json',
    'drift_schema_v5.json',
  ]) {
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
