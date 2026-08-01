import 'dart:convert';
import 'dart:io';

import 'package:dailygram/core/database/app_database.dart';
import 'package:dailygram/core/database/database_connection.dart';
import 'package:dailygram/core/database/database_contract.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;

void main() {
  late Map<String, Object?> v1Contract;
  late Map<String, Object?> contract;
  late AppDatabase database;

  setUpAll(() {
    v1Contract = _decodeStrictJson(
      File('docs/contracts/database-contract-v1.json').readAsStringSync(),
    );
    contract = _decodeStrictJson(
      File('docs/contracts/database-contract-v2.json').readAsStringSync(),
    );
    _validateContractShape(v1Contract);
    _validateContractShape(contract);
  });

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await database.close();
  });

  test(
    'top-level contract matches Dart and database runtime constants',
    () async {
      expect(v1Contract['contractVersion'], databaseContractV1Version);
      expect(v1Contract['schemaVersion'], databaseContractV1SchemaVersion);
      expect(
        v1Contract['minimumReaderVersion'],
        databaseContractV1MinimumReaderVersion,
      );
      expect(contract['contractVersion'], databaseContractVersion);
      expect(contract['schemaVersion'], databaseContractSchemaVersion);
      expect(
        contract['minimumReaderVersion'],
        databaseContractMinimumReaderVersion,
      );
      expect(
        contract['metadataSingletonId'],
        databaseContractMetadataSingletonId,
      );
      expect(contract['databaseName'], databaseContractDatabaseName);
      expect(contract['databaseName'], appDatabaseName);
      expect(contract['databaseFileName'], databaseContractFileName);
      expect(contract['databaseFileName'], '$appDatabaseName.sqlite');
      expect(
        contract['busyTimeoutMillis'],
        databaseContractBusyTimeout.inMilliseconds,
      );
      expect(contract['busyTimeoutMillis'], databaseBusyTimeout.inMilliseconds);
      expect(database.schemaVersion, databaseContractSchemaVersion);

      final metadata = await database
          .customSelect('SELECT * FROM schema_metadata')
          .getSingle();
      expect(
        metadata.read<int>('singleton_id'),
        databaseContractMetadataSingletonId,
      );
      expect(
        metadata.read<int>('schema_version'),
        databaseContractSchemaVersion,
      );
      expect(
        metadata.read<int>('minimum_reader_version'),
        databaseContractMinimumReaderVersion,
      );
    },
  );

  test('v2 changes only contract and schema versions from frozen v1', () {
    final expectedV2 = _clone(v1Contract)
      ..['contractVersion'] = 2
      ..['schemaVersion'] = 2;
    expect(contract, expectedV2);
  });

  test(
    'JSON schema exactly matches all live Drift tables and columns',
    () async {
      final tableContracts = _objects(contract['tables'], 'tables');
      final actualTableRows = await database
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' "
            "AND name NOT LIKE 'sqlite_%'",
          )
          .get();
      final actualTableNames = actualTableRows
          .map((row) => row.read<String>('name'))
          .toSet();
      final contractTableNames = tableContracts
          .map((table) => table['name'] as String)
          .toSet();

      expect(contractTableNames, hasLength(8));
      expect(contractTableNames, actualTableNames);

      for (final table in tableContracts) {
        final tableName = table['name'] as String;
        final expectedColumns = _objects(
          table['columns'],
          '$tableName.columns',
        );
        final rows = await database
            .customSelect('PRAGMA table_info("$tableName")')
            .get();
        final actualColumns = [
          for (final row in rows)
            <String, Object?>{
              'name': row.read<String>('name'),
              'type': row.read<String>('type').toUpperCase(),
              'nullable': row.read<int>('notnull') == 0,
              'primaryKeyPosition': row.read<int>('pk'),
            },
        ];

        expect(actualColumns, expectedColumns, reason: tableName);
      }
    },
  );

  test('v2 fixture PRAGMA and defaults match the current contract', () {
    final fixture = sqlite.sqlite3.open(
      'test/fixtures/database/schema_v2.sqlite',
    );
    try {
      expect(
        fixture.select('PRAGMA user_version').single.values.single,
        databaseContractSchemaVersion,
      );
      for (final table in _objects(contract['tables'], 'tables')) {
        final tableName = table['name']! as String;
        final actualColumns = fixture
            .select('PRAGMA table_info("$tableName")')
            .map(
              (row) => <String, Object?>{
                'name': row['name'],
                'type': (row['type']! as String).toUpperCase(),
                'nullable': row['notnull'] == 0,
                'primaryKeyPosition': row['pk'],
              },
            )
            .toList(growable: false);
        expect(actualColumns, table['columns'], reason: tableName);
      }
      expect(
        fixture
            .select('SELECT "key", value_json FROM app_settings ORDER BY "key"')
            .map((row) => [row['key'], row['value_json']])
            .toList(growable: false),
        [
          ['onboarding_complete', 'false'],
          ['rollover_minute', '0'],
          ['theme_mode', '"system"'],
        ],
      );
    } finally {
      fixture.close();
    }
  });

  test(
    'frozen v1 fixture migrates without changing pre-existing rows',
    () async {
      final temporaryDirectory = Directory.systemTemp.createTempSync(
        'dailygram-contract-v1-',
      );
      try {
        final fixture = File(
          'test/fixtures/database/schema_v1.sqlite',
        ).copySync('${temporaryDirectory.path}/schema_v1.sqlite');
        final before = _readContractFixtureRows(fixture);
        final migrated = AppDatabase(
          NativeDatabase(fixture, setup: configureNativeDatabase),
        );
        await migrated.customSelect('SELECT 1').getSingle();
        await migrated.close();
        final after = _readContractFixtureRows(fixture);

        for (final table in _contractFixtureTableOrder.keys.where(
          (name) => name != 'app_settings' && name != 'schema_metadata',
        )) {
          expect(after[table], before[table], reason: table);
        }
        expect(after['app_settings'], containsAll(before['app_settings']!));
        expect(after['schema_metadata']!.single['singleton_id'], 1);
        expect(after['schema_metadata']!.single['schema_version'], 2);
        expect(after['schema_metadata']!.single['minimum_reader_version'], 1);
      } finally {
        temporaryDirectory.deleteSync(recursive: true);
      }
    },
  );

  test(
    'future fixture is rejected before any persistent business write',
    () async {
      final temporaryDirectory = Directory.systemTemp.createTempSync(
        'dailygram-contract-future-',
      );
      try {
        final fixture = File(
          'test/fixtures/database/future_schema.sqlite',
        ).copySync('${temporaryDirectory.path}/future_schema.sqlite');
        final beforeBytes = fixture.readAsBytesSync();
        final beforeRows = _readContractFixtureRows(fixture);
        final futureDatabase = AppDatabase(
          NativeDatabase(fixture, setup: configureNativeDatabase),
        );
        try {
          await expectLater(
            futureDatabase.customStatement('''
            INSERT INTO habits
              (id, name, record_type, unit, target_value_milli,
               widget_step_milli, color_token, sort_order, status, starts_on,
               created_at_utc, updated_at_utc)
            VALUES
              ('must-not-write', 'Blocked', 'boolean', 'times', 1000,
               1000, 'red', 0, 'active', '2026-01-01', 1, 1)
          '''),
            throwsA(isA<UnsupportedDatabaseVersionException>()),
          );
        } finally {
          await futureDatabase.close();
        }

        expect(fixture.readAsBytesSync(), beforeBytes);
        expect(_readContractFixtureRows(fixture), beforeRows);
        for (final suffix in ['-wal', '-shm', '-journal']) {
          expect(File('${fixture.path}$suffix').existsSync(), isFalse);
        }
      } finally {
        temporaryDirectory.deleteSync(recursive: true);
      }
    },
  );

  test('Kotlin gateway whitelist has exact predicates and cardinality', () {
    final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
    final operations = _objects(
      gateway['allowedOperations'],
      'allowedOperations',
    );
    final operationsById = {
      for (final operation in operations) operation['id'] as String: operation,
    };

    expect(operationsById.keys, kotlinGatewayAllowedOperationIds);
    expect(operationsById.keys, _expectedOperations.keys);

    final schemaColumns = <String, Set<String>>{
      for (final table in _objects(contract['tables'], 'tables'))
        table['name'] as String: {
          for (final column in _objects(table['columns'], 'columns'))
            column['name'] as String,
        },
    };

    for (final entry in _expectedOperations.entries) {
      final actual = operationsById[entry.key]!;
      final expected = entry.value;
      expect(actual['action'], expected.action, reason: entry.key);
      expect(actual['table'], expected.table, reason: entry.key);
      expect(actual['transaction'], expected.transaction, reason: entry.key);
      expect(actual['columns'], expected.columns, reason: entry.key);
      expect(actual['predicates'], expected.predicates, reason: entry.key);
      expect(
        actual['resultCardinality'],
        expected.resultCardinality,
        reason: entry.key,
      );
      expect(
        actual['updateColumns'],
        expected.updateColumns,
        reason: entry.key,
      );

      final allowedColumns = schemaColumns[expected.table];
      expect(allowedColumns, isNotNull, reason: entry.key);
      final referencedColumns = <String>{
        ..._strings(actual['columns'], '${entry.key}.columns'),
        for (final predicate in _objects(
          actual['predicates'],
          '${entry.key}.predicates',
        ))
          predicate['column']! as String,
        ..._strings(actual['updateColumns'], '${entry.key}.updateColumns'),
      };
      expect(
        allowedColumns!.containsAll(referencedColumns),
        isTrue,
        reason: entry.key,
      );
    }

    final operators = <String>{};
    final operandSources = <String>{};
    final resultCardinalities = <String>{};
    for (final operation in operations) {
      resultCardinalities.add(operation['resultCardinality']! as String);
      for (final predicate in _objects(
        operation['predicates'],
        '${operation['id']}.predicates',
      )) {
        operators.add(predicate['operator']! as String);
        final operand = _object(
          predicate['operand'],
          '${operation['id']}.predicate.operand',
        );
        operandSources.add(operand['source']! as String);
      }
    }
    expect(operators, kotlinGatewayAllowedPredicateOperators);
    expect(operandSources, kotlinGatewayAllowedOperandSources);
    expect(resultCardinalities, kotlinGatewayAllowedResultCardinalities);

    final writeOperations = operations.where(
      (operation) => operation['action'] != 'select',
    );
    expect(writeOperations.map((operation) => operation['table']).toSet(), {
      'habit_record_operations',
      'habit_records',
    });
    expect(
      writeOperations.map((operation) => operation['transaction']).toSet(),
      {databaseContractRecordWriteTransactionId},
    );
  });

  test('record write is one ordered short atomic transaction', () {
    final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
    final transactions = _objects(gateway['transactions'], 'transactions');

    expect(transactions, hasLength(1));
    expect(transactions.single, {
      'id': databaseContractRecordWriteTransactionId,
      'mode': 'short',
      'atomic': true,
      'orderedOperationIds': [
        'register_record_operation',
        'upsert_habit_record',
      ],
      'duplicateOperationBehavior': 'no_op_entire_transaction',
      'maxAggregateRows': 1,
      'sameSourceBindings': _expectedRecordWriteBindings,
    });
    final bindings = _objects(
      transactions.single['sameSourceBindings'],
      'record_write.sameSourceBindings',
    );
    expect({
      for (final binding in bindings)
        _object(binding['source'], 'binding.source')['parameter']! as String,
    }, databaseContractRecordWriteSameSourceParameters);

    final operations = _objects(
      gateway['allowedOperations'],
      'allowedOperations',
    );
    final register = operations.singleWhere(
      (operation) => operation['id'] == 'register_record_operation',
    );
    final upsert = operations.singleWhere(
      (operation) => operation['id'] == 'upsert_habit_record',
    );
    expect(register['action'], 'insert_if_absent');
    expect(register['predicates'], [
      {
        'column': 'operation_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'operation_id'},
      },
    ]);
    expect(upsert['action'], 'upsert_single');
    expect(upsert['predicates'], [
      {
        'column': 'habit_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
      {
        'column': 'business_date',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
    ]);
    expect(upsert['updateColumns'], [
      'value_milli',
      'is_complete',
      'timezone_id',
      'utc_offset_minutes',
      'updated_at_utc',
      'write_source',
    ]);
  });

  test('denied capabilities close every non-whitelisted write path', () {
    final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
    expect(gateway['schemaMismatchBehavior'], 'reject');
    expect(
      _strings(gateway['deniedCapabilities'], 'deniedCapabilities').toSet(),
      {
        'arbitrary_sql',
        'bulk_delete',
        'delete_habit_record_operations',
        'delete_habit_records',
        'migration',
        'pragma_user_version',
        'unpaired_record_write',
        'write_app_settings',
        'write_habit_pauses',
        'write_habit_schedule_versions',
        'write_habits',
        'write_schema_metadata',
        'write_widget_bindings',
      },
    );
  });

  test(
    'strict JSON and shape validation reject duplicate or unknown fields',
    () {
      expect(
        () => _decodeStrictJson('{"version":1,"version":2}'),
        throwsFormatException,
      );

      final withUnknown = _clone(contract)..['unknown'] = true;
      expect(() => _validateContractShape(withUnknown), throwsStateError);

      final withDuplicateTable = _clone(contract);
      final tables = withDuplicateTable['tables']! as List<Object?>;
      tables.add(_clone(tables.first! as Map<String, Object?>));
      expect(
        () => _validateContractShape(withDuplicateTable),
        throwsStateError,
      );

      final withUnknownPredicateField = _clone(contract);
      final gateway = _object(
        withUnknownPredicateField['kotlinGateway'],
        'kotlinGateway',
      );
      final operation = _objects(
        gateway['allowedOperations'],
        'allowedOperations',
      ).first;
      final predicate = _objects(operation['predicates'], 'predicates').first;
      predicate['unknown'] = true;
      expect(
        () => _validateContractShape(withUnknownPredicateField),
        throwsStateError,
      );
    },
  );
}

const _contractFixtureTableOrder = <String, String>{
  'habits': 'id',
  'habit_schedule_versions': 'id',
  'habit_records': 'habit_id, business_date',
  'habit_record_operations': 'operation_id',
  'habit_pauses': 'id',
  'app_settings': '"key"',
  'widget_bindings': 'platform_widget_id',
  'schema_metadata': 'singleton_id',
};

Map<String, List<Map<String, Object?>>> _readContractFixtureRows(File file) {
  final fixture = sqlite.sqlite3.open(file.path);
  try {
    return {
      for (final entry in _contractFixtureTableOrder.entries)
        entry.key: fixture
            .select('SELECT * FROM "${entry.key}" ORDER BY ${entry.value}')
            .map(Map<String, Object?>.from)
            .toList(growable: false),
    };
  } finally {
    fixture.close();
  }
}

typedef _ExpectedOperation = ({
  String action,
  String table,
  String transaction,
  List<String> columns,
  List<Map<String, Object>> predicates,
  String resultCardinality,
  List<String> updateColumns,
});

const _expectedOperations = <String, _ExpectedOperation>{
  'read_today_habits': (
    action: 'select',
    table: 'habits',
    transaction: 'none',
    columns: [
      'id',
      'name',
      'record_type',
      'unit',
      'target_value_milli',
      'widget_step_milli',
      'color_token',
      'sort_order',
      'status',
      'starts_on',
    ],
    predicates: [
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'active'},
      },
      {
        'column': 'starts_on',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_today_schedule_versions': (
    action: 'select',
    table: 'habit_schedule_versions',
    transaction: 'none',
    columns: [
      'id',
      'habit_id',
      'kind',
      'weekdays_mask',
      'weekly_target_days',
      'daily_target_value_milli',
      'effective_from',
      'effective_until',
    ],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'habit_ids'},
      },
      {
        'column': 'effective_from',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
      {
        'column': 'effective_until',
        'operator': 'is_null_or_greater_than',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_today_pauses': (
    action: 'select',
    table: 'habit_pauses',
    transaction: 'none',
    columns: ['habit_id', 'starts_on', 'ends_on'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'habit_ids'},
      },
      {
        'column': 'starts_on',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
      {
        'column': 'ends_on',
        'operator': 'is_null_or_greater_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_today_records': (
    action: 'select',
    table: 'habit_records',
    transaction: 'none',
    columns: ['habit_id', 'business_date', 'value_milli', 'is_complete'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'habit_ids'},
      },
      {
        'column': 'business_date',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_current_habit_record': (
    action: 'select',
    table: 'habit_records',
    transaction: 'none',
    columns: ['habit_id', 'business_date', 'value_milli', 'is_complete'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
      {
        'column': 'business_date',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'read_rollover_setting': (
    action: 'select',
    table: 'app_settings',
    transaction: 'none',
    columns: ['key', 'value_json'],
    predicates: [
      {
        'column': 'key',
        'operator': 'equals',
        'operand': {
          'source': 'literal',
          'value': databaseContractRolloverSettingKey,
        },
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: [],
  ),
  'read_widget_binding': (
    action: 'select',
    table: 'widget_bindings',
    transaction: 'none',
    columns: [
      'platform_widget_id',
      'kind',
      'habit_id',
      'size_class',
      'updated_at_utc',
    ],
    predicates: [
      {
        'column': 'platform_widget_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'platform_widget_id'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'read_schema_metadata': (
    action: 'select',
    table: 'schema_metadata',
    transaction: 'none',
    columns: ['singleton_id', 'schema_version', 'minimum_reader_version'],
    predicates: [
      {
        'column': 'singleton_id',
        'operator': 'equals',
        'operand': {
          'source': 'literal',
          'value': databaseContractMetadataSingletonId,
        },
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: [],
  ),
  'register_record_operation': (
    action: 'insert_if_absent',
    table: 'habit_record_operations',
    transaction: 'record_write',
    columns: [
      'operation_id',
      'habit_id',
      'business_date',
      'operation_type',
      'operand_milli',
      'applied_at_utc',
      'write_source',
    ],
    predicates: [
      {
        'column': 'operation_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'operation_id'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'upsert_habit_record': (
    action: 'upsert_single',
    table: 'habit_records',
    transaction: 'record_write',
    columns: [
      'habit_id',
      'business_date',
      'value_milli',
      'is_complete',
      'timezone_id',
      'utc_offset_minutes',
      'created_at_utc',
      'updated_at_utc',
      'write_source',
    ],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
      {
        'column': 'business_date',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: [
      'value_milli',
      'is_complete',
      'timezone_id',
      'utc_offset_minutes',
      'updated_at_utc',
      'write_source',
    ],
  ),
};

const _expectedRecordWriteBindings = <Map<String, Object>>[
  {
    'source': {'source': 'parameter', 'parameter': 'habit_id'},
    'targets': [
      {'operationId': 'register_record_operation', 'column': 'habit_id'},
      {'operationId': 'upsert_habit_record', 'column': 'habit_id'},
    ],
  },
  {
    'source': {'source': 'parameter', 'parameter': 'business_date'},
    'targets': [
      {'operationId': 'register_record_operation', 'column': 'business_date'},
      {'operationId': 'upsert_habit_record', 'column': 'business_date'},
    ],
  },
  {
    'source': {'source': 'parameter', 'parameter': 'write_source'},
    'targets': [
      {'operationId': 'register_record_operation', 'column': 'write_source'},
      {'operationId': 'upsert_habit_record', 'column': 'write_source'},
    ],
  },
];

Map<String, Object?> _decodeStrictJson(String source) {
  _DuplicateKeyScanner(source).scan();
  final decoded = jsonDecode(source);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('Database contract must be a JSON object.');
  }
  return decoded;
}

void _validateContractShape(Map<String, Object?> value) {
  _requireExactKeys(value, {
    'contractVersion',
    'schemaVersion',
    'minimumReaderVersion',
    'metadataSingletonId',
    'databaseName',
    'databaseFileName',
    'busyTimeoutMillis',
    'tables',
    'kotlinGateway',
  }, 'root');

  final tableNames = <String>{};
  for (final table in _objects(value['tables'], 'tables')) {
    _requireExactKeys(table, {'name', 'columns'}, 'table');
    final tableName = table['name'];
    if (tableName is! String || !tableNames.add(tableName)) {
      throw StateError('Duplicate or invalid table name: $tableName');
    }
    final columnNames = <String>{};
    for (final column in _objects(table['columns'], '$tableName.columns')) {
      _requireExactKeys(column, {
        'name',
        'type',
        'nullable',
        'primaryKeyPosition',
      }, '$tableName.column');
      final columnName = column['name'];
      if (columnName is! String || !columnNames.add(columnName)) {
        throw StateError('Duplicate or invalid column: $tableName.$columnName');
      }
    }
  }

  final gateway = _object(value['kotlinGateway'], 'kotlinGateway');
  _requireExactKeys(gateway, {
    'allowedOperations',
    'transactions',
    'schemaMismatchBehavior',
    'deniedCapabilities',
  }, 'kotlinGateway');
  final operationIds = <String>{};
  for (final operation in _objects(
    gateway['allowedOperations'],
    'allowedOperations',
  )) {
    _requireExactKeys(operation, {
      'id',
      'action',
      'transaction',
      'table',
      'columns',
      'predicates',
      'resultCardinality',
      'updateColumns',
    }, 'operation');
    final operationId = operation['id'];
    if (operationId is! String || !operationIds.add(operationId)) {
      throw StateError('Duplicate or invalid operation id: $operationId');
    }
    final predicateColumns = <String>{};
    for (final predicate in _objects(
      operation['predicates'],
      '$operationId.predicates',
    )) {
      _requireExactKeys(predicate, {
        'column',
        'operator',
        'operand',
      }, '$operationId.predicate');
      final column = predicate['column'];
      if (column is! String || !predicateColumns.add(column)) {
        throw StateError(
          'Duplicate or invalid predicate column: $operationId.$column',
        );
      }
      if (!kotlinGatewayAllowedPredicateOperators.contains(
        predicate['operator'],
      )) {
        throw StateError('Invalid predicate operator for $operationId.');
      }
      _validateOperand(
        _object(predicate['operand'], '$operationId.predicate.operand'),
        '$operationId.predicate.operand',
      );
    }
    if (!kotlinGatewayAllowedResultCardinalities.contains(
      operation['resultCardinality'],
    )) {
      throw StateError('Invalid result cardinality for $operationId.');
    }
  }
  final transactionIds = <String>{};
  for (final transaction in _objects(gateway['transactions'], 'transactions')) {
    _requireExactKeys(transaction, {
      'id',
      'mode',
      'atomic',
      'orderedOperationIds',
      'duplicateOperationBehavior',
      'maxAggregateRows',
      'sameSourceBindings',
    }, 'transaction');
    final transactionId = transaction['id'];
    if (transactionId is! String || !transactionIds.add(transactionId)) {
      throw StateError('Duplicate or invalid transaction id: $transactionId');
    }
    for (final binding in _objects(
      transaction['sameSourceBindings'],
      '$transactionId.sameSourceBindings',
    )) {
      _requireExactKeys(binding, {'source', 'targets'}, 'sameSourceBinding');
      _validateOperand(
        _object(binding['source'], 'sameSourceBinding.source'),
        'sameSourceBinding.source',
      );
      for (final target in _objects(
        binding['targets'],
        'sameSourceBinding.targets',
      )) {
        _requireExactKeys(target, {
          'operationId',
          'column',
        }, 'sameSourceBinding.target');
      }
    }
  }
  final denied = _strings(gateway['deniedCapabilities'], 'deniedCapabilities');
  if (denied.toSet().length != denied.length) {
    throw StateError('Duplicate denied capability.');
  }
}

void _validateOperand(Map<String, Object?> operand, String context) {
  if (!kotlinGatewayAllowedOperandSources.contains(operand['source'])) {
    throw StateError('$context has an invalid source.');
  }
  switch (operand['source']) {
    case 'literal':
      _requireExactKeys(operand, {'source', 'value'}, context);
    case 'parameter':
      _requireExactKeys(operand, {'source', 'parameter'}, context);
      if (operand['parameter'] is! String) {
        throw StateError('$context parameter must be a string.');
      }
  }
}

void _requireExactKeys(
  Map<String, Object?> value,
  Set<String> expected,
  String context,
) {
  if (value.keys.toSet().length != expected.length ||
      !value.keys.toSet().containsAll(expected)) {
    throw StateError('$context has unknown or missing fields.');
  }
}

Map<String, Object?> _object(Object? value, String context) {
  if (value is! Map<String, Object?>) {
    throw StateError('$context must be an object.');
  }
  return value;
}

List<Map<String, Object?>> _objects(Object? value, String context) {
  if (value is! List<Object?>) {
    throw StateError('$context must be a list.');
  }
  return [
    for (var index = 0; index < value.length; index++)
      _object(value[index], '$context[$index]'),
  ];
}

List<String> _strings(Object? value, String context) {
  if (value is! List<Object?> || value.any((item) => item is! String)) {
    throw StateError('$context must be a string list.');
  }
  return value.cast<String>();
}

Map<String, Object?> _clone(Map<String, Object?> value) =>
    jsonDecode(jsonEncode(value)) as Map<String, Object?>;

final class _DuplicateKeyScanner {
  _DuplicateKeyScanner(this.source);

  final String source;
  var _index = 0;

  void scan() {
    _skipWhitespace();
    _scanValue();
    _skipWhitespace();
    if (_index != source.length) {
      throw FormatException('Unexpected JSON content at $_index.');
    }
  }

  void _scanValue() {
    _skipWhitespace();
    if (_index >= source.length) {
      throw const FormatException('Unexpected end of JSON.');
    }
    switch (source[_index]) {
      case '{':
        _scanObject();
      case '[':
        _scanArray();
      case '"':
        _scanString();
      default:
        _scanPrimitive();
    }
  }

  void _scanObject() {
    _index++;
    _skipWhitespace();
    if (_consume('}')) return;
    final keys = <String>{};
    while (true) {
      _skipWhitespace();
      if (_index >= source.length || source[_index] != '"') {
        throw FormatException('Expected object key at $_index.');
      }
      final key = _scanString();
      if (!keys.add(key)) {
        throw FormatException('Duplicate JSON key: $key');
      }
      _skipWhitespace();
      if (!_consume(':')) {
        throw FormatException('Expected colon at $_index.');
      }
      _scanValue();
      _skipWhitespace();
      if (_consume('}')) return;
      if (!_consume(',')) {
        throw FormatException('Expected comma at $_index.');
      }
    }
  }

  void _scanArray() {
    _index++;
    _skipWhitespace();
    if (_consume(']')) return;
    while (true) {
      _scanValue();
      _skipWhitespace();
      if (_consume(']')) return;
      if (!_consume(',')) {
        throw FormatException('Expected comma at $_index.');
      }
    }
  }

  String _scanString() {
    final start = _index;
    _index++;
    var escaped = false;
    while (_index < source.length) {
      final character = source[_index++];
      if (escaped) {
        escaped = false;
      } else if (character == r'\') {
        escaped = true;
      } else if (character == '"') {
        return jsonDecode(source.substring(start, _index)) as String;
      }
    }
    throw const FormatException('Unterminated JSON string.');
  }

  void _scanPrimitive() {
    final start = _index;
    while (_index < source.length &&
        !const {
          ' ',
          '\n',
          '\r',
          '\t',
          ',',
          ']',
          '}',
        }.contains(source[_index])) {
      _index++;
    }
    if (_index == start) {
      throw FormatException('Expected JSON value at $_index.');
    }
  }

  bool _consume(String character) {
    if (_index < source.length && source[_index] == character) {
      _index++;
      return true;
    }
    return false;
  }

  void _skipWhitespace() {
    while (_index < source.length &&
        const {' ', '\n', '\r', '\t'}.contains(source[_index])) {
      _index++;
    }
  }
}
