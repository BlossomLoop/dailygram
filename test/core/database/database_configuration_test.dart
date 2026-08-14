import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/errors/app_failure.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  late Directory temporaryDirectory;
  late File databaseFile;

  setUp(() async {
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'dailygram-database-test-',
    );
    databaseFile = File('${temporaryDirectory.path}/dailygram.sqlite');
  });

  tearDown(() async {
    if (temporaryDirectory.existsSync()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  test('uses one stable production database name and busy timeout', () {
    expect(appDatabaseName, 'dailygram');
    expect(databaseBusyTimeout, const Duration(milliseconds: 3000));
  });

  test('file database enables foreign keys, WAL, and busy timeout', () async {
    final database = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    addTearDown(database.close);

    expect(await _pragmaInt(database, 'foreign_keys'), 1);
    expect(await _pragmaText(database, 'journal_mode'), 'wal');
    expect(await _mainDatabaseFile(database), isNotEmpty);
    expect(
      await _pragmaInt(database, 'busy_timeout'),
      databaseBusyTimeout.inMilliseconds,
    );
  });

  test('allows memory journal mode only with in-memory database evidence', () {
    expect(
      () =>
          ensureSupportedJournalMode(journalMode: 'delete', isInMemory: false),
      throwsA(
        isA<UnsupportedError>().having(
          (error) => error.message,
          'message',
          contains('WAL'),
        ),
      ),
    );
    expect(
      () =>
          ensureSupportedJournalMode(journalMode: 'memory', isInMemory: false),
      throwsA(isA<UnsupportedError>()),
    );
    expect(
      () => ensureSupportedJournalMode(journalMode: 'memory', isInMemory: true),
      returnsNormally,
    );
    expect(
      () => ensureSupportedJournalMode(journalMode: 'wal', isInMemory: false),
      returnsNormally,
    );
  });

  test(
    'real in-memory database reports empty main file and memory mode',
    () async {
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      expect(await _mainDatabaseFile(database), isEmpty);
      expect(await _pragmaText(database, 'journal_mode'), 'memory');
    },
  );

  test('opening the same file twice keeps bootstrap rows idempotent', () async {
    final first = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    expect(await _rowCount(first, 'schema_metadata'), 1);
    expect(await _rowCount(first, 'app_settings'), 6);
    expect(await _rowCount(first, 'reminder_runtime_state'), 1);
    await first.customStatement('''
      UPDATE app_settings
      SET value_json = '"dark"', updated_at_utc = 1
      WHERE "key" = 'theme_mode'
    ''');
    await first.close();

    final second = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    addTearDown(second.close);
    expect(await _rowCount(second, 'schema_metadata'), 1);
    expect(await _rowCount(second, 'app_settings'), 6);
    expect(await _rowCount(second, 'reminder_runtime_state'), 1);
    expect(
      await second
          .customSelect(
            'SELECT value_json FROM app_settings '
            "WHERE \"key\" = 'rollover_minute'",
          )
          .map((row) => row.read<String>('value_json'))
          .getSingle(),
      '0',
    );
    expect(
      await second
          .customSelect(
            'SELECT value_json FROM app_settings '
            "WHERE \"key\" = 'theme_mode'",
          )
          .map((row) => row.read<String>('value_json'))
          .getSingle(),
      '"dark"',
    );
  });

  test('rejects a future SQLite user_version instead of downgrading', () async {
    final current = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    await current.customSelect('SELECT 1').getSingle();
    await current.close();

    final future = AppDatabase(
      NativeDatabase(
        databaseFile,
        setup: (sqlite) {
          configureNativeDatabase(sqlite);
          sqlite.execute('PRAGMA user_version = 6');
        },
      ),
    );
    addTearDown(future.close);

    await expectLater(
      future.customSelect('SELECT 1').getSingle(),
      throwsA(
        isA<UnsupportedDatabaseVersionException>().having(
          (error) => error.message,
          'message',
          contains('newer than supported'),
        ),
      ),
    );
  });

  test('rejects an existing v5 database with missing metadata', () async {
    final current = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    await current.customStatement('DELETE FROM schema_metadata');
    await current.close();

    final reopened = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    await expectLater(
      reopened.customSelect('SELECT 1').getSingle(),
      throwsA(isA<UnsupportedDatabaseVersionException>()),
    );
    await reopened.close();

    final raw = sqlite.sqlite3.open(databaseFile.path);
    addTearDown(raw.close);
    expect(
      raw
          .select('SELECT COUNT(*) AS count FROM schema_metadata')
          .single['count'],
      0,
    );
  });

  test('rejects future metadata without modifying database contents', () async {
    final current = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    await current.customStatement(
      "DELETE FROM app_settings WHERE \"key\" = 'rollover_minute'",
    );
    await current.customStatement('PRAGMA ignore_check_constraints = ON');
    await current.customStatement(
      'UPDATE schema_metadata SET schema_version = 6 '
      'WHERE singleton_id = 1',
    );
    await current.customStatement('PRAGMA ignore_check_constraints = OFF');
    await current.close();

    final future = AppDatabase(
      NativeDatabase(databaseFile, setup: configureNativeDatabase),
    );
    await expectLater(
      future.customSelect('SELECT 1').getSingle(),
      throwsA(isA<UnsupportedDatabaseVersionException>()),
    );
    await future.close();

    final raw = sqlite.sqlite3.open(databaseFile.path);
    addTearDown(raw.close);
    expect(
      raw
          .select(
            "SELECT COUNT(*) AS count FROM app_settings "
            "WHERE \"key\" = 'rollover_minute'",
          )
          .single['count'],
      0,
    );
    expect(
      raw
          .select(
            'SELECT schema_version FROM schema_metadata WHERE singleton_id = 1',
          )
          .single['schema_version'],
      6,
    );
  });

  for (final metadataColumn in {'schema_version', 'minimum_reader_version'}) {
    test('rejects future $metadataColumn metadata', () async {
      final current = AppDatabase(
        NativeDatabase(databaseFile, setup: configureNativeDatabase),
      );
      await current.customSelect('SELECT 1').getSingle();
      await current.close();

      final future = AppDatabase(
        NativeDatabase(
          databaseFile,
          setup: (sqlite) {
            configureNativeDatabase(sqlite);
            sqlite.execute('PRAGMA ignore_check_constraints = ON');
            sqlite.execute(
              'UPDATE schema_metadata SET $metadataColumn = 6 '
              'WHERE singleton_id = 1',
            );
            sqlite.execute('PRAGMA ignore_check_constraints = OFF');
          },
        ),
      );
      addTearDown(future.close);

      await expectLater(
        future.customSelect('SELECT 1').getSingle(),
        throwsA(
          isA<UnsupportedDatabaseVersionException>().having(
            (error) => error.message,
            'message',
            contains('supports version 5'),
          ),
        ),
      );
    });
  }

  test('maps ordinary open failures with caller-localized safe text', () {
    final cause = StateError('database unavailable');

    final failure = mapDatabaseOpenFailure(
      cause,
      unsupportedVersionUserMessage: '请升级应用或使用兼容版本。',
      openFailedUserMessage: '无法打开本地数据。',
    );

    expect(failure, isA<StorageFailure>());
    expect(failure.code, 'database_open_failed');
    expect(failure.userMessage, '无法打开本地数据。');
    expect(failure.userMessage, isNot(contains('database unavailable')));
    expect(failure.cause, same(cause));
  });

  test('maps unsupported versions with upgrade guidance from the caller', () {
    final cause = UnsupportedDatabaseVersionException(
      'Database schema version 4 is not supported.',
    );

    final failure = mapDatabaseOpenFailure(
      cause,
      unsupportedVersionUserMessage: '请升级应用或使用兼容版本。',
      openFailedUserMessage: '无法打开本地数据。',
    );

    expect(failure, isA<StorageFailure>());
    expect(failure.code, 'database_version_unsupported');
    expect(failure.userMessage, '请升级应用或使用兼容版本。');
    expect(failure.userMessage, isNot(contains('schema version 4')));
    expect(failure.cause, same(cause));
  });
}

Future<int> _pragmaInt(AppDatabase database, String pragma) async {
  final row = await database.customSelect('PRAGMA $pragma').getSingle();
  return row.data.values.single as int;
}

Future<String> _pragmaText(AppDatabase database, String pragma) async {
  final row = await database.customSelect('PRAGMA $pragma').getSingle();
  return row.data.values.single as String;
}

Future<String> _mainDatabaseFile(AppDatabase database) async {
  final rows = await database.customSelect('PRAGMA database_list').get();
  return rows
      .singleWhere((row) => row.read<String>('name') == 'main')
      .read<String>('file');
}

Future<int> _rowCount(AppDatabase database, String table) async {
  final row = await database
      .customSelect('SELECT COUNT(*) AS count FROM "$table"')
      .getSingle();
  return row.read<int>('count');
}
