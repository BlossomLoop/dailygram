import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/database/tables/app_settings_table.dart';
import 'package:dailygram/core/database/tables/habit_pauses_table.dart';
import 'package:dailygram/core/database/tables/habit_record_operations_table.dart';
import 'package:dailygram/core/database/tables/habit_records_table.dart';
import 'package:dailygram/core/database/tables/habit_schedule_versions_table.dart';
import 'package:dailygram/core/database/tables/habits_table.dart';
import 'package:dailygram/core/database/tables/schema_metadata_table.dart';
import 'package:dailygram/core/database/tables/widget_bindings_table.dart';
import 'package:drift/drift.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Habits,
    HabitScheduleVersions,
    HabitRecords,
    HabitRecordOperations,
    HabitPauses,
    AppSettings,
    WidgetBindings,
    SchemaMetadata,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  AppDatabase.production() : super(openProductionDatabaseConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (migrator) async {
      await migrator.createAll();
    },
    onUpgrade: (migrator, from, to) async {
      if (from > schemaVersion || to > schemaVersion) {
        throw UnsupportedDatabaseVersionException(
          'Database schema version $from is newer than supported version '
          '$schemaVersion.',
        );
      }
      if (from == 1 && to == 2) {
        await transaction(() async {
          final metadataRows = await _readMetadataRows();
          _validateMetadataRows(metadataRows);
          await migrator.alterTable(TableMigration(appSettings));
          await migrator.alterTable(
            TableMigration(
              schemaMetadata,
              columnTransformer: {
                schemaMetadata.schemaVersion: const Constant(2),
              },
            ),
          );
          await customStatement(
            'UPDATE schema_metadata SET schema_version = 2, '
            'minimum_reader_version = 1, migrated_at_utc = ? '
            'WHERE singleton_id = 1',
            [DateTime.now().toUtc().millisecondsSinceEpoch],
          );
        });
        return;
      }
      throw UnsupportedDatabaseVersionException(
        'No migration path exists from schema version $from to $to.',
      );
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement(
        'PRAGMA busy_timeout = ${databaseBusyTimeout.inMilliseconds}',
      );

      final now = DateTime.now().toUtc().millisecondsSinceEpoch;
      if (details.wasCreated) {
        await customStatement(
          '''
          INSERT OR IGNORE INTO schema_metadata
            (singleton_id, schema_version, minimum_reader_version,
             migrated_at_utc)
          VALUES (1, 2, 1, ?)
        ''',
          [now],
        );
      }

      _validateMetadataRows(await _readMetadataRows());

      await customStatement('PRAGMA journal_mode = WAL');
      final journalModeRow = await customSelect(
        'PRAGMA journal_mode',
      ).getSingle();
      final databaseList = await customSelect('PRAGMA database_list').get();
      final mainDatabase = databaseList.singleWhere(
        (row) => row.read<String>('name') == 'main',
      );
      ensureSupportedJournalMode(
        journalMode: journalModeRow.data.values.single as String,
        isInMemory: mainDatabase.read<String>('file').isEmpty,
      );

      await customStatement(
        '''
          INSERT OR IGNORE INTO app_settings
            ("key", value_json, updated_at_utc)
          VALUES ('rollover_minute', '0', ?)
        ''',
        [now],
      );
      await customStatement(
        '''
          INSERT OR IGNORE INTO app_settings
            ("key", value_json, updated_at_utc)
          VALUES ('theme_mode', '"system"', ?)
        ''',
        [now],
      );
      await customStatement(
        '''
          INSERT OR IGNORE INTO app_settings
            ("key", value_json, updated_at_utc)
          VALUES ('onboarding_complete', 'false', ?)
        ''',
        [now],
      );
    },
  );

  Future<List<QueryRow>> _readMetadataRows() {
    return customSelect('''
      SELECT singleton_id, schema_version, minimum_reader_version
      FROM schema_metadata
    ''').get();
  }

  void _validateMetadataRows(List<QueryRow> metadataRows) {
    if (metadataRows.isEmpty) {
      throw UnsupportedDatabaseVersionException(
        'Existing database is missing its schema metadata.',
      );
    }
    if (metadataRows.length != 1 ||
        metadataRows.single.read<int>('singleton_id') != 1) {
      throw UnsupportedDatabaseVersionException(
        'Database schema metadata must contain exactly one row with '
        'singleton_id 1.',
      );
    }
    final metadata = metadataRows.single;
    final persistedVersion = metadata.read<int>('schema_version');
    final minimumReaderVersion = metadata.read<int>('minimum_reader_version');
    if (persistedVersion < 1 ||
        minimumReaderVersion < 1 ||
        minimumReaderVersion > persistedVersion) {
      throw UnsupportedDatabaseVersionException(
        'Database metadata contains invalid schema versions: '
        'schema version $persistedVersion and minimum reader version '
        '$minimumReaderVersion, but this app supports version '
        '$schemaVersion.',
      );
    }
    if (persistedVersion > schemaVersion ||
        minimumReaderVersion > schemaVersion) {
      throw UnsupportedDatabaseVersionException(
        'Database metadata requires schema version $persistedVersion '
        'and minimum reader version $minimumReaderVersion, but this app '
        'supports version $schemaVersion.',
      );
    }
  }
}
