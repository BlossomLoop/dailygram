import 'dart:convert';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'generated/schema.dart';
import 'generated/schema_v1.dart' as v1;

void main() {
  test('v1 snapshot matches the current database schema', () async {
    final verifier = SchemaVerifier(GeneratedHelper());
    final schema = await verifier.schemaAt(1);
    addTearDown(schema.close);
    final fixture = v1.DatabaseAtV1(schema.newConnection());
    await fixture.customStatement('''
        INSERT INTO schema_metadata
          (singleton_id, schema_version, minimum_reader_version,
           migrated_at_utc)
        VALUES (1, 1, 1, 1)
      ''');
    await fixture.close();

    final database = AppDatabase(schema.newConnection());
    addTearDown(database.close);

    await verifier.migrateAndValidate(
      database,
      1,
      options: const ValidationOptions(validateDropped: true),
    );
  });

  test('v1 snapshot records the complete first formal schema', () async {
    final snapshot =
        jsonDecode(await File('test/drift/drift_schema_v1.json').readAsString())
            as Map<String, Object?>;

    expect(GeneratedHelper.versions, [1]);
    expect((snapshot['_meta']! as Map<String, Object?>)['version'], '1.3.0');
    final entities = snapshot['entities']! as List<Object?>;
    final names = entities
        .cast<Map<String, Object?>>()
        .map(
          (entity) =>
              (entity['data']! as Map<String, Object?>)['name'] as String,
        )
        .toSet();
    expect(
      names,
      containsAll({
        'habits',
        'habit_schedule_versions',
        'habit_records',
        'habit_record_operations',
        'habit_pauses',
        'app_settings',
        'widget_bindings',
        'schema_metadata',
      }),
    );
  });
}
