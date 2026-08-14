import 'package:drift/drift.dart';

class SchemaMetadata extends Table {
  IntColumn get singletonId => integer()();

  IntColumn get schemaVersion => integer()();

  IntColumn get minimumReaderVersion => integer()();

  IntColumn get migratedAtUtc => integer()();

  @override
  Set<Column<Object>> get primaryKey => {singletonId};

  @override
  List<String> get customConstraints => [
    'CHECK (singleton_id = 1)',
    'CHECK (schema_version = 5)',
    'CHECK (minimum_reader_version = 5)',
    'CHECK (migrated_at_utc >= 0)',
  ];

  @override
  String get tableName => 'schema_metadata';
}
