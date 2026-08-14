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
      File('docs/contracts/database-contract-v5.json').readAsStringSync(),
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

  test('current authority version triplet is closed', () {
    for (final field in <String>[
      'contractVersion',
      'schemaVersion',
      'minimumReaderVersion',
    ]) {
      final mutated = _clone(contract)..[field] = 4;
      expect(
        () => _validateContractShape(mutated),
        throwsStateError,
        reason: field,
      );
    }
  });

  test('v5 preserves the frozen v4 Kotlin gateway authority', () {
    final v4 = _decodeStrictJson(
      File('docs/contracts/database-contract-v4.json').readAsStringSync(),
    );
    final v4Operations = _objects(
      _object(v4['kotlinGateway'], 'v4.kotlinGateway')['allowedOperations'],
      'v4.allowedOperations',
    );
    final v5Operations = _objects(
      _object(
        contract['kotlinGateway'],
        'v5.kotlinGateway',
      )['allowedOperations'],
      'v5.allowedOperations',
    );
    final v5ById = {
      for (final operation in v5Operations)
        operation['id']! as String: operation,
    };
    expect(v5Operations, hasLength(v4Operations.length));
    for (final operation in v4Operations) {
      final operationId = operation['id']! as String;
      expect(v5ById[operationId], operation);
    }
  });

  test(
    'anniversary reminder snapshot authority is exact and mutation resistant',
    () {
      final transaction = _transactionById(
        contract,
        databaseContractAnniversaryReminderSnapshotTransactionId,
      );
      expect(transaction, _expectedAnniversaryReminderSnapshotTransaction);
      for (final entry in _expectedAnniversaryReminderOperationShapes.entries) {
        expect(_operationById(contract, entry.key), entry.value);
      }

      for (final mutation in <void Function(Map<String, Object?>)>[
        (value) => _operationById(
          value,
          'read_reminder_planning_anniversaries',
        )['columns'] = ['id'],
        (value) => _operationById(
          value,
          'read_reminder_planning_anniversary_reminders',
        )['transaction'] = 'none',
        (value) => _transactionById(
          value,
          databaseContractAnniversaryReminderSnapshotTransactionId,
        )['maximumExecutionsPerOperation'] = 2,
        (value) => _object(
          _transactionById(
            value,
            databaseContractAnniversaryReminderSnapshotTransactionId,
          )['payloadShape'],
          'payloadShape',
        )['exactFields'] = ['ownerType'],
      ]) {
        final mutated = _clone(contract);
        mutation(mutated);
        expect(() => _validateContractShape(mutated), throwsStateError);
      }
    },
  );

  test(
    'widget refresh snapshot authority is closed and mutation resistant',
    () {
      final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
      final transaction = _objects(gateway['transactions'], 'transactions')
          .singleWhere(
            (candidate) => candidate['id'] == 'widget_refresh_snapshot',
          );
      expect(transaction['readOnly'], isTrue);
      expect(transaction['maximumExecutionsPerOperation'], 1);
      expect(
        _strings(transaction['orderedOperationIds'], 'orderedOperationIds'),
        hasLength(11),
      );
      expect(
        _objects(
          transaction['optionalOperationGroups'],
          'optionalOperationGroups',
        ),
        hasLength(2),
      );
      final jsonParameters = _objects(
        transaction['jsonArrayParameters'],
        'jsonArrayParameters',
      );
      expect(
        jsonParameters.singleWhere(
          (parameter) => parameter['parameter'] == 'single_habit_ids',
        )['maximumItems'],
        500,
      );

      for (final mutation in <String, void Function(Map<String, Object?>)>{
        'operation order': (value) {
          final ordered = value['orderedOperationIds']! as List<Object?>;
          ordered.add(ordered.removeAt(0));
        },
        'single ids overflow': (value) {
          _objects(
                value['jsonArrayParameters'],
                'jsonArrayParameters',
              ).singleWhere(
                (parameter) => parameter['parameter'] == 'single_habit_ids',
              )['maximumItems'] =
              501;
        },
        'optional branch': (value) {
          (value['optionalOperationGroups']! as List<Object?>).removeLast();
        },
        'extra field': (value) => value['unexpected'] = true,
      }.entries) {
        final mutated = _clone(contract);
        mutation.value(_transactionById(mutated, 'widget_refresh_snapshot'));
        expect(
          () => _validateContractShape(mutated),
          throwsStateError,
          reason: mutation.key,
        );
      }
    },
  );

  test('native terminal writes have closed machine assignments', () {
    final operations = {
      for (final operation in _objects(
        _object(
          contract['kotlinGateway'],
          'kotlinGateway',
        )['allowedOperations'],
        'allowedOperations',
      ))
        operation['id']! as String: operation,
    };
    expect(
      operations['mark_scheduled_notification_fired']!['assignments'],
      _expectedFiredAssignments,
    );
    expect(
      operations['suppress_scheduled_notification']!['assignments'],
      _expectedSuppressedAssignments,
    );

    final wrongFiredStatus = _clone(contract);
    final wrongFired = _operationById(
      wrongFiredStatus,
      'mark_scheduled_notification_fired',
    );
    final firedAssignments = _objects(
      wrongFired['assignments'],
      'fired.assignments',
    );
    _object(firedAssignments.first['value'], 'fired.status.value')['value'] =
        'cancelled';
    expect(() => _validateContractShape(wrongFiredStatus), throwsStateError);

    final openSuppressionReason = _clone(contract);
    final suppression = _operationById(
      openSuppressionReason,
      'suppress_scheduled_notification',
    );
    final suppressionAssignments = _objects(
      suppression['assignments'],
      'suppression.assignments',
    );
    final reasonValue = _object(
      suppressionAssignments[1]['value'],
      'suppression.reason.value',
    );
    expect(
      _strings(
        reasonValue['allowedValues'],
        'suppression.reason.allowedValues',
      ).toSet(),
      kotlinGatewayAllowedNativeSuppressionReasons,
    );
    (reasonValue['allowedValues']! as List<Object?>).add('stale');
    expect(
      () => _validateContractShape(openSuppressionReason),
      throwsStateError,
    );
  });

  test('all conditional updates require typed closed assignments', () {
    final runtime = _operationById(contract, 'update_reminder_runtime_state');
    expect(runtime['parameters'], _expectedRuntimeParameters);
    expect(runtime['assignments'], _expectedRuntimeAssignments);
    expect(
      _strings(runtime['updateColumns'], 'runtime.updateColumns'),
      isNot(contains('requested_generation')),
    );

    final reboundCompletion = _clone(contract);
    final reboundRuntime = _operationById(
      reboundCompletion,
      'update_reminder_runtime_state',
    );
    final reboundAssignments = _objects(
      reboundRuntime['assignments'],
      'runtime.assignments',
    );
    final completedAssignment = reboundAssignments.firstWhere(
      (assignment) => assignment['column'] == 'completed_generation',
    );
    _object(
      completedAssignment['value'],
      'completed_generation.value',
    )['parameter'] = 'expected_completed_generation';
    expect(() => _validateContractShape(reboundCompletion), throwsStateError);

    final missingAssignments = _clone(contract);
    _operationById(
      missingAssignments,
      'update_reminder_runtime_state',
    ).remove('assignments');
    expect(() => _validateContractShape(missingAssignments), throwsStateError);

    final unknownParameter = _clone(contract);
    final unknownRuntime = _operationById(
      unknownParameter,
      'update_reminder_runtime_state',
    );
    final unknownAssignments = _objects(
      unknownRuntime['assignments'],
      'runtime.assignments',
    );
    _object(
      unknownAssignments.first['value'],
      'runtime.assignment.value',
    )['parameter'] = 'undeclared_parameter';
    expect(() => _validateContractShape(unknownParameter), throwsStateError);

    final wrongType = _clone(contract);
    final wrongRuntime = _operationById(
      wrongType,
      'update_reminder_runtime_state',
    );
    final parameters = _objects(wrongRuntime['parameters'], 'parameters');
    parameters.firstWhere(
      (parameter) => parameter['name'] == 'scheduled_count',
    )['type'] = 'TEXT';
    expect(() => _validateContractShape(wrongType), throwsStateError);

    final futureOperation = _clone(contract);
    final gateway = _object(futureOperation['kotlinGateway'], 'kotlinGateway');
    final operations = gateway['allowedOperations']! as List<Object?>;
    operations.add({
      'id': 'future_update_without_assignments',
      'action': 'update_conditional',
      'transaction': 'none',
      'table': 'reminder_runtime_state',
      'columns': ['singleton_id', 'last_result'],
      'predicates': [
        {
          'column': 'singleton_id',
          'operator': 'equals',
          'operand': {'source': 'literal', 'value': 1},
        },
      ],
      'resultCardinality': 'exactly_one',
      'updateColumns': ['last_result'],
    });
    expect(() => _validateContractShape(futureOperation), throwsStateError);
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

      expect(contractTableNames, hasLength(15));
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

  test('v5 fixture PRAGMA and defaults match the current contract', () {
    final fixture = sqlite.sqlite3.open(
      'test/fixtures/database/schema_v5.sqlite',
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
          [
            'follow_up_default',
            '{"enabled":true,"interval_minutes":30,"count":2}',
          ],
          ['notification_privacy', 'false'],
          ['onboarding_complete', 'false'],
          ['reminder_precision_mode', '"ordinary"'],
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
      await database.close();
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
        expect(after['schema_metadata']!.single['schema_version'], 5);
        expect(after['schema_metadata']!.single['minimum_reader_version'], 5);
      } finally {
        temporaryDirectory.deleteSync(recursive: true);
      }
    },
  );

  test(
    'future fixture is rejected before any persistent business write',
    () async {
      await database.close();
      final temporaryDirectory = Directory.systemTemp.createTempSync(
        'dailygram-contract-future-',
      );
      try {
        final fixture = File(
          'test/fixtures/database/future_schema.sqlite',
        ).copySync('${temporaryDirectory.path}/future_schema.sqlite');
        final direct = sqlite.sqlite3.open(fixture.path);
        try {
          expect(direct.select('PRAGMA user_version').single.values.single, 6);
          expect(
            direct.select('''
              SELECT schema_version, minimum_reader_version
              FROM schema_metadata
              WHERE singleton_id = 1
            ''').single,
            containsPair('schema_version', 6),
          );
          expect(
            direct.select('''
              SELECT schema_version, minimum_reader_version
              FROM schema_metadata
              WHERE singleton_id = 1
            ''').single,
            containsPair('minimum_reader_version', 6),
          );
          expect(
            direct
                .select('PRAGMA integrity_check')
                .map((row) => row.values.single)
                .toList(),
            ['ok'],
          );
        } finally {
          direct.close();
        }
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

    expect(operationsById.keys.toSet(), _expectedKotlinGatewayOperationIds);
    expect(operationsById.keys.toSet(), _expectedOperations.keys.toSet());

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
    expect(operators, _allowedPredicateOperators);
    expect(operandSources, kotlinGatewayAllowedOperandSources);
    expect(resultCardinalities, kotlinGatewayAllowedResultCardinalities);

    final writeOperations = operations.where(
      (operation) => operation['action'] != 'select',
    );
    expect(writeOperations.map((operation) => operation['table']).toSet(), {
      'habit_record_operations',
      'habit_records',
      'widget_bindings',
      'scheduled_notifications',
      'reminder_runtime_state',
    });
    expect(
      writeOperations.map((operation) => operation['transaction']).toSet(),
      {
        databaseContractRecordWriteTransactionId,
        databaseContractReceiverDeliveryClaimTransactionId,
        _systemRecoveryTransactionId,
        _systemGenerationTransactionId,
        databaseContractWidgetBindingUpsertTransactionId,
        databaseContractWidgetBindingReconcileTransactionId,
        databaseContractWidgetBindingDeleteTransactionId,
        _widgetBindingRollbackTransactionId,
        'none',
      },
    );
  });

  test('system recovery gateway authority declares its closed surface', () {
    final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
    final operations = _objects(
      gateway['allowedOperations'],
      'allowedOperations',
    );
    final transactions = _objects(gateway['transactions'], 'transactions');
    final operationsById = {
      for (final operation in operations) operation['id']! as String: operation,
    };
    final transactionsById = {
      for (final transaction in transactions)
        transaction['id']! as String: transaction,
    };

    expect(
      operationsById[_systemRecoveryFutureReadId],
      _expectedSystemRecoveryFutureRead,
    );
    expect(
      operationsById[_systemRecoveryGenerationReadId],
      _expectedSystemRecoveryGenerationRead,
    );
    expect(
      operationsById[_systemGenerationReadId],
      _expectedSystemGenerationRead,
    );
    expect(
      operationsById[_systemRecoveryResetId],
      _expectedSystemRecoveryReset,
    );
    expect(
      operationsById[_systemRecoveryRecordId],
      _expectedSystemRecoveryRecord,
    );
    expect(
      operationsById[_systemGenerationAdvanceId],
      _expectedSystemGenerationAdvance,
    );
    expect(
      transactionsById[_systemRecoveryTransactionId],
      _expectedSystemRecoveryTransaction,
    );
    expect(
      transactionsById[_systemGenerationTransactionId],
      _expectedSystemGenerationTransaction,
    );
  });

  test(
    'widget authority declares its closed operation and transaction surface',
    () {
      final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
      final operations = {
        for (final operation in _objects(
          gateway['allowedOperations'],
          'allowedOperations',
        ))
          operation['id']! as String: operation,
      };
      final transactions = {
        for (final transaction in _objects(
          gateway['transactions'],
          'transactions',
        ))
          transaction['id']! as String: transaction,
      };

      for (final entry in _expectedWidgetOperationShapes.entries) {
        expect(operations[entry.key], entry.value, reason: entry.key);
      }
      for (final entry in _expectedWidgetTransactionShapes.entries) {
        expect(transactions[entry.key], entry.value, reason: entry.key);
      }
      expect(
        transactions[databaseContractRecordWriteTransactionId],
        _expectedRecordWriteTransaction,
      );
    },
  );

  test(
    'widget record replay authority closes receipt validation and outcomes',
    () {
      final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
      final operations = {
        for (final operation in _objects(
          gateway['allowedOperations'],
          'allowedOperations',
        ))
          operation['id']! as String: operation,
      };
      final receipt = operations['read_widget_record_operation'];
      expect(receipt, isNotNull);
      expect(receipt!['transaction'], databaseContractRecordWriteTransactionId);
      expect(receipt['table'], 'habit_record_operations');
      expect(receipt['columns'], [
        'operation_id',
        'habit_id',
        'business_date',
        'operation_type',
        'operand_milli',
        'applied_at_utc',
        'write_source',
      ]);
      expect(receipt['resultCardinality'], 'exactly_one');

      final generation = operations['read_widget_requested_generation'];
      expect(generation, isNotNull);
      expect(generation!['transaction'], 'none');
      expect(generation['table'], 'reminder_runtime_state');
      expect(generation['columns'], ['singleton_id', 'requested_generation']);
      expect(generation['resultCardinality'], 'exactly_one');

      final transactionGeneration = operations['read_widget_record_generation'];
      expect(transactionGeneration, isNotNull);
      expect(
        transactionGeneration!['transaction'],
        databaseContractRecordWriteTransactionId,
      );
      expect(transactionGeneration['table'], 'reminder_runtime_state');
      expect(transactionGeneration['columns'], [
        'singleton_id',
        'requested_generation',
      ]);
      expect(transactionGeneration['resultCardinality'], 'exactly_one');

      final transaction = _transactionById(
        contract,
        databaseContractRecordWriteTransactionId,
      );
      expect(transaction['orderedOperationIds'], [
        'register_record_operation',
        'read_widget_record_operation',
        'read_widget_record_habit',
        'read_widget_record_schedule',
        'read_widget_record_pause',
        'read_widget_record_current',
        'read_widget_record_generation',
        'upsert_habit_record',
      ]);
      expect(
        transaction['duplicateValidationOperationId'],
        'read_widget_record_operation',
      );
      expect(transaction['duplicateValidationColumns'], [
        'operation_id',
        'habit_id',
        'business_date',
        'operation_type',
        'operand_milli',
        'write_source',
      ]);
      expect(
        transaction['duplicateStopsAfterOperationId'],
        'read_widget_record_operation',
      );
      expect(transaction['affectedRowsByOutcome'], {
        'applied': {
          'register_record_operation': 1,
          'upsert_habit_record': 1,
          'total': 2,
        },
        'duplicate': {
          'register_record_operation': 0,
          'upsert_habit_record': 0,
          'total': 0,
        },
      });
      expect(transaction, isNot(contains('maxAggregateRows')));
      expect(
        transaction,
        isNot(contains('expectedAffectedRowsPerRecordWrite')),
      );
    },
  );

  test(
    'widget structure rejects every single-field mutation without a digest',
    () {
      final mutations = <void Function(Map<String, Object?>)>[];
      final names = <String>[];

      for (final operationId in _widgetOperationIds) {
        void add(String suffix, void Function(Map<String, Object?>) mutation) {
          names.add('$operationId $suffix');
          mutations.add(mutation);
        }

        add('missing field', (mutated) {
          _operationById(mutated, operationId).remove('columns');
        });
        add('extra field', (mutated) {
          _operationById(mutated, operationId)['unknown'] = true;
        });
        add('duplicate id', (mutated) {
          final gateway = _object(mutated['kotlinGateway'], 'kotlinGateway');
          final operation = _clone(_operationById(mutated, operationId));
          (gateway['allowedOperations']! as List<Object?>).add(operation);
        });
        add('action', (mutated) {
          _operationById(mutated, operationId)['action'] = 'arbitrary_sql';
        });
        add('result cardinality', (mutated) {
          final operation = _operationById(mutated, operationId);
          operation['resultCardinality'] =
              operation['resultCardinality'] == 'many' ? 'exactly_one' : 'many';
        });
        final expectedPredicates =
            _expectedWidgetOperationShapes[operationId]!['predicates']!
                as List<Object?>;
        if (expectedPredicates.isNotEmpty) {
          add('predicate operator', (mutated) {
            final operation = _operationById(mutated, operationId);
            final predicate = _objects(
              operation['predicates'],
              '$operationId.predicates',
            ).first;
            predicate['operator'] = predicate['operator'] == 'equals'
                ? 'in'
                : 'equals';
          });
          add('predicate parameter', (mutated) {
            final operation = _operationById(mutated, operationId);
            final predicate = _objects(
              operation['predicates'],
              '$operationId.predicates',
            ).first;
            final operand = _object(
              predicate['operand'],
              '$operationId.predicate.operand',
            );
            if (operand['source'] == 'parameter') {
              operand['parameter'] = 'wrong_parameter';
            } else {
              operand['value'] = '__wrong_literal__';
            }
          });
        }
      }

      names.add('read_widget_binding_habit wrong transaction');
      mutations.add((mutated) {
        _operationById(mutated, 'read_widget_binding_habit')['transaction'] =
            'none';
      });
      names.add('read_widget_binding_habit wrong active predicate');
      mutations.add((mutated) {
        final operation = _operationById(mutated, 'read_widget_binding_habit');
        _object(
          _predicateByColumn(operation, 'status')['operand'],
          'read_widget_binding_habit.status.operand',
        )['value'] = 'paused';
      });

      for (final transactionId in _expectedWidgetTransactionShapes.keys) {
        void add(String suffix, void Function(Map<String, Object?>) mutation) {
          names.add('$transactionId $suffix');
          mutations.add(mutation);
        }

        add('missing field', (mutated) {
          _transactionById(mutated, transactionId).remove('atomic');
        });
        add('extra field', (mutated) {
          _transactionById(mutated, transactionId)['unknown'] = true;
        });
        add('duplicate id', (mutated) {
          final gateway = _object(mutated['kotlinGateway'], 'kotlinGateway');
          final transaction = _clone(_transactionById(mutated, transactionId));
          (gateway['transactions']! as List<Object?>).add(transaction);
        });
        add('order', (mutated) {
          final ordered =
              _transactionById(mutated, transactionId)['orderedOperationIds']!
                  as List<Object?>;
          ordered[0] = 'read_widget_binding';
        });
        add('rows', (mutated) {
          final transaction = _transactionById(mutated, transactionId);
          if (transaction.containsKey('expectedAffectedRowsPerWrite')) {
            transaction['expectedAffectedRowsPerWrite'] = 0;
          } else {
            transaction['maximumAffectedRowsPerWrite'] = 2;
          }
        });
        add('rollback', (mutated) {
          _transactionById(
            mutated,
            transactionId,
          )['rollbackOnUnexpectedAffectedRows'] = false;
        });
      }

      names.add('widget_binding_upsert missing same-source binding');
      mutations.add((mutated) {
        _transactionById(
          mutated,
          databaseContractWidgetBindingUpsertTransactionId,
        ).remove('sameSourceBindings');
      });
      names.add('widget_binding_upsert exact SQL drift');
      mutations.add((mutated) {
        _transactionById(
          mutated,
          databaseContractWidgetBindingUpsertTransactionId,
        )['exactSql'] = 'INSERT INTO widget_bindings DEFAULT VALUES';
      });
      names.add('widget_binding_upsert wrong same-source target');
      mutations.add((mutated) {
        final transaction = _transactionById(
          mutated,
          databaseContractWidgetBindingUpsertTransactionId,
        );
        final binding =
            _objects(
              transaction['sameSourceBindings'],
              'widget_binding_upsert.sameSourceBindings',
            ).singleWhere(
              (value) =>
                  _object(
                    value['source'],
                    'widget_binding_upsert.source',
                  )['parameter'] ==
                  'habit_id',
            );
        final target = _objects(
          binding['targets'],
          'widget_binding_upsert.targets',
        ).last;
        target['column'] = 'platform_widget_id';
      });

      for (final transactionId in {databaseContractRecordWriteTransactionId}) {
        names.add('$transactionId operation order');
        mutations.add((mutated) {
          final ordered =
              _transactionById(mutated, transactionId)['orderedOperationIds']!
                  as List<Object?>;
          ordered.insert(0, ordered.removeLast());
        });
        names.add('$transactionId duplicate generation');
        mutations.add((mutated) {
          _transactionById(
            mutated,
            transactionId,
          )['duplicateOperationAdvancesGeneration'] = true;
        });
        names.add('$transactionId generation authority');
        mutations.add((mutated) {
          _transactionById(
            mutated,
            transactionId,
          )['generationAdvanceAuthority'] = 'gateway';
        });
        names.add('$transactionId duplicate validation operation');
        mutations.add((mutated) {
          _transactionById(
            mutated,
            transactionId,
          )['duplicateValidationOperationId'] = 'read_widget_record_current';
        });
        names.add('$transactionId duplicate validation columns');
        mutations.add((mutated) {
          final columns =
              _transactionById(
                    mutated,
                    transactionId,
                  )['duplicateValidationColumns']!
                  as List<Object?>;
          columns.removeLast();
        });
        names.add('$transactionId duplicate stop');
        mutations.add((mutated) {
          _transactionById(
            mutated,
            transactionId,
          )['duplicateStopsAfterOperationId'] = 'register_record_operation';
        });
        for (final outcome in const ['applied', 'duplicate']) {
          for (final key in const [
            'register_record_operation',
            'upsert_habit_record',
            'total',
          ]) {
            names.add('$transactionId $outcome $key rows');
            mutations.add((mutated) {
              final rows = _object(
                _object(
                  _transactionById(
                    mutated,
                    transactionId,
                  )['affectedRowsByOutcome'],
                  'record_write.affectedRowsByOutcome',
                )[outcome],
                'record_write.$outcome',
              );
              rows[key] = (rows[key]! as int) + 1;
            });
          }
        }
        names.add('$transactionId rollback');
        mutations.add((mutated) {
          _transactionById(
            mutated,
            transactionId,
          )['rollbackOnUnexpectedAffectedRows'] = false;
        });
        names.add('$transactionId missing business-date validation target');
        mutations.add((mutated) {
          final transaction = _transactionById(mutated, transactionId);
          final binding =
              _objects(
                transaction['sameSourceBindings'],
                'record_write.sameSourceBindings',
              ).singleWhere(
                (value) =>
                    _object(
                      value['source'],
                      'record_write.source',
                    )['parameter'] ==
                    'business_date',
              );
          final targets = binding['targets']! as List<Object?>;
          targets.removeWhere(
            (value) =>
                _object(value, 'record_write.target')['operationId'] ==
                    'read_widget_record_pause' &&
                _object(value, 'record_write.target')['column'] == 'starts_on',
          );
        });
        names.add('$transactionId wrong business-date validation target');
        mutations.add((mutated) {
          final transaction = _transactionById(mutated, transactionId);
          final binding =
              _objects(
                transaction['sameSourceBindings'],
                'record_write.sameSourceBindings',
              ).singleWhere(
                (value) =>
                    _object(
                      value['source'],
                      'record_write.source',
                    )['parameter'] ==
                    'business_date',
              );
          final target =
              _objects(
                binding['targets'],
                'record_write.businessDate.targets',
              ).singleWhere(
                (value) =>
                    value['operationId'] == 'read_widget_record_schedule' &&
                    value['column'] == 'effective_until',
              );
          target['column'] = 'business_date';
        });
      }

      final accepted = <String>[];
      for (var index = 0; index < mutations.length; index++) {
        final mutated = _clone(contract);
        mutations[index](mutated);
        if (_runCatchingValidation(mutated)) accepted.add(names[index]);
      }
      expect(accepted, isEmpty, reason: 'accepted widget mutations: $accepted');
    },
  );

  test('system recovery authority rejects every structural mutation', () {
    final mutations = <String, void Function(Map<String, Object?>)>{
      for (final operationId in _systemRecoveryOperationIds) ...{
        '$operationId unknown field': (mutated) {
          _operationById(mutated, operationId)['unknown'] = true;
        },
        '$operationId missing field': (mutated) {
          _operationById(mutated, operationId).remove('columns');
        },
      },
      for (final transactionId in {
        _systemRecoveryTransactionId,
        _systemGenerationTransactionId,
      }) ...{
        '$transactionId unknown field': (mutated) {
          _transactionById(mutated, transactionId)['unknown'] = true;
        },
        '$transactionId missing field': (mutated) {
          _transactionById(mutated, transactionId).remove('atomic');
        },
      },
      'future boundary operator': (mutated) {
        _predicateByColumn(
          _operationById(mutated, _systemRecoveryFutureReadId),
          'fire_at_utc',
        )['operator'] = 'greater_than_or_equal';
      },
      'reset status predicate': (mutated) {
        _object(
          _predicateByColumn(
            _operationById(mutated, _systemRecoveryResetId),
            'status',
          )['operand'],
          'reset.status.operand',
        )['value'] = 'planned';
      },
      'reset null assignment': (mutated) {
        _object(
          _assignmentByColumn(
            _operationById(mutated, _systemRecoveryResetId),
            'scheduled_mode',
          )['value'],
          'reset.scheduledMode.value',
        )['value'] = 'ordinary';
      },
      'recovery event allowlist': (mutated) {
        final value = _object(
          _assignmentByColumn(
            _operationById(mutated, _systemRecoveryRecordId),
            'last_recovery_event',
          )['value'],
          'recovery.event.value',
        );
        (value['allowedValues']! as List<Object?>).add('package_replaced');
      },
      'generation expected operand': (mutated) {
        _object(
          _predicateByColumn(
            _operationById(mutated, _systemGenerationAdvanceId),
            'requested_generation',
            operator: 'equals',
          )['operand'],
          'generation.expected.operand',
        )['parameter'] = 'next_generation';
      },
      'generation next assignment': (mutated) {
        _object(
          _assignmentByColumn(
            _operationById(mutated, _systemGenerationAdvanceId),
            'requested_generation',
          )['value'],
          'generation.next.value',
        )['parameter'] = 'expected_generation';
      },
      'recovery repeatable operation': (mutated) {
        _transactionById(
          mutated,
          _systemRecoveryTransactionId,
        )['repeatableOperationId'] = _systemRecoveryRecordId;
      },
      'recovery operation order': (mutated) {
        final ordered =
            _transactionById(
                  mutated,
                  _systemRecoveryTransactionId,
                )['orderedOperationIds']!
                as List<Object?>;
        ordered.insert(0, ordered.removeLast());
      },
      'recovery atomic': (mutated) {
        _transactionById(mutated, _systemRecoveryTransactionId)['atomic'] =
            false;
      },
      'recovery maximum repeat': (mutated) {
        _transactionById(
          mutated,
          _systemRecoveryTransactionId,
        )['maximumRepeatCount'] = 129;
      },
      'recovery rollback': (mutated) {
        _transactionById(
          mutated,
          _systemRecoveryTransactionId,
        )['rollbackOnUnexpectedAffectedRows'] = false;
      },
      'recovery expected rows': (mutated) {
        _transactionById(
          mutated,
          _systemRecoveryTransactionId,
        )['expectedAffectedRowsPerWrite'] = 0;
      },
      'generation successor relation': (mutated) {
        _object(
          _transactionById(
            mutated,
            _systemGenerationTransactionId,
          )['generationAdvance'],
          'generationAdvance',
        )['relation'] = 'greater_than';
      },
    };
    final accepted = <String>[];
    for (final mutation in mutations.entries) {
      final mutated = _clone(contract);
      mutation.value(mutated);
      if (_runCatchingValidation(mutated)) accepted.add(mutation.key);
    }
    expect(
      accepted,
      isEmpty,
      reason: 'accepted system recovery mutations: $accepted',
    );
  });

  test(
    'generation reads are bound to and ordered within their transactions',
    () {
      final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
      final operations = {
        for (final operation in _objects(
          gateway['allowedOperations'],
          'allowedOperations',
        ))
          operation['id']! as String: operation,
      };

      expect(
        operations['read_system_recovery_generation']?['transaction'],
        _systemRecoveryTransactionId,
      );
      expect(
        operations['read_system_generation']?['transaction'],
        _systemGenerationTransactionId,
      );
      expect(
        _transactionById(
          contract,
          _systemRecoveryTransactionId,
        )['orderedOperationIds'],
        [
          'read_system_recovery_generation',
          _systemRecoveryResetId,
          _systemRecoveryRecordId,
        ],
      );
      expect(
        _transactionById(
          contract,
          _systemGenerationTransactionId,
        )['orderedOperationIds'],
        ['read_system_generation', _systemGenerationAdvanceId],
      );
    },
  );

  test('record write is one ordered short atomic transaction', () {
    final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
    final transactions = _objects(gateway['transactions'], 'transactions');

    expect(transactions, hasLength(10));
    final recordWrite = transactions.singleWhere(
      (transaction) =>
          transaction['id'] == databaseContractRecordWriteTransactionId,
    );
    expect(recordWrite, _expectedRecordWriteTransaction);
    final bindings = _objects(
      recordWrite['sameSourceBindings'],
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

  test('receiver delivery claim is one closed short atomic transaction', () {
    final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
    final operations = {
      for (final operation in _objects(
        gateway['allowedOperations'],
        'allowedOperations',
      ))
        operation['id']! as String: operation,
    };
    const orderedOperationIds = <String>[
      'read_receiver_trigger_scheduled_notification',
      'read_receiver_delivery_candidates',
      'receiver_suppress_scheduled_notification',
      'receiver_mark_scheduled_notification_fired',
    ];
    expect(operations.keys, containsAll(orderedOperationIds));

    final transaction = _objects(
      gateway['transactions'],
      'transactions',
    ).singleWhere((candidate) => candidate['id'] == 'receiver_delivery_claim');
    expect(transaction, {
      'id': 'receiver_delivery_claim',
      'mode': 'short',
      'atomic': true,
      'orderedOperationIds': orderedOperationIds,
      'triggerOperationId': orderedOperationIds[0],
      'candidateOperationId': orderedOperationIds[1],
      'terminalOperationIds': orderedOperationIds.sublist(2),
      'sameGroupColumns': ['owner_type', 'owner_id', 'business_date'],
      'selectionOrder': [
        {'column': 'fire_at_utc', 'direction': 'descending'},
        {'column': 'id', 'direction': 'ascending'},
      ],
      'staleWhen': {
        'column': 'expires_at_utc',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'now_utc'},
      },
      'terminalReasonByDisposition': {
        'stale': 'stale',
        'superseded': 'superseded',
        'permission_blocked': 'permission_blocked',
        'channel_blocked': 'channel_blocked',
      },
      'expectedAffectedRowsPerTerminalWrite': 1,
      'payloadValidation': 'all_candidates_before_terminal_writes',
      'noOpTriggerConditions': [
        'missing',
        'status_not_scheduled',
        'revision_mismatch',
        'not_due',
      ],
    });

    final nonAtomic = _clone(contract);
    _transactionById(nonAtomic, 'receiver_delivery_claim')['atomic'] = false;
    expect(() => _validateContractShape(nonAtomic), throwsStateError);

    final wrongOrder = _clone(contract);
    final ordered =
        _transactionById(
              wrongOrder,
              'receiver_delivery_claim',
            )['orderedOperationIds']!
            as List<Object?>;
    final first = ordered.removeAt(0);
    ordered.add(first);
    expect(() => _validateContractShape(wrongOrder), throwsStateError);

    final openReason = _clone(contract);
    final receiverSuppression = _operationById(
      openReason,
      'receiver_suppress_scheduled_notification',
    );
    final reasonAssignment = _objects(
      receiverSuppression['assignments'],
      'receiverSuppression.assignments',
    ).singleWhere((assignment) => assignment['column'] == 'terminal_reason');
    (_object(
              reasonAssignment['value'],
              'receiverSuppression.reason',
            )['allowedValues']!
            as List<Object?>)
        .add('payload_invalid');
    expect(() => _validateContractShape(openReason), throwsStateError);
  });

  test(
    'receiver structure rejects every semantic mutation without a digest',
    () {
      final mutations = <String, void Function(Map<String, Object?>)>{
        'terminal id operator': (mutated) {
          _predicateByColumn(
            _operationById(mutated, 'receiver_suppress_scheduled_notification'),
            'id',
          )['operator'] = 'less_than';
        },
        'trigger id operand binding': (mutated) {
          _object(
            _predicateByColumn(
              _operationById(
                mutated,
                'read_receiver_trigger_scheduled_notification',
              ),
              'id',
            )['operand'],
            'trigger.id.operand',
          )['parameter'] = 'schedule_revision';
        },
        'terminal revision operator': (mutated) {
          _predicateByColumn(
            _operationById(
              mutated,
              'receiver_mark_scheduled_notification_fired',
            ),
            'schedule_revision',
          )['operator'] = 'less_than';
        },
        'terminal revision and updated-at bindings': (mutated) {
          final operation = _operationById(
            mutated,
            'receiver_mark_scheduled_notification_fired',
          );
          _object(
            _predicateByColumn(operation, 'schedule_revision')['operand'],
            'receiverFired.scheduleRevision.operand',
          )['parameter'] = 'updated_at_utc';
          _object(
            _assignmentByColumn(operation, 'updated_at_utc')['value'],
            'receiverFired.updatedAt.value',
          )['parameter'] = 'schedule_revision';
        },
        'terminal status literal': (mutated) {
          final operation = _operationById(
            mutated,
            'receiver_suppress_scheduled_notification',
          );
          _object(
            _predicateByColumn(operation, 'status')['operand'],
            'receiverSuppress.status.operand',
          )['value'] = 'cancel_pending';
        },
        'terminal status operator': (mutated) {
          _predicateByColumn(
            _operationById(mutated, 'receiver_suppress_scheduled_notification'),
            'status',
          )['operator'] = 'in';
        },
        'parameter name': (mutated) {
          _parameterByName(
            _operationById(
              mutated,
              'receiver_mark_scheduled_notification_fired',
            ),
            'id',
          )['name'] = 'notification_id';
        },
        'parameter type': (mutated) {
          _parameterByName(
            _operationById(
              mutated,
              'receiver_mark_scheduled_notification_fired',
            ),
            'id',
          )['type'] = 'BLOB';
        },
        'parameter nullable': (mutated) {
          _parameterByName(
            _operationById(
              mutated,
              'receiver_mark_scheduled_notification_fired',
            ),
            'id',
          )['nullable'] = true;
        },
        'parameter extra field': (mutated) {
          _parameterByName(
            _operationById(
              mutated,
              'receiver_mark_scheduled_notification_fired',
            ),
            'id',
          )['default'] = '';
        },
        'missing assignment': (mutated) {
          final operation = _operationById(
            mutated,
            'receiver_mark_scheduled_notification_fired',
          );
          (operation['assignments']! as List<Object?>).removeLast();
          (operation['updateColumns']! as List<Object?>).removeLast();
          (operation['parameters']! as List<Object?>).removeLast();
        },
        'extra assignment': (mutated) {
          final operation = _operationById(
            mutated,
            'receiver_mark_scheduled_notification_fired',
          );
          (operation['columns']! as List<Object?>).add('terminal_reason');
          (operation['updateColumns']! as List<Object?>).add('terminal_reason');
          (operation['parameters']! as List<Object?>).add({
            'name': 'terminal_reason',
            'type': 'TEXT',
            'nullable': false,
          });
          (operation['assignments']! as List<Object?>).add({
            'column': 'terminal_reason',
            'value': {
              'source': 'parameter',
              'parameter': 'terminal_reason',
              'allowedValues': ['stale'],
            },
          });
        },
        'open reason allowlist': (mutated) {
          final operation = _operationById(
            mutated,
            'receiver_suppress_scheduled_notification',
          );
          (_object(
                    _assignmentByColumn(operation, 'terminal_reason')['value'],
                    'receiverSuppress.reason.value',
                  )['allowedValues']!
                  as List<Object?>)
              .add('payload_invalid');
        },
        'unknown operation id': (mutated) {
          _operationById(
            mutated,
            'read_receiver_trigger_scheduled_notification',
          )['id'] = 'read_receiver_anything';
        },
        'extra operation field': (mutated) {
          _operationById(
            mutated,
            'read_receiver_delivery_candidates',
          )['limit'] = 1;
        },
        'non-atomic transaction': (mutated) {
          _transactionById(mutated, 'receiver_delivery_claim')['atomic'] =
              false;
        },
        'transaction order': (mutated) {
          final ordered =
              _transactionById(
                    mutated,
                    'receiver_delivery_claim',
                  )['orderedOperationIds']!
                  as List<Object?>;
          final first = ordered.removeAt(0);
          ordered.add(first);
        },
        'payload validation phase': (mutated) {
          _transactionById(
            mutated,
            'receiver_delivery_claim',
          )['payloadValidation'] = 'after_first_write';
        },
        'transaction mode': (mutated) {
          _transactionById(mutated, 'receiver_delivery_claim')['mode'] = 'long';
        },
        'trigger operation id': (mutated) {
          _transactionById(
            mutated,
            'receiver_delivery_claim',
          )['triggerOperationId'] = 'read_receiver_delivery_candidates';
        },
        'candidate operation id': (mutated) {
          _transactionById(
                mutated,
                'receiver_delivery_claim',
              )['candidateOperationId'] =
              'read_receiver_trigger_scheduled_notification';
        },
        'terminal operation ids': (mutated) {
          (_transactionById(
                    mutated,
                    'receiver_delivery_claim',
                  )['terminalOperationIds']!
                  as List<Object?>)
              .add('read_receiver_delivery_candidates');
        },
        'same group columns': (mutated) {
          (_transactionById(
                    mutated,
                    'receiver_delivery_claim',
                  )['sameGroupColumns']!
                  as List<Object?>)
              .remove('business_date');
        },
        'selection order': (mutated) {
          _object(
            (_transactionById(
                      mutated,
                      'receiver_delivery_claim',
                    )['selectionOrder']!
                    as List<Object?>)
                .first,
            'receiver.selectionOrder[0]',
          )['direction'] = 'ascending';
        },
        'stale condition': (mutated) {
          _object(
            _transactionById(mutated, 'receiver_delivery_claim')['staleWhen'],
            'receiver.staleWhen',
          )['operator'] = 'less_than';
        },
        'terminal reason disposition': (mutated) {
          _object(
            _transactionById(
              mutated,
              'receiver_delivery_claim',
            )['terminalReasonByDisposition'],
            'receiver.terminalReasonByDisposition',
          )['superseded'] = 'stale';
        },
        'terminal affected rows': (mutated) {
          _transactionById(
            mutated,
            'receiver_delivery_claim',
          )['expectedAffectedRowsPerTerminalWrite'] = 0;
        },
        'no-op conditions': (mutated) {
          (_transactionById(
                    mutated,
                    'receiver_delivery_claim',
                  )['noOpTriggerConditions']!
                  as List<Object?>)
              .add('payload_mismatch');
        },
        'transaction extra field': (mutated) {
          _transactionById(
            mutated,
            'receiver_delivery_claim',
          )['timeoutMillis'] = 1;
        },
        'transaction missing field': (mutated) {
          _transactionById(
            mutated,
            'receiver_delivery_claim',
          ).remove('selectionOrder');
        },
        'duplicate record-write transaction': (mutated) {
          _transactions(
            mutated,
          ).add(_clone(_transactionById(mutated, 'record_write')));
        },
        'duplicate receiver transaction': (mutated) {
          _transactions(
            mutated,
          ).add(_clone(_transactionById(mutated, 'receiver_delivery_claim')));
        },
        'unknown extra transaction': (mutated) {
          final extra = _clone(_transactionById(mutated, 'record_write'));
          extra['id'] = 'arbitrary_transaction';
          _transactions(mutated).add(extra);
        },
        'record-write mode': (mutated) {
          _transactionById(mutated, 'record_write')['mode'] = 'long';
        },
        'record-write atomic': (mutated) {
          _transactionById(mutated, 'record_write')['atomic'] = false;
        },
        'record-write operation order': (mutated) {
          final ordered =
              _transactionById(mutated, 'record_write')['orderedOperationIds']!
                  as List<Object?>;
          ordered.add(ordered.removeAt(0));
        },
        'record-write duplicate behavior': (mutated) {
          _transactionById(
            mutated,
            'record_write',
          )['duplicateOperationBehavior'] = 'continue_transaction';
        },
        'record-write max rows': (mutated) {
          _transactionById(mutated, 'record_write')['maxAggregateRows'] = 2;
        },
        'record-write source binding': (mutated) {
          final bindings =
              _transactionById(mutated, 'record_write')['sameSourceBindings']!
                  as List<Object?>;
          _object(
            _object(bindings.first, 'recordWrite.binding')['source'],
            'recordWrite.binding.source',
          )['parameter'] = 'business_date';
        },
        'record-write extra field': (mutated) {
          _transactionById(mutated, 'record_write')['timeoutMillis'] = 1;
        },
        'record-write missing field': (mutated) {
          _transactionById(
            mutated,
            'record_write',
          ).remove('sameSourceBindings');
        },
      };
      final accepted = <String>[];
      for (final mutation in mutations.entries) {
        final mutated = _clone(contract);
        mutation.value(mutated);
        if (_runCatchingValidation(mutated)) accepted.add(mutation.key);
      }

      expect(
        accepted,
        isEmpty,
        reason: 'accepted receiver mutations: $accepted',
      );
    },
  );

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
        'write_habit_reminder_configs',
        'write_habit_reminder_times',
        'write_scheduled_notifications_unconditionally',
        'write_reminder_runtime_sensitive_data',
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

  test(
    'column scalar grammar and fixed table shapes reject without digest',
    () {
      final mutations = <String, void Function(Map<String, Object?>)>{
        'column type scalar': (mutated) {
          _columnByName(mutated, 'habits', 'name')['type'] = 1;
        },
        'column nullable scalar': (mutated) {
          _columnByName(mutated, 'habits', 'name')['nullable'] = 'false';
        },
        'primary key scalar': (mutated) {
          _columnByName(mutated, 'habits', 'name')['primaryKeyPosition'] = '0';
        },
        'primary key negative': (mutated) {
          _columnByName(mutated, 'habits', 'name')['primaryKeyPosition'] = -1;
        },
        'primary key overflow': (mutated) {
          _columnByName(
            mutated,
            'schema_metadata',
            'schema_version',
          )['primaryKeyPosition'] = 4294967296;
        },
        'fixed metadata shape': (mutated) {
          _columnByName(mutated, 'schema_metadata', 'migrated_at_utc')['type'] =
              'TEXT';
        },
        'fixed notification shape': (mutated) {
          _columnByName(
            mutated,
            'scheduled_notifications',
            'source_time_id',
          )['nullable'] = false;
        },
      };
      final accepted = <String>[];
      for (final mutation in mutations.entries) {
        final mutated = _clone(contract);
        mutation.value(mutated);
        if (_runCatchingValidation(mutated)) accepted.add(mutation.key);
      }
      expect(accepted, isEmpty, reason: 'accepted column mutations: $accepted');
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

Map<String, Object?> _expectedOperationShape(
  String id,
  _ExpectedOperation operation,
) => <String, Object?>{
  'id': id,
  'action': operation.action,
  'transaction': operation.transaction,
  'table': operation.table,
  'columns': operation.columns,
  'predicates': operation.predicates,
  'resultCardinality': operation.resultCardinality,
  'updateColumns': operation.updateColumns,
};

const _expectedFiredAssignments = <Map<String, Object>>[
  {
    'column': 'status',
    'value': {'source': 'literal', 'value': 'fired'},
  },
  {
    'column': 'updated_at_utc',
    'value': {'source': 'parameter', 'parameter': 'updated_at_utc'},
  },
];

const _expectedSuppressedAssignments = <Map<String, Object>>[
  {
    'column': 'status',
    'value': {'source': 'literal', 'value': 'suppressed'},
  },
  {
    'column': 'terminal_reason',
    'value': {
      'source': 'parameter',
      'parameter': 'terminal_reason',
      'allowedValues': ['permission_blocked', 'channel_blocked'],
    },
  },
  {
    'column': 'updated_at_utc',
    'value': {'source': 'parameter', 'parameter': 'updated_at_utc'},
  },
];

const _expectedRuntimeParameters = <Map<String, Object>>[
  {'name': 'processed_generation', 'type': 'INTEGER', 'nullable': false},
  {
    'name': 'expected_completed_generation',
    'type': 'INTEGER',
    'nullable': false,
  },
  {'name': 'last_reconciled_at_utc', 'type': 'INTEGER', 'nullable': true},
  {'name': 'last_result', 'type': 'TEXT', 'nullable': false},
  {'name': 'last_error_code', 'type': 'TEXT', 'nullable': true},
  {'name': 'last_recovery_event', 'type': 'TEXT', 'nullable': true},
  {'name': 'last_recovery_at_utc', 'type': 'INTEGER', 'nullable': true},
  {'name': 'scheduled_count', 'type': 'INTEGER', 'nullable': false},
  {'name': 'retry_count', 'type': 'INTEGER', 'nullable': false},
  {'name': 'capacity_waiting_count', 'type': 'INTEGER', 'nullable': false},
  {'name': 'payload_version', 'type': 'INTEGER', 'nullable': false},
];

const _expectedRuntimeAssignments = <Map<String, Object>>[
  {
    'column': 'last_reconciled_at_utc',
    'value': {'source': 'parameter', 'parameter': 'last_reconciled_at_utc'},
  },
  {
    'column': 'last_result',
    'value': {'source': 'parameter', 'parameter': 'last_result'},
  },
  {
    'column': 'last_error_code',
    'value': {'source': 'parameter', 'parameter': 'last_error_code'},
  },
  {
    'column': 'last_recovery_event',
    'value': {'source': 'parameter', 'parameter': 'last_recovery_event'},
  },
  {
    'column': 'last_recovery_at_utc',
    'value': {'source': 'parameter', 'parameter': 'last_recovery_at_utc'},
  },
  {
    'column': 'scheduled_count',
    'value': {'source': 'parameter', 'parameter': 'scheduled_count'},
  },
  {
    'column': 'retry_count',
    'value': {'source': 'parameter', 'parameter': 'retry_count'},
  },
  {
    'column': 'capacity_waiting_count',
    'value': {'source': 'parameter', 'parameter': 'capacity_waiting_count'},
  },
  {
    'column': 'payload_version',
    'value': {'source': 'parameter', 'parameter': 'payload_version'},
  },
  {
    'column': 'completed_generation',
    'value': {'source': 'parameter', 'parameter': 'processed_generation'},
  },
];

const _systemRecoveryFutureReadId =
    'read_system_recovery_future_scheduled_notifications';
const _systemRecoveryGenerationReadId = 'read_system_recovery_generation';
const _systemRecoveryResetId = 'reset_failed_system_recovery_notification';
const _systemRecoveryRecordId = 'record_system_recovery_and_advance_generation';
const _systemGenerationAdvanceId = 'advance_system_generation';
const _systemGenerationReadId = 'read_system_generation';
const _systemRecoveryTransactionId = 'system_recovery_record_and_advance';
const _systemGenerationTransactionId = 'system_generation_advance';
const _widgetBindingRollbackTransactionId = 'widget_binding_rollback';
const _widgetBindingReconcileTransactionId = 'widget_binding_reconcile';
const _widgetRefreshSnapshotTransactionId = 'widget_refresh_snapshot';
const _maximumGeneration = 9223372036854775807;
const _widgetOperationIds = <String>{
  'read_widget_bindings',
  'read_widget_binding_epoch',
  'read_widget_binding_habit',
  'upsert_widget_binding',
  'read_widget_reconcile_binding',
  'read_widget_reconcile_habit',
  'reconcile_widget_binding',
  'delete_widget_binding',
  'read_widget_rollback_habit',
  'rollback_delete_widget_binding',
  'rollback_restore_widget_binding',
  'read_widget_reminder_configs',
  'read_widget_reminder_times',
  'read_widget_week_records',
  'read_widget_week_schedule_versions',
  'read_widget_week_pauses',
  'read_widget_refresh_bindings',
  'read_widget_refresh_rollover_setting',
  'read_widget_refresh_today_habits',
  'read_widget_refresh_today_schedule_versions',
  'read_widget_refresh_today_pauses',
  'read_widget_refresh_today_records',
  'read_widget_refresh_reminder_configs',
  'read_widget_refresh_reminder_times',
  'read_widget_refresh_week_records_batch',
  'read_widget_refresh_week_schedule_versions_batch',
  'read_widget_refresh_week_pauses_batch',
  'read_widget_record_habit',
  'read_widget_record_schedule',
  'read_widget_record_pause',
  'read_widget_record_current',
  'read_widget_record_operation',
  'read_widget_record_generation',
  'read_widget_requested_generation',
};

const _systemRecoveryOperationIds = <String>{
  _systemRecoveryFutureReadId,
  _systemRecoveryGenerationReadId,
  _systemRecoveryResetId,
  _systemRecoveryRecordId,
  _systemGenerationAdvanceId,
  _systemGenerationReadId,
};
const _expectedKotlinGatewayOperationIds = <String>{
  ...kotlinGatewayAllowedOperationIds,
  ..._systemRecoveryOperationIds,
};
const _anniversaryReminderSnapshotOperationIds = <String>[
  'read_reminder_planning_anniversaries',
  'read_reminder_planning_anniversary_reminders',
];
const _expectedAnniversaryReminderOperationShapes =
    <String, Map<String, Object>>{
      'read_reminder_planning_anniversaries': {
        'id': 'read_reminder_planning_anniversaries',
        'action': 'select',
        'transaction': databaseContractAnniversaryReminderSnapshotTransactionId,
        'table': 'anniversaries',
        'columns': [
          'id',
          'name',
          'calendar_type',
          'year',
          'month',
          'day',
          'is_leap_month',
          'repeat_yearly',
          'color_token',
          'sort_order',
          'status',
          'created_at_utc',
          'updated_at_utc',
        ],
        'predicates': [
          {
            'column': 'status',
            'operator': 'equals',
            'operand': {'source': 'literal', 'value': 'active'},
          },
        ],
        'resultCardinality': 'many',
        'updateColumns': <String>[],
      },
      'read_reminder_planning_anniversary_reminders': {
        'id': 'read_reminder_planning_anniversary_reminders',
        'action': 'select',
        'transaction': databaseContractAnniversaryReminderSnapshotTransactionId,
        'table': 'anniversary_reminders',
        'columns': [
          'id',
          'anniversary_id',
          'days_before',
          'minute_of_day',
          'enabled',
          'created_at_utc',
          'updated_at_utc',
        ],
        'predicates': [
          {
            'column': 'anniversary_id',
            'operator': 'in',
            'operand': {
              'source': 'parameter',
              'parameter': 'active_anniversary_ids',
            },
          },
          {
            'column': 'enabled',
            'operator': 'equals',
            'operand': {'source': 'literal', 'value': 1},
          },
        ],
        'resultCardinality': 'many',
        'updateColumns': <String>[],
      },
    };
const _anniversaryReminderSnapshotSql = <String, String>{
  'read_reminder_planning_anniversaries':
      'SELECT id, name, calendar_type, year, month, day, is_leap_month, '
      'repeat_yearly, color_token, sort_order, status, created_at_utc, '
      "updated_at_utc FROM anniversaries WHERE status = 'active' "
      'ORDER BY sort_order ASC, id ASC',
  'read_reminder_planning_anniversary_reminders':
      'SELECT id, anniversary_id, days_before, minute_of_day, enabled, '
      'created_at_utc, updated_at_utc FROM anniversary_reminders WHERE '
      'anniversary_id IN (SELECT value FROM json_each(?)) AND enabled = 1 '
      'ORDER BY anniversary_id ASC, id ASC',
};
const _expectedAnniversaryReminderSnapshotTransaction = <String, Object>{
  'id': databaseContractAnniversaryReminderSnapshotTransactionId,
  'mode': 'short',
  'atomic': true,
  'readOnly': true,
  'orderedOperationIds': _anniversaryReminderSnapshotOperationIds,
  'optionalOperationGroups': [
    {
      'condition': 'has_active_anniversaries',
      'whenFalse': 'skip_group',
      'operationIds': ['read_reminder_planning_anniversary_reminders'],
    },
  ],
  'maximumExecutionsPerOperation': 1,
  'jsonArrayParameters': [
    {
      'parameter': 'active_anniversary_ids',
      'acceptedJsonType': 'array',
      'elementType': 'non_blank_string',
      'minimumItems': 1,
      'maximumItems': 500,
      'uniqueItems': true,
      'rejectUnknownFields': true,
    },
  ],
  'sameSourceBindings': [
    {
      'source': {'source': 'parameter', 'parameter': 'active_anniversary_ids'},
      'targets': [
        {
          'operationId': 'read_reminder_planning_anniversary_reminders',
          'column': 'anniversary_id',
        },
      ],
    },
  ],
  'exactSqlByOperationId': _anniversaryReminderSnapshotSql,
  'payloadShape': {
    'ownerTypeLiteral': 'anniversary',
    'payloadVersion': 2,
    'exactFields': [
      'ownerType',
      'ownerId',
      'name',
      'occurrenceDate',
      'payloadVersion',
      'scheduleRevision',
    ],
    'nullableFields': ['name'],
    'maximumUtf8Bytes': 1024,
  },
};
const _allowedPredicateOperators = <String>{
  ...kotlinGatewayAllowedPredicateOperators,
  'greater_than',
};
const _expectedSystemRecoveryFutureRead = <String, Object>{
  'id': _systemRecoveryFutureReadId,
  'action': 'select',
  'transaction': 'none',
  'table': 'scheduled_notifications',
  'columns': [
    'id',
    'fire_at_utc',
    'expires_at_utc',
    'status',
    'schedule_revision',
    'scheduled_mode',
    'payload_version',
    'payload',
  ],
  'predicates': [
    {
      'column': 'status',
      'operator': 'equals',
      'operand': {'source': 'literal', 'value': 'scheduled'},
    },
    {
      'column': 'fire_at_utc',
      'operator': 'greater_than',
      'operand': {'source': 'parameter', 'parameter': 'now_utc'},
    },
  ],
  'resultCardinality': 'many',
  'updateColumns': [],
};

const _expectedSystemRecoveryGenerationRead = <String, Object>{
  'id': _systemRecoveryGenerationReadId,
  'action': 'select',
  'transaction': _systemRecoveryTransactionId,
  'table': 'reminder_runtime_state',
  'columns': ['singleton_id', 'requested_generation'],
  'predicates': [
    {
      'column': 'singleton_id',
      'operator': 'equals',
      'operand': {'source': 'literal', 'value': 1},
    },
  ],
  'resultCardinality': 'exactly_one',
  'updateColumns': [],
};

const _expectedSystemGenerationRead = <String, Object>{
  'id': _systemGenerationReadId,
  'action': 'select',
  'transaction': _systemGenerationTransactionId,
  'table': 'reminder_runtime_state',
  'columns': ['singleton_id', 'requested_generation'],
  'predicates': [
    {
      'column': 'singleton_id',
      'operator': 'equals',
      'operand': {'source': 'literal', 'value': 1},
    },
  ],
  'resultCardinality': 'exactly_one',
  'updateColumns': [],
};

const _expectedSystemRecoveryReset = <String, Object>{
  'id': _systemRecoveryResetId,
  'action': 'update_conditional',
  'transaction': _systemRecoveryTransactionId,
  'table': 'scheduled_notifications',
  'columns': [
    'id',
    'status',
    'schedule_revision',
    'scheduled_mode',
    'updated_at_utc',
  ],
  'predicates': [
    {
      'column': 'id',
      'operator': 'equals',
      'operand': {'source': 'parameter', 'parameter': 'id'},
    },
    {
      'column': 'status',
      'operator': 'equals',
      'operand': {'source': 'literal', 'value': 'scheduled'},
    },
    {
      'column': 'schedule_revision',
      'operator': 'equals',
      'operand': {'source': 'parameter', 'parameter': 'schedule_revision'},
    },
  ],
  'resultCardinality': 'exactly_one',
  'updateColumns': ['status', 'scheduled_mode', 'updated_at_utc'],
  'parameters': [
    {'name': 'id', 'type': 'TEXT', 'nullable': false},
    {'name': 'schedule_revision', 'type': 'INTEGER', 'nullable': false},
    {'name': 'updated_at_utc', 'type': 'INTEGER', 'nullable': false},
  ],
  'assignments': [
    {
      'column': 'status',
      'value': {'source': 'literal', 'value': 'planned'},
    },
    {
      'column': 'scheduled_mode',
      'value': {'source': 'literal', 'value': null},
    },
    {
      'column': 'updated_at_utc',
      'value': {'source': 'parameter', 'parameter': 'updated_at_utc'},
    },
  ],
};

const _generationPredicates = <Map<String, Object>>[
  {
    'column': 'singleton_id',
    'operator': 'equals',
    'operand': {'source': 'literal', 'value': 1},
  },
  {
    'column': 'requested_generation',
    'operator': 'equals',
    'operand': {'source': 'parameter', 'parameter': 'expected_generation'},
  },
  {
    'column': 'requested_generation',
    'operator': 'less_than',
    'operand': {'source': 'literal', 'value': _maximumGeneration},
  },
];

const _expectedSystemRecoveryRecord = <String, Object>{
  'id': _systemRecoveryRecordId,
  'action': 'update_conditional',
  'transaction': _systemRecoveryTransactionId,
  'table': 'reminder_runtime_state',
  'columns': [
    'singleton_id',
    'last_recovery_event',
    'last_recovery_at_utc',
    'requested_generation',
  ],
  'predicates': _generationPredicates,
  'resultCardinality': 'exactly_one',
  'updateColumns': [
    'last_recovery_event',
    'last_recovery_at_utc',
    'requested_generation',
  ],
  'parameters': [
    {'name': 'expected_generation', 'type': 'INTEGER', 'nullable': false},
    {'name': 'next_generation', 'type': 'INTEGER', 'nullable': false},
    {'name': 'recovery_event', 'type': 'TEXT', 'nullable': false},
    {'name': 'now_utc', 'type': 'INTEGER', 'nullable': false},
  ],
  'assignments': [
    {
      'column': 'last_recovery_event',
      'value': {
        'source': 'parameter',
        'parameter': 'recovery_event',
        'allowedValues': [
          'boot',
          'time_changed',
          'timezone_changed',
          'exact_alarm_permission_changed',
        ],
      },
    },
    {
      'column': 'last_recovery_at_utc',
      'value': {'source': 'parameter', 'parameter': 'now_utc'},
    },
    {
      'column': 'requested_generation',
      'value': {'source': 'parameter', 'parameter': 'next_generation'},
    },
  ],
};

const _expectedSystemGenerationAdvance = <String, Object>{
  'id': _systemGenerationAdvanceId,
  'action': 'update_conditional',
  'transaction': _systemGenerationTransactionId,
  'table': 'reminder_runtime_state',
  'columns': ['singleton_id', 'requested_generation'],
  'predicates': _generationPredicates,
  'resultCardinality': 'exactly_one',
  'updateColumns': ['requested_generation'],
  'parameters': [
    {'name': 'expected_generation', 'type': 'INTEGER', 'nullable': false},
    {'name': 'next_generation', 'type': 'INTEGER', 'nullable': false},
  ],
  'assignments': [
    {
      'column': 'requested_generation',
      'value': {'source': 'parameter', 'parameter': 'next_generation'},
    },
  ],
};

const _generationAdvanceShape = <String, Object>{
  'expectedParameter': 'expected_generation',
  'nextParameter': 'next_generation',
  'relation': 'exact_successor',
  'maximumValue': _maximumGeneration,
};

const _expectedSystemRecoveryTransaction = <String, Object>{
  'id': _systemRecoveryTransactionId,
  'mode': 'short',
  'atomic': true,
  'orderedOperationIds': [
    _systemRecoveryGenerationReadId,
    _systemRecoveryResetId,
    _systemRecoveryRecordId,
  ],
  'repeatableOperationId': _systemRecoveryResetId,
  'minimumRepeatCount': 0,
  'maximumRepeatCount': 128,
  'expectedAffectedRowsPerWrite': 1,
  'rollbackOnUnexpectedAffectedRows': true,
  'generationAdvance': _generationAdvanceShape,
};

const _expectedSystemGenerationTransaction = <String, Object>{
  'id': _systemGenerationTransactionId,
  'mode': 'short',
  'atomic': true,
  'orderedOperationIds': [_systemGenerationReadId, _systemGenerationAdvanceId],
  'expectedAffectedRowsPerWrite': 1,
  'rollbackOnUnexpectedAffectedRows': true,
  'generationAdvance': _generationAdvanceShape,
};

const _receiverOperationIds = <String>{
  'read_receiver_trigger_scheduled_notification',
  'read_receiver_delivery_candidates',
  'receiver_suppress_scheduled_notification',
  'receiver_mark_scheduled_notification_fired',
};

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
  'read_widget_bindings': (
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
    predicates: [],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_binding_epoch': (
    action: 'select',
    table: 'widget_bindings',
    transaction: databaseContractWidgetBindingUpsertTransactionId,
    columns: ['platform_widget_id', 'updated_at_utc'],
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
  'read_widget_binding_habit': (
    action: 'select',
    table: 'habits',
    transaction: databaseContractWidgetBindingUpsertTransactionId,
    columns: ['id', 'status'],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'active'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'upsert_widget_binding': (
    action: 'upsert_single',
    table: 'widget_bindings',
    transaction: databaseContractWidgetBindingUpsertTransactionId,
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
    resultCardinality: 'exactly_one',
    updateColumns: ['kind', 'habit_id', 'size_class', 'updated_at_utc'],
  ),
  'read_widget_reconcile_binding': (
    action: 'select',
    table: 'widget_bindings',
    transaction: _widgetBindingReconcileTransactionId,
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
  'read_widget_reconcile_habit': (
    action: 'select',
    table: 'habits',
    transaction: _widgetBindingReconcileTransactionId,
    columns: ['id', 'status'],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'active'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'reconcile_widget_binding': (
    action: 'upsert_single',
    table: 'widget_bindings',
    transaction: _widgetBindingReconcileTransactionId,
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
    resultCardinality: 'exactly_one',
    updateColumns: ['kind', 'habit_id', 'size_class', 'updated_at_utc'],
  ),
  'delete_widget_binding': (
    action: 'delete_single',
    table: 'widget_bindings',
    transaction: databaseContractWidgetBindingDeleteTransactionId,
    columns: ['platform_widget_id', 'kind', 'updated_at_utc'],
    predicates: [
      {
        'column': 'platform_widget_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'platform_widget_id'},
      },
      {
        'column': 'kind',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'kind'},
      },
      {
        'column': 'updated_at_utc',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'updated_at_utc'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'read_widget_rollback_habit': (
    action: 'select',
    table: 'habits',
    transaction: _widgetBindingRollbackTransactionId,
    columns: ['id', 'status'],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'active'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'rollback_delete_widget_binding': (
    action: 'delete_single',
    table: 'widget_bindings',
    transaction: _widgetBindingRollbackTransactionId,
    columns: ['platform_widget_id', 'kind', 'updated_at_utc'],
    predicates: [
      {
        'column': 'platform_widget_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'platform_widget_id'},
      },
      {
        'column': 'kind',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'kind'},
      },
      {
        'column': 'updated_at_utc',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'updated_at_utc'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'rollback_restore_widget_binding': (
    action: 'insert_single',
    table: 'widget_bindings',
    transaction: _widgetBindingRollbackTransactionId,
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
    resultCardinality: 'exactly_one',
    updateColumns: [],
  ),
  'read_widget_reminder_configs': (
    action: 'select',
    table: 'habit_reminder_configs',
    transaction: 'none',
    columns: [
      'habit_id',
      'enabled',
      'follow_up_count',
      'follow_up_interval_minutes',
    ],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'habit_ids'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_reminder_times': (
    action: 'select',
    table: 'habit_reminder_times',
    transaction: 'none',
    columns: ['id', 'habit_id', 'minute_of_day'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'habit_ids'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_week_records': (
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
        'operator': 'greater_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_start'},
      },
      {
        'column': 'business_date',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_end'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_week_schedule_versions': (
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
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
      {
        'column': 'effective_from',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_end'},
      },
      {
        'column': 'effective_until',
        'operator': 'is_null_or_greater_than',
        'operand': {'source': 'parameter', 'parameter': 'week_start'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_week_pauses': (
    action: 'select',
    table: 'habit_pauses',
    transaction: 'none',
    columns: ['id', 'habit_id', 'starts_on', 'ends_on'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
      {
        'column': 'starts_on',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_end'},
      },
      {
        'column': 'ends_on',
        'operator': 'is_null_or_greater_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_start'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_refresh_bindings': (
    action: 'select',
    table: 'widget_bindings',
    transaction: _widgetRefreshSnapshotTransactionId,
    columns: [
      'platform_widget_id',
      'kind',
      'habit_id',
      'size_class',
      'updated_at_utc',
    ],
    predicates: [],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_refresh_rollover_setting': (
    action: 'select',
    table: 'app_settings',
    transaction: _widgetRefreshSnapshotTransactionId,
    columns: ['key', 'value_json'],
    predicates: [
      {
        'column': 'key',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'rollover_minute'},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: [],
  ),
  'read_widget_refresh_today_habits': (
    action: 'select',
    table: 'habits',
    transaction: _widgetRefreshSnapshotTransactionId,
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
  'read_widget_refresh_today_schedule_versions': (
    action: 'select',
    table: 'habit_schedule_versions',
    transaction: _widgetRefreshSnapshotTransactionId,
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
        'operand': {'source': 'parameter', 'parameter': 'today_habit_ids'},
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
  'read_widget_refresh_today_pauses': (
    action: 'select',
    table: 'habit_pauses',
    transaction: _widgetRefreshSnapshotTransactionId,
    columns: ['habit_id', 'starts_on', 'ends_on'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'today_habit_ids'},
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
  'read_widget_refresh_today_records': (
    action: 'select',
    table: 'habit_records',
    transaction: _widgetRefreshSnapshotTransactionId,
    columns: ['habit_id', 'business_date', 'value_milli', 'is_complete'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'today_habit_ids'},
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
  'read_widget_refresh_reminder_configs': (
    action: 'select',
    table: 'habit_reminder_configs',
    transaction: _widgetRefreshSnapshotTransactionId,
    columns: [
      'habit_id',
      'enabled',
      'follow_up_count',
      'follow_up_interval_minutes',
    ],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'today_habit_ids'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_refresh_reminder_times': (
    action: 'select',
    table: 'habit_reminder_times',
    transaction: _widgetRefreshSnapshotTransactionId,
    columns: ['id', 'habit_id', 'minute_of_day'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'today_habit_ids'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_refresh_week_records_batch': (
    action: 'select',
    table: 'habit_records',
    transaction: _widgetRefreshSnapshotTransactionId,
    columns: ['habit_id', 'business_date', 'value_milli', 'is_complete'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'single_habit_ids'},
      },
      {
        'column': 'business_date',
        'operator': 'greater_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_start'},
      },
      {
        'column': 'business_date',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_end'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_refresh_week_schedule_versions_batch': (
    action: 'select',
    table: 'habit_schedule_versions',
    transaction: _widgetRefreshSnapshotTransactionId,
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
        'operand': {'source': 'parameter', 'parameter': 'single_habit_ids'},
      },
      {
        'column': 'effective_from',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_end'},
      },
      {
        'column': 'effective_until',
        'operator': 'is_null_or_greater_than',
        'operand': {'source': 'parameter', 'parameter': 'week_start'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_refresh_week_pauses_batch': (
    action: 'select',
    table: 'habit_pauses',
    transaction: _widgetRefreshSnapshotTransactionId,
    columns: ['id', 'habit_id', 'starts_on', 'ends_on'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'in',
        'operand': {'source': 'parameter', 'parameter': 'single_habit_ids'},
      },
      {
        'column': 'starts_on',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_end'},
      },
      {
        'column': 'ends_on',
        'operator': 'is_null_or_greater_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'week_start'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_widget_record_habit': (
    action: 'select',
    table: 'habits',
    transaction: 'record_write',
    columns: [
      'id',
      'record_type',
      'target_value_milli',
      'widget_step_milli',
      'status',
      'starts_on',
    ],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
      },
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
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'read_widget_record_schedule': (
    action: 'select',
    table: 'habit_schedule_versions',
    transaction: 'record_write',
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
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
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
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'read_widget_record_pause': (
    action: 'select',
    table: 'habit_pauses',
    transaction: 'record_write',
    columns: ['id', 'habit_id', 'starts_on', 'ends_on'],
    predicates: [
      {
        'column': 'habit_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'habit_id'},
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
  'read_widget_record_current': (
    action: 'select',
    table: 'habit_records',
    transaction: 'record_write',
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
  'read_widget_record_operation': (
    action: 'select',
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
    resultCardinality: 'exactly_one',
    updateColumns: [],
  ),
  'read_widget_record_generation': (
    action: 'select',
    table: 'reminder_runtime_state',
    transaction: 'record_write',
    columns: ['singleton_id', 'requested_generation'],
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
  'read_widget_requested_generation': (
    action: 'select',
    table: 'reminder_runtime_state',
    transaction: 'none',
    columns: ['singleton_id', 'requested_generation'],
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
  'read_due_scheduled_notifications': (
    action: 'select',
    table: 'scheduled_notifications',
    transaction: 'none',
    columns: [
      'id',
      'owner_type',
      'owner_id',
      'source_time_id',
      'business_date',
      'fire_at_utc',
      'expires_at_utc',
      'kind',
      'sequence',
      'status',
      'schedule_revision',
      'scheduled_mode',
      'payload_version',
      'payload',
    ],
    predicates: [
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'fire_at_utc',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'now_utc'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_future_scheduled_notifications': (
    action: 'select',
    table: 'scheduled_notifications',
    transaction: 'none',
    columns: [
      'id',
      'fire_at_utc',
      'expires_at_utc',
      'status',
      'schedule_revision',
      'scheduled_mode',
      'payload_version',
      'payload',
    ],
    predicates: [
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'fire_at_utc',
        'operator': 'greater_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'now_utc'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'mark_scheduled_notification_fired': (
    action: 'update_conditional',
    table: 'scheduled_notifications',
    transaction: 'none',
    columns: ['id', 'status', 'schedule_revision', 'updated_at_utc'],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'schedule_revision',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'schedule_revision'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: ['status', 'updated_at_utc'],
  ),
  'suppress_scheduled_notification': (
    action: 'update_conditional',
    table: 'scheduled_notifications',
    transaction: 'none',
    columns: [
      'id',
      'status',
      'schedule_revision',
      'terminal_reason',
      'updated_at_utc',
    ],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'schedule_revision',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'schedule_revision'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: ['status', 'terminal_reason', 'updated_at_utc'],
  ),
  'read_receiver_trigger_scheduled_notification': (
    action: 'select',
    table: 'scheduled_notifications',
    transaction: 'receiver_delivery_claim',
    columns: [
      'id',
      'owner_type',
      'owner_id',
      'source_time_id',
      'business_date',
      'fire_at_utc',
      'expires_at_utc',
      'kind',
      'sequence',
      'status',
      'schedule_revision',
      'scheduled_mode',
      'payload_version',
      'payload',
    ],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'schedule_revision',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'schedule_revision'},
      },
      {
        'column': 'fire_at_utc',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'now_utc'},
      },
    ],
    resultCardinality: 'zero_or_one',
    updateColumns: [],
  ),
  'read_receiver_delivery_candidates': (
    action: 'select',
    table: 'scheduled_notifications',
    transaction: 'receiver_delivery_claim',
    columns: [
      'id',
      'owner_type',
      'owner_id',
      'source_time_id',
      'business_date',
      'fire_at_utc',
      'expires_at_utc',
      'kind',
      'sequence',
      'status',
      'schedule_revision',
      'scheduled_mode',
      'payload_version',
      'payload',
    ],
    predicates: [
      {
        'column': 'owner_type',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'owner_type'},
      },
      {
        'column': 'owner_id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'owner_id'},
      },
      {
        'column': 'business_date',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'business_date'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'fire_at_utc',
        'operator': 'less_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'now_utc'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'receiver_suppress_scheduled_notification': (
    action: 'update_conditional',
    table: 'scheduled_notifications',
    transaction: 'receiver_delivery_claim',
    columns: [
      'id',
      'status',
      'schedule_revision',
      'terminal_reason',
      'updated_at_utc',
    ],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'schedule_revision',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'schedule_revision'},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: ['status', 'terminal_reason', 'updated_at_utc'],
  ),
  'receiver_mark_scheduled_notification_fired': (
    action: 'update_conditional',
    table: 'scheduled_notifications',
    transaction: 'receiver_delivery_claim',
    columns: ['id', 'status', 'schedule_revision', 'updated_at_utc'],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'schedule_revision',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'schedule_revision'},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: ['status', 'updated_at_utc'],
  ),
  _systemRecoveryFutureReadId: (
    action: 'select',
    table: 'scheduled_notifications',
    transaction: 'none',
    columns: [
      'id',
      'fire_at_utc',
      'expires_at_utc',
      'status',
      'schedule_revision',
      'scheduled_mode',
      'payload_version',
      'payload',
    ],
    predicates: [
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'fire_at_utc',
        'operator': 'greater_than',
        'operand': {'source': 'parameter', 'parameter': 'now_utc'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  _systemRecoveryGenerationReadId: (
    action: 'select',
    table: 'reminder_runtime_state',
    transaction: _systemRecoveryTransactionId,
    columns: ['singleton_id', 'requested_generation'],
    predicates: [
      {
        'column': 'singleton_id',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 1},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: [],
  ),
  _systemRecoveryResetId: (
    action: 'update_conditional',
    table: 'scheduled_notifications',
    transaction: _systemRecoveryTransactionId,
    columns: [
      'id',
      'status',
      'schedule_revision',
      'scheduled_mode',
      'updated_at_utc',
    ],
    predicates: [
      {
        'column': 'id',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'id'},
      },
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'scheduled'},
      },
      {
        'column': 'schedule_revision',
        'operator': 'equals',
        'operand': {'source': 'parameter', 'parameter': 'schedule_revision'},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: ['status', 'scheduled_mode', 'updated_at_utc'],
  ),
  _systemRecoveryRecordId: (
    action: 'update_conditional',
    table: 'reminder_runtime_state',
    transaction: _systemRecoveryTransactionId,
    columns: [
      'singleton_id',
      'last_recovery_event',
      'last_recovery_at_utc',
      'requested_generation',
    ],
    predicates: _generationPredicates,
    resultCardinality: 'exactly_one',
    updateColumns: [
      'last_recovery_event',
      'last_recovery_at_utc',
      'requested_generation',
    ],
  ),
  _systemGenerationReadId: (
    action: 'select',
    table: 'reminder_runtime_state',
    transaction: _systemGenerationTransactionId,
    columns: ['singleton_id', 'requested_generation'],
    predicates: [
      {
        'column': 'singleton_id',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 1},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: [],
  ),
  _systemGenerationAdvanceId: (
    action: 'update_conditional',
    table: 'reminder_runtime_state',
    transaction: _systemGenerationTransactionId,
    columns: ['singleton_id', 'requested_generation'],
    predicates: _generationPredicates,
    resultCardinality: 'exactly_one',
    updateColumns: ['requested_generation'],
  ),
  'read_reminder_runtime_state': (
    action: 'select',
    table: 'reminder_runtime_state',
    transaction: 'none',
    columns: [
      'singleton_id',
      'last_reconciled_at_utc',
      'last_result',
      'last_error_code',
      'last_recovery_event',
      'last_recovery_at_utc',
      'scheduled_count',
      'retry_count',
      'capacity_waiting_count',
      'payload_version',
      'requested_generation',
      'completed_generation',
    ],
    predicates: [
      {
        'column': 'singleton_id',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 1},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: [],
  ),
  'update_reminder_runtime_state': (
    action: 'update_conditional',
    table: 'reminder_runtime_state',
    transaction: 'none',
    columns: [
      'singleton_id',
      'last_reconciled_at_utc',
      'last_result',
      'last_error_code',
      'last_recovery_event',
      'last_recovery_at_utc',
      'scheduled_count',
      'retry_count',
      'capacity_waiting_count',
      'payload_version',
      'requested_generation',
      'completed_generation',
    ],
    predicates: [
      {
        'column': 'singleton_id',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 1},
      },
      {
        'column': 'requested_generation',
        'operator': 'greater_than_or_equal',
        'operand': {'source': 'parameter', 'parameter': 'processed_generation'},
      },
      {
        'column': 'completed_generation',
        'operator': 'equals',
        'operand': {
          'source': 'parameter',
          'parameter': 'expected_completed_generation',
        },
      },
      {
        'column': 'completed_generation',
        'operator': 'less_than',
        'operand': {'source': 'parameter', 'parameter': 'processed_generation'},
      },
    ],
    resultCardinality: 'exactly_one',
    updateColumns: [
      'last_reconciled_at_utc',
      'last_result',
      'last_error_code',
      'last_recovery_event',
      'last_recovery_at_utc',
      'scheduled_count',
      'retry_count',
      'capacity_waiting_count',
      'payload_version',
      'completed_generation',
    ],
  ),
  'read_reminder_planning_anniversaries': (
    action: 'select',
    table: 'anniversaries',
    transaction: databaseContractAnniversaryReminderSnapshotTransactionId,
    columns: [
      'id',
      'name',
      'calendar_type',
      'year',
      'month',
      'day',
      'is_leap_month',
      'repeat_yearly',
      'color_token',
      'sort_order',
      'status',
      'created_at_utc',
      'updated_at_utc',
    ],
    predicates: [
      {
        'column': 'status',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 'active'},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
  'read_reminder_planning_anniversary_reminders': (
    action: 'select',
    table: 'anniversary_reminders',
    transaction: databaseContractAnniversaryReminderSnapshotTransactionId,
    columns: [
      'id',
      'anniversary_id',
      'days_before',
      'minute_of_day',
      'enabled',
      'created_at_utc',
      'updated_at_utc',
    ],
    predicates: [
      {
        'column': 'anniversary_id',
        'operator': 'in',
        'operand': {
          'source': 'parameter',
          'parameter': 'active_anniversary_ids',
        },
      },
      {
        'column': 'enabled',
        'operator': 'equals',
        'operand': {'source': 'literal', 'value': 1},
      },
    ],
    resultCardinality: 'many',
    updateColumns: [],
  ),
};

const _expectedRecordWriteBindings = <Map<String, Object>>[
  {
    'source': {'source': 'parameter', 'parameter': 'habit_id'},
    'targets': [
      {'operationId': 'register_record_operation', 'column': 'habit_id'},
      {'operationId': 'read_widget_record_operation', 'column': 'habit_id'},
      {'operationId': 'read_widget_record_habit', 'column': 'id'},
      {'operationId': 'read_widget_record_schedule', 'column': 'habit_id'},
      {'operationId': 'read_widget_record_pause', 'column': 'habit_id'},
      {'operationId': 'read_widget_record_current', 'column': 'habit_id'},
      {'operationId': 'upsert_habit_record', 'column': 'habit_id'},
    ],
  },
  {
    'source': {'source': 'parameter', 'parameter': 'business_date'},
    'targets': [
      {'operationId': 'register_record_operation', 'column': 'business_date'},
      {
        'operationId': 'read_widget_record_operation',
        'column': 'business_date',
      },
      {'operationId': 'read_widget_record_habit', 'column': 'starts_on'},
      {
        'operationId': 'read_widget_record_schedule',
        'column': 'effective_from',
      },
      {
        'operationId': 'read_widget_record_schedule',
        'column': 'effective_until',
      },
      {'operationId': 'read_widget_record_pause', 'column': 'starts_on'},
      {'operationId': 'read_widget_record_pause', 'column': 'ends_on'},
      {'operationId': 'read_widget_record_current', 'column': 'business_date'},
      {'operationId': 'upsert_habit_record', 'column': 'business_date'},
    ],
  },
  {
    'source': {'source': 'parameter', 'parameter': 'write_source'},
    'targets': [
      {'operationId': 'register_record_operation', 'column': 'write_source'},
      {'operationId': 'read_widget_record_operation', 'column': 'write_source'},
      {'operationId': 'upsert_habit_record', 'column': 'write_source'},
    ],
  },
];

const _expectedRecordWriteTransaction = <String, Object>{
  'id': databaseContractRecordWriteTransactionId,
  'mode': 'short',
  'atomic': true,
  'orderedOperationIds': [
    'register_record_operation',
    'read_widget_record_operation',
    'read_widget_record_habit',
    'read_widget_record_schedule',
    'read_widget_record_pause',
    'read_widget_record_current',
    'read_widget_record_generation',
    'upsert_habit_record',
  ],
  'duplicateOperationBehavior': 'validate_receipt_then_no_op',
  'duplicateValidationOperationId': 'read_widget_record_operation',
  'duplicateValidationColumns': [
    'operation_id',
    'habit_id',
    'business_date',
    'operation_type',
    'operand_milli',
    'write_source',
  ],
  'duplicateStopsAfterOperationId': 'read_widget_record_operation',
  'affectedRowsByOutcome': {
    'applied': {
      'register_record_operation': 1,
      'upsert_habit_record': 1,
      'total': 2,
    },
    'duplicate': {
      'register_record_operation': 0,
      'upsert_habit_record': 0,
      'total': 0,
    },
  },
  'rollbackOnUnexpectedAffectedRows': true,
  'duplicateOperationAdvancesGeneration': false,
  'generationAdvanceAuthority': 'schema_v3_habit_records_trigger',
  'sameSourceBindings': _expectedRecordWriteBindings,
};

const _expectedLegacyRecordWriteTransaction = <String, Object>{
  'id': databaseContractRecordWriteTransactionId,
  'mode': 'short',
  'atomic': true,
  'orderedOperationIds': ['register_record_operation', 'upsert_habit_record'],
  'duplicateOperationBehavior': 'no_op_entire_transaction',
  'maxAggregateRows': 1,
  'sameSourceBindings': <Map<String, Object>>[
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
  ],
};

final _expectedWidgetOperationShapes = <String, Map<String, Object?>>{
  for (final operationId in _widgetOperationIds)
    operationId: _expectedOperationShape(
      operationId,
      _expectedOperations[operationId]!,
    ),
};

const _widgetRefreshSnapshotOperationIds = <String>[
  'read_widget_refresh_bindings',
  'read_widget_refresh_rollover_setting',
  'read_widget_refresh_today_habits',
  'read_widget_refresh_today_schedule_versions',
  'read_widget_refresh_today_pauses',
  'read_widget_refresh_today_records',
  'read_widget_refresh_reminder_configs',
  'read_widget_refresh_reminder_times',
  'read_widget_refresh_week_records_batch',
  'read_widget_refresh_week_schedule_versions_batch',
  'read_widget_refresh_week_pauses_batch',
];

const _widgetRefreshSnapshotSql = <String, String>{
  'read_widget_refresh_bindings':
      'SELECT platform_widget_id, kind, habit_id, size_class, updated_at_utc FROM widget_bindings',
  'read_widget_refresh_rollover_setting':
      "SELECT key, value_json FROM app_settings WHERE key = 'rollover_minute'",
  'read_widget_refresh_today_habits':
      "SELECT id, name, record_type, unit, target_value_milli, widget_step_milli, color_token, sort_order, status, starts_on FROM habits WHERE status = 'active' AND starts_on <= ?",
  'read_widget_refresh_today_schedule_versions':
      'SELECT id, habit_id, kind, weekdays_mask, weekly_target_days, daily_target_value_milli, effective_from, effective_until FROM habit_schedule_versions WHERE habit_id IN (SELECT value FROM json_each(?)) AND effective_from <= ? AND (effective_until IS NULL OR effective_until > ?)',
  'read_widget_refresh_today_pauses':
      'SELECT habit_id, starts_on, ends_on FROM habit_pauses WHERE habit_id IN (SELECT value FROM json_each(?)) AND starts_on <= ? AND (ends_on IS NULL OR ends_on >= ?)',
  'read_widget_refresh_today_records':
      'SELECT habit_id, business_date, value_milli, is_complete FROM habit_records WHERE habit_id IN (SELECT value FROM json_each(?)) AND business_date = ?',
  'read_widget_refresh_reminder_configs':
      'SELECT habit_id, enabled, follow_up_count, follow_up_interval_minutes FROM habit_reminder_configs WHERE habit_id IN (SELECT value FROM json_each(?))',
  'read_widget_refresh_reminder_times':
      'SELECT id, habit_id, minute_of_day FROM habit_reminder_times WHERE habit_id IN (SELECT value FROM json_each(?))',
  'read_widget_refresh_week_records_batch':
      'SELECT habit_id, business_date, value_milli, is_complete FROM habit_records WHERE habit_id IN (SELECT value FROM json_each(?)) AND business_date >= ? AND business_date <= ?',
  'read_widget_refresh_week_schedule_versions_batch':
      'SELECT id, habit_id, kind, weekdays_mask, weekly_target_days, daily_target_value_milli, effective_from, effective_until FROM habit_schedule_versions WHERE habit_id IN (SELECT value FROM json_each(?)) AND effective_from <= ? AND (effective_until IS NULL OR effective_until > ?)',
  'read_widget_refresh_week_pauses_batch':
      'SELECT id, habit_id, starts_on, ends_on FROM habit_pauses WHERE habit_id IN (SELECT value FROM json_each(?)) AND starts_on <= ? AND (ends_on IS NULL OR ends_on >= ?)',
};

const _expectedWidgetTransactionShapes = <String, Map<String, Object>>{
  _widgetRefreshSnapshotTransactionId: {
    'id': _widgetRefreshSnapshotTransactionId,
    'mode': 'short',
    'atomic': true,
    'readOnly': true,
    'orderedOperationIds': _widgetRefreshSnapshotOperationIds,
    'optionalOperationGroups': [
      {
        'condition': 'has_live_today_and_active_habits',
        'whenFalse': 'skip_group',
        'operationIds': [
          'read_widget_refresh_today_schedule_versions',
          'read_widget_refresh_today_pauses',
          'read_widget_refresh_today_records',
          'read_widget_refresh_reminder_configs',
          'read_widget_refresh_reminder_times',
        ],
      },
      {
        'condition': 'has_bound_live_single',
        'whenFalse': 'skip_group',
        'operationIds': [
          'read_widget_refresh_week_records_batch',
          'read_widget_refresh_week_schedule_versions_batch',
          'read_widget_refresh_week_pauses_batch',
        ],
      },
    ],
    'maximumExecutionsPerOperation': 1,
    'jsonArrayParameters': [
      {
        'parameter': 'today_habit_ids',
        'acceptedJsonType': 'array',
        'elementType': 'non_blank_string',
        'minimumItems': 1,
        'maximumItems': 500,
        'uniqueItems': true,
        'rejectUnknownFields': true,
      },
      {
        'parameter': 'single_habit_ids',
        'acceptedJsonType': 'array',
        'elementType': 'non_blank_string',
        'minimumItems': 1,
        'maximumItems': 500,
        'uniqueItems': true,
        'rejectUnknownFields': true,
      },
    ],
    'sameSourceBindings': [
      {
        'source': {'source': 'parameter', 'parameter': 'business_date'},
        'targets': [
          {
            'operationId': 'read_widget_refresh_today_habits',
            'column': 'starts_on',
          },
          {
            'operationId': 'read_widget_refresh_today_schedule_versions',
            'column': 'effective_from',
          },
          {
            'operationId': 'read_widget_refresh_today_schedule_versions',
            'column': 'effective_until',
          },
          {
            'operationId': 'read_widget_refresh_today_pauses',
            'column': 'starts_on',
          },
          {
            'operationId': 'read_widget_refresh_today_pauses',
            'column': 'ends_on',
          },
          {
            'operationId': 'read_widget_refresh_today_records',
            'column': 'business_date',
          },
        ],
      },
      {
        'source': {'source': 'parameter', 'parameter': 'today_habit_ids'},
        'targets': [
          {
            'operationId': 'read_widget_refresh_today_schedule_versions',
            'column': 'habit_id',
          },
          {
            'operationId': 'read_widget_refresh_today_pauses',
            'column': 'habit_id',
          },
          {
            'operationId': 'read_widget_refresh_today_records',
            'column': 'habit_id',
          },
          {
            'operationId': 'read_widget_refresh_reminder_configs',
            'column': 'habit_id',
          },
          {
            'operationId': 'read_widget_refresh_reminder_times',
            'column': 'habit_id',
          },
        ],
      },
      {
        'source': {'source': 'parameter', 'parameter': 'single_habit_ids'},
        'targets': [
          {
            'operationId': 'read_widget_refresh_week_records_batch',
            'column': 'habit_id',
          },
          {
            'operationId': 'read_widget_refresh_week_schedule_versions_batch',
            'column': 'habit_id',
          },
          {
            'operationId': 'read_widget_refresh_week_pauses_batch',
            'column': 'habit_id',
          },
        ],
      },
      {
        'source': {'source': 'parameter', 'parameter': 'week_start'},
        'targets': [
          {
            'operationId': 'read_widget_refresh_week_records_batch',
            'column': 'business_date',
          },
          {
            'operationId': 'read_widget_refresh_week_schedule_versions_batch',
            'column': 'effective_until',
          },
          {
            'operationId': 'read_widget_refresh_week_pauses_batch',
            'column': 'ends_on',
          },
        ],
      },
      {
        'source': {'source': 'parameter', 'parameter': 'week_end'},
        'targets': [
          {
            'operationId': 'read_widget_refresh_week_records_batch',
            'column': 'business_date',
          },
          {
            'operationId': 'read_widget_refresh_week_schedule_versions_batch',
            'column': 'effective_from',
          },
          {
            'operationId': 'read_widget_refresh_week_pauses_batch',
            'column': 'starts_on',
          },
        ],
      },
    ],
    'exactSqlByOperationId': _widgetRefreshSnapshotSql,
  },
  databaseContractWidgetBindingUpsertTransactionId: {
    'id': databaseContractWidgetBindingUpsertTransactionId,
    'mode': 'short',
    'atomic': true,
    'orderedOperationIds': [
      'read_widget_binding_epoch',
      'read_widget_binding_habit',
      'upsert_widget_binding',
    ],
    'expectedAffectedRowsPerWrite': 1,
    'rollbackOnUnexpectedAffectedRows': true,
    'exactSql': _widgetBindingUpsertSql,
    'sameSourceBindings': [
      {
        'source': {'source': 'parameter', 'parameter': 'habit_id'},
        'targets': [
          {'operationId': 'read_widget_binding_habit', 'column': 'id'},
          {'operationId': 'upsert_widget_binding', 'column': 'habit_id'},
        ],
      },
      {
        'source': {'source': 'parameter', 'parameter': 'platform_widget_id'},
        'targets': [
          {
            'operationId': 'read_widget_binding_epoch',
            'column': 'platform_widget_id',
          },
          {
            'operationId': 'upsert_widget_binding',
            'column': 'platform_widget_id',
          },
        ],
      },
    ],
  },
  _widgetBindingReconcileTransactionId: {
    'id': _widgetBindingReconcileTransactionId,
    'mode': 'short',
    'atomic': true,
    'orderedOperationIds': [
      'read_widget_reconcile_binding',
      'read_widget_reconcile_habit',
      'reconcile_widget_binding',
    ],
    'maximumExecutionsPerOperation': 1,
    'closedBranches': [
      {
        'outcome': 'stale',
        'operationIds': ['read_widget_reconcile_binding'],
      },
      {
        'outcome': 'applied_today',
        'operationIds': [
          'read_widget_reconcile_binding',
          'reconcile_widget_binding',
        ],
      },
      {
        'outcome': 'applied_single',
        'operationIds': [
          'read_widget_reconcile_binding',
          'read_widget_reconcile_habit',
          'reconcile_widget_binding',
        ],
      },
    ],
    'expectedSnapshotColumns': [
      'platform_widget_id',
      'kind',
      'habit_id',
      'size_class',
      'updated_at_utc',
    ],
    'absenceIsExpectedSnapshot': true,
    'affectedRowsByOutcome': {
      'stale': {'reconcile_widget_binding': 0, 'total': 0},
      'applied_today': {'reconcile_widget_binding': 1, 'total': 1},
      'applied_single': {'reconcile_widget_binding': 1, 'total': 1},
    },
    'rollbackOnUnexpectedAffectedRows': true,
    'exactSql': _widgetBindingUpsertSql,
    'sameSourceBindings': [
      {
        'source': {'source': 'parameter', 'parameter': 'platform_widget_id'},
        'targets': [
          {
            'operationId': 'read_widget_reconcile_binding',
            'column': 'platform_widget_id',
          },
          {
            'operationId': 'reconcile_widget_binding',
            'column': 'platform_widget_id',
          },
        ],
      },
      {
        'source': {'source': 'parameter', 'parameter': 'habit_id'},
        'targets': [
          {'operationId': 'read_widget_reconcile_habit', 'column': 'id'},
          {'operationId': 'reconcile_widget_binding', 'column': 'habit_id'},
        ],
      },
    ],
  },
  databaseContractWidgetBindingDeleteTransactionId: {
    'id': databaseContractWidgetBindingDeleteTransactionId,
    'mode': 'short',
    'atomic': true,
    'orderedOperationIds': ['delete_widget_binding'],
    'minimumAffectedRowsPerWrite': 0,
    'maximumAffectedRowsPerWrite': 1,
    'rollbackOnUnexpectedAffectedRows': true,
  },
  _widgetBindingRollbackTransactionId: {
    'id': _widgetBindingRollbackTransactionId,
    'mode': 'short',
    'atomic': true,
    'orderedOperationIds': [
      'read_widget_rollback_habit',
      'rollback_delete_widget_binding',
      'rollback_restore_widget_binding',
    ],
    'optionalOperationIds': [
      'read_widget_rollback_habit',
      'rollback_restore_widget_binding',
    ],
    'affectedRowsByOutcome': {
      'stale': {
        'rollback_delete_widget_binding': 0,
        'rollback_restore_widget_binding': 0,
        'total': 0,
      },
      'removed': {
        'rollback_delete_widget_binding': 1,
        'rollback_restore_widget_binding': 0,
        'total': 1,
      },
      'restored': {
        'rollback_delete_widget_binding': 1,
        'rollback_restore_widget_binding': 1,
        'total': 2,
      },
    },
    'rollbackOnUnexpectedAffectedRows': true,
    'restoreRequiresDeleteAffectedRows': 1,
    'exactDeleteSql': _widgetBindingRollbackDeleteSql,
    'exactRestoreSql': _widgetBindingRollbackRestoreSql,
  },
};

const _widgetBindingUpsertSql =
    'INSERT INTO widget_bindings '
    '(platform_widget_id, kind, habit_id, size_class, updated_at_utc) '
    'VALUES (?, ?, ?, ?, ?) ON CONFLICT(platform_widget_id) DO UPDATE SET '
    'kind = excluded.kind, habit_id = excluded.habit_id, '
    'size_class = excluded.size_class, updated_at_utc = CASE '
    'WHEN widget_bindings.updated_at_utc = 9223372036854775807 THEN NULL '
    'WHEN excluded.updated_at_utc <= widget_bindings.updated_at_utc '
    'THEN widget_bindings.updated_at_utc + 1 ELSE excluded.updated_at_utc END';

const _widgetBindingRollbackDeleteSql =
    'DELETE FROM widget_bindings WHERE platform_widget_id = ? '
    'AND kind = ? AND updated_at_utc = ?';

const _widgetBindingRollbackRestoreSql =
    'INSERT INTO widget_bindings '
    '(platform_widget_id, kind, habit_id, size_class, updated_at_utc) '
    'VALUES (?, ?, ?, ?, ?)';

const _fixedTableColumnShapes = <String, List<Map<String, Object>>>{
  'schema_metadata': [
    {
      'name': 'singleton_id',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 1,
    },
    {
      'name': 'schema_version',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'minimum_reader_version',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'migrated_at_utc',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
  ],
  'scheduled_notifications': [
    {'name': 'id', 'type': 'TEXT', 'nullable': false, 'primaryKeyPosition': 1},
    {
      'name': 'owner_type',
      'type': 'TEXT',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'owner_id',
      'type': 'TEXT',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'source_time_id',
      'type': 'TEXT',
      'nullable': true,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'business_date',
      'type': 'TEXT',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'fire_at_utc',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'expires_at_utc',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'kind',
      'type': 'TEXT',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'sequence',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'status',
      'type': 'TEXT',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'schedule_revision',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'terminal_reason',
      'type': 'TEXT',
      'nullable': true,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'scheduled_mode',
      'type': 'TEXT',
      'nullable': true,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'payload_version',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'payload',
      'type': 'TEXT',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
    {
      'name': 'updated_at_utc',
      'type': 'INTEGER',
      'nullable': false,
      'primaryKeyPosition': 0,
    },
  ],
};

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

  final versionTriplet = (
    value['contractVersion'],
    value['schemaVersion'],
    value['minimumReaderVersion'],
  );
  if (versionTriplet != (1, 1, 1) && versionTriplet != (5, 5, 5)) {
    throw StateError('Database contract version triplet is not closed.');
  }

  final tableNames = <String>{};
  final tableColumnsByName = <String, Map<String, Map<String, Object?>>>{};
  for (final table in _objects(value['tables'], 'tables')) {
    _requireExactKeys(table, {'name', 'columns'}, 'table');
    final tableName = table['name'];
    if (tableName is! String || !tableNames.add(tableName)) {
      throw StateError('Duplicate or invalid table name: $tableName');
    }
    final columns = _objects(table['columns'], '$tableName.columns');
    final columnNames = <String>{};
    final columnsByName = <String, Map<String, Object?>>{};
    for (final column in columns) {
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
      if (column['type'] is! String ||
          !const {'TEXT', 'INTEGER'}.contains(column['type']) ||
          column['nullable'] is! bool ||
          column['primaryKeyPosition'] is! int) {
        throw StateError(
          'Invalid column scalar grammar: $tableName.$columnName',
        );
      }
      final primaryKeyPosition = column['primaryKeyPosition']! as int;
      if (primaryKeyPosition < 0 || primaryKeyPosition > columns.length) {
        throw StateError(
          'Invalid primary key position: $tableName.$columnName',
        );
      }
      columnsByName[columnName] = column;
    }
    final primaryKeyPositions =
        columns
            .map((column) => column['primaryKeyPosition']! as int)
            .where((position) => position > 0)
            .toList()
          ..sort();
    if (!_deepEquals(
      primaryKeyPositions,
      List<int>.generate(primaryKeyPositions.length, (index) => index + 1),
    )) {
      throw StateError('Invalid primary key order: $tableName');
    }
    final fixedShape = _fixedTableColumnShapes[tableName];
    if (fixedShape != null && !_deepEquals(columns, fixedShape)) {
      throw StateError('$tableName column shape is not closed.');
    }
    tableColumnsByName[tableName] = columnsByName;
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
    final operationId = operation['id'];
    final isConditionalUpdate = operation['action'] == 'update_conditional';
    _requireExactKeys(operation, {
      'id',
      'action',
      'transaction',
      'table',
      'columns',
      'predicates',
      'resultCardinality',
      'updateColumns',
      if (isConditionalUpdate) 'parameters',
      if (isConditionalUpdate) 'assignments',
    }, 'operation');
    if (operationId is! String || !operationIds.add(operationId)) {
      throw StateError('Duplicate or invalid operation id: $operationId');
    }
    final tableName = operation['table'];
    final tableColumns = tableColumnsByName[tableName];
    if (tableName is! String || tableColumns == null) {
      throw StateError('$operationId references an unknown table.');
    }
    final parameters = <String, Map<String, Object?>>{};
    if (isConditionalUpdate) {
      for (final parameter in _objects(
        operation['parameters'],
        '$operationId.parameters',
      )) {
        _requireExactKeys(parameter, {
          'name',
          'type',
          'nullable',
        }, '$operationId.parameter');
        final name = parameter['name'];
        final type = parameter['type'];
        final nullable = parameter['nullable'];
        if (name is! String || name.isEmpty || parameters.containsKey(name)) {
          throw StateError('$operationId has invalid parameters.');
        }
        if (type is! String ||
            !{'INTEGER', 'REAL', 'TEXT', 'BLOB'}.contains(type) ||
            nullable is! bool) {
          throw StateError('$operationId.$name has an invalid parameter type.');
        }
        parameters[name] = parameter;
      }
    }
    final referencedParameters = <String>{};
    final predicateKeys = <String>{};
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
      final predicateKey = '$column:${predicate['operator']}';
      if (column is! String || !predicateKeys.add(predicateKey)) {
        throw StateError(
          'Duplicate or invalid predicate column: $operationId.$column',
        );
      }
      if (!_allowedPredicateOperators.contains(predicate['operator'])) {
        throw StateError('Invalid predicate operator for $operationId.');
      }
      _validateOperand(
        _object(predicate['operand'], '$operationId.predicate.operand'),
        '$operationId.predicate.operand',
      );
      if (isConditionalUpdate) {
        _validateParameterReference(
          _object(predicate['operand'], '$operationId.predicate.operand'),
          tableColumns[column],
          parameters,
          referencedParameters,
          '$operationId.$column.predicate',
        );
      }
    }
    if (!kotlinGatewayAllowedResultCardinalities.contains(
      operation['resultCardinality'],
    )) {
      throw StateError('Invalid result cardinality for $operationId.');
    }
    if (isConditionalUpdate) {
      _validateConditionalAssignments(
        operationId,
        operation,
        tableColumns,
        parameters,
        referencedParameters,
      );
      if (parameters.keys.toSet().length != referencedParameters.length ||
          !parameters.keys.toSet().containsAll(referencedParameters)) {
        throw StateError('$operationId has unused or missing parameters.');
      }
      if (const {
        'mark_scheduled_notification_fired',
        'suppress_scheduled_notification',
        'receiver_suppress_scheduled_notification',
        'receiver_mark_scheduled_notification_fired',
      }.contains(operationId)) {
        _validateTerminalBusinessAssignments(operationId, operation);
      }
      if (operationId == 'update_reminder_runtime_state') {
        _validateRuntimeGenerationSemantics(operation);
      }
    }
    if (_receiverOperationIds.contains(operationId)) {
      _validateReceiverOperationExact(operationId, operation);
    }
    if (_systemRecoveryOperationIds.contains(operationId)) {
      _validateSystemRecoveryOperationExact(operationId, operation);
    }
    if (_widgetOperationIds.contains(operationId)) {
      final expected = _expectedWidgetOperationShapes[operationId];
      if (expected == null || !_deepEquals(operation, expected)) {
        throw StateError('$operationId widget shape is not closed.');
      }
    }
    final anniversaryOperation =
        _expectedAnniversaryReminderOperationShapes[operationId];
    if (anniversaryOperation != null &&
        !_deepEquals(operation, anniversaryOperation)) {
      throw StateError('$operationId anniversary shape is not closed.');
    }
  }
  if ((value['contractVersion']! as int) >= 3 &&
      (operationIds.length != _expectedKotlinGatewayOperationIds.length ||
          !operationIds.containsAll(_expectedKotlinGatewayOperationIds))) {
    throw StateError('Kotlin operation allowlist is not closed.');
  }
  final transactions = _objects(gateway['transactions'], 'transactions');
  final expectedTransactionIds = (value['contractVersion']! as int) >= 3
      ? {
          databaseContractRecordWriteTransactionId,
          databaseContractReceiverDeliveryClaimTransactionId,
          _systemRecoveryTransactionId,
          _systemGenerationTransactionId,
          databaseContractWidgetBindingUpsertTransactionId,
          databaseContractWidgetBindingDeleteTransactionId,
          _widgetBindingRollbackTransactionId,
          _widgetBindingReconcileTransactionId,
          _widgetRefreshSnapshotTransactionId,
          if ((value['contractVersion']! as int) >= 4)
            databaseContractAnniversaryReminderSnapshotTransactionId,
        }
      : {databaseContractRecordWriteTransactionId};
  if (transactions.length != expectedTransactionIds.length) {
    throw StateError('Kotlin transaction count is not closed.');
  }
  final transactionIds = <String>{};
  for (final transaction in transactions) {
    final transactionId = transaction['id'];
    if (transactionId is! String || !transactionIds.add(transactionId)) {
      throw StateError('Duplicate or invalid transaction id: $transactionId');
    }
    if (transactionId == databaseContractReceiverDeliveryClaimTransactionId) {
      _validateReceiverDeliveryTransaction(transaction);
      continue;
    }
    if (transactionId == databaseContractRecordWriteTransactionId) {
      _validateRecordWriteTransaction(
        transaction,
        contractVersion: value['contractVersion']! as int,
      );
      continue;
    }
    if (transactionId == _systemRecoveryTransactionId) {
      _validateSystemRecoveryTransaction(transaction);
      continue;
    }
    if (transactionId == _systemGenerationTransactionId) {
      _validateSystemGenerationTransaction(transaction);
      continue;
    }
    final expectedWidgetTransaction =
        _expectedWidgetTransactionShapes[transactionId];
    if (expectedWidgetTransaction != null) {
      _requireExactKeys(
        transaction,
        expectedWidgetTransaction.keys.toSet(),
        transactionId,
      );
      if (!_deepEquals(transaction, expectedWidgetTransaction)) {
        throw StateError('$transactionId semantics are not closed.');
      }
      continue;
    }
    if (transactionId ==
        databaseContractAnniversaryReminderSnapshotTransactionId) {
      if (!_deepEquals(
        transaction,
        _expectedAnniversaryReminderSnapshotTransaction,
      )) {
        throw StateError(
          'anniversary_reminder_snapshot semantics are not closed.',
        );
      }
      continue;
    }
    throw StateError('Unknown transaction id: $transactionId');
  }
  if (transactionIds.length != expectedTransactionIds.length ||
      !transactionIds.containsAll(expectedTransactionIds)) {
    throw StateError('Kotlin transaction allowlist is not closed.');
  }
  for (final operation in _objects(
    gateway['allowedOperations'],
    'allowedOperations',
  )) {
    final transactionId = operation['transaction'];
    if (transactionId != 'none' && !transactionIds.contains(transactionId)) {
      throw StateError('${operation['id']} references an unknown transaction.');
    }
  }
  final denied = _strings(gateway['deniedCapabilities'], 'deniedCapabilities');
  if (denied.toSet().length != denied.length) {
    throw StateError('Duplicate denied capability.');
  }
}

void _validateRecordWriteTransaction(
  Map<String, Object?> transaction, {
  required int contractVersion,
}) {
  final expected = contractVersion >= 3
      ? _expectedRecordWriteTransaction
      : _expectedLegacyRecordWriteTransaction;
  _requireExactKeys(
    transaction,
    expected.keys.toSet(),
    databaseContractRecordWriteTransactionId,
  );
  if (!_deepEquals(transaction, expected)) {
    throw StateError('record_write semantics are not closed.');
  }
}

void _validateConditionalAssignments(
  String operationId,
  Map<String, Object?> operation,
  Map<String, Map<String, Object?>> tableColumns,
  Map<String, Map<String, Object?>> parameters,
  Set<String> referencedParameters,
) {
  final assignments = _objects(
    operation['assignments'],
    '$operationId.assignments',
  );
  final assignmentColumns = <String>{};
  for (final assignment in assignments) {
    _requireExactKeys(assignment, {'column', 'value'}, 'assignment');
    final column = assignment['column'];
    if (column is! String || !assignmentColumns.add(column)) {
      throw StateError('$operationId has duplicate assignment columns.');
    }
    final columnContract = tableColumns[column];
    if (columnContract == null) {
      throw StateError('$operationId assigns an unknown column.');
    }
    final assignmentValue = _object(
      assignment['value'],
      '$operationId.$column.value',
    );
    switch (assignmentValue['source']) {
      case 'literal':
        _requireExactKeys(assignmentValue, {
          'source',
          'value',
        }, '$operationId.$column.value');
        if (!_matchesColumnType(assignmentValue['value'], columnContract)) {
          throw StateError('$operationId.$column literal type mismatch.');
        }
      case 'parameter':
        final hasAllowedValues = assignmentValue.containsKey('allowedValues');
        _requireExactKeys(assignmentValue, {
          'source',
          'parameter',
          if (hasAllowedValues) 'allowedValues',
        }, '$operationId.$column.value');
        _validateParameterReference(
          assignmentValue,
          columnContract,
          parameters,
          referencedParameters,
          '$operationId.$column.assignment',
        );
        if (hasAllowedValues) {
          final allowedValues = _strings(
            assignmentValue['allowedValues'],
            '$operationId.$column.allowedValues',
          );
          if (allowedValues.isEmpty ||
              allowedValues.toSet().length != allowedValues.length) {
            throw StateError(
              '$operationId.$column has invalid allowed values.',
            );
          }
          if (allowedValues.any(
            (value) => !_matchesColumnType(value, columnContract),
          )) {
            throw StateError(
              '$operationId.$column allowed value type mismatch.',
            );
          }
        }
      default:
        throw StateError('$operationId.$column has an invalid value source.');
    }
  }
  final updateColumns = _strings(
    operation['updateColumns'],
    '$operationId.updateColumns',
  ).toSet();
  if (assignmentColumns.length != updateColumns.length ||
      !assignmentColumns.containsAll(updateColumns)) {
    throw StateError('$operationId assignments must cover updateColumns.');
  }
}

void _validateTerminalBusinessAssignments(
  String operationId,
  Map<String, Object?> operation,
) {
  final assignments = {
    for (final assignment in _objects(
      operation['assignments'],
      '$operationId.assignments',
    ))
      assignment['column']! as String: _object(
        assignment['value'],
        '$operationId.assignment.value',
      ),
  };
  final expectedStatus =
      const {
        'mark_scheduled_notification_fired',
        'receiver_mark_scheduled_notification_fired',
      }.contains(operationId)
      ? 'fired'
      : 'suppressed';
  final status = assignments['status'];
  if (status?['source'] != 'literal' || status?['value'] != expectedStatus) {
    throw StateError('$operationId has an invalid terminal status literal.');
  }
  if (const {
    'suppress_scheduled_notification',
    'receiver_suppress_scheduled_notification',
  }.contains(operationId)) {
    final reasonValues = assignments['terminal_reason']?['allowedValues'];
    final expectedReasons = operationId == 'suppress_scheduled_notification'
        ? kotlinGatewayAllowedNativeSuppressionReasons
        : kotlinGatewayAllowedReceiverSuppressionReasons;
    if (reasonValues is! List<Object?> ||
        reasonValues.toSet().length != reasonValues.length ||
        reasonValues.toSet().length != expectedReasons.length ||
        !reasonValues.toSet().containsAll(expectedReasons)) {
      throw StateError('$operationId has invalid suppression reasons.');
    }
  }
}

void _validateReceiverDeliveryTransaction(Map<String, Object?> transaction) {
  _requireExactKeys(transaction, {
    'id',
    'mode',
    'atomic',
    'orderedOperationIds',
    'triggerOperationId',
    'candidateOperationId',
    'terminalOperationIds',
    'sameGroupColumns',
    'selectionOrder',
    'staleWhen',
    'terminalReasonByDisposition',
    'expectedAffectedRowsPerTerminalWrite',
    'payloadValidation',
    'noOpTriggerConditions',
  }, 'receiver_delivery_claim');
  const orderedOperationIds = <String>[
    'read_receiver_trigger_scheduled_notification',
    'read_receiver_delivery_candidates',
    'receiver_suppress_scheduled_notification',
    'receiver_mark_scheduled_notification_fired',
  ];
  final expected = <String, Object>{
    'id': databaseContractReceiverDeliveryClaimTransactionId,
    'mode': 'short',
    'atomic': true,
    'orderedOperationIds': orderedOperationIds,
    'triggerOperationId': orderedOperationIds[0],
    'candidateOperationId': orderedOperationIds[1],
    'terminalOperationIds': orderedOperationIds.sublist(2),
    'sameGroupColumns': ['owner_type', 'owner_id', 'business_date'],
    'selectionOrder': [
      {'column': 'fire_at_utc', 'direction': 'descending'},
      {'column': 'id', 'direction': 'ascending'},
    ],
    'staleWhen': {
      'column': 'expires_at_utc',
      'operator': 'less_than_or_equal',
      'operand': {'source': 'parameter', 'parameter': 'now_utc'},
    },
    'terminalReasonByDisposition': {
      'stale': 'stale',
      'superseded': 'superseded',
      'permission_blocked': 'permission_blocked',
      'channel_blocked': 'channel_blocked',
    },
    'expectedAffectedRowsPerTerminalWrite': 1,
    'payloadValidation': 'all_candidates_before_terminal_writes',
    'noOpTriggerConditions': [
      'missing',
      'status_not_scheduled',
      'revision_mismatch',
      'not_due',
    ],
  };
  if (!_deepEquals(transaction, expected)) {
    throw StateError('receiver_delivery_claim semantics are not closed.');
  }
}

void _validateReceiverOperationExact(
  String operationId,
  Map<String, Object?> operation,
) {
  final spec = _expectedOperations[operationId];
  if (spec == null) {
    throw StateError('Unknown Receiver operation: $operationId');
  }
  final expected = <String, Object?>{
    'id': operationId,
    'action': spec.action,
    'transaction': spec.transaction,
    'table': spec.table,
    'columns': spec.columns,
    'predicates': spec.predicates,
    'resultCardinality': spec.resultCardinality,
    'updateColumns': spec.updateColumns,
  };
  switch (operationId) {
    case 'receiver_suppress_scheduled_notification':
      expected.addAll({
        'parameters': [
          {'name': 'id', 'type': 'TEXT', 'nullable': false},
          {'name': 'schedule_revision', 'type': 'INTEGER', 'nullable': false},
          {'name': 'terminal_reason', 'type': 'TEXT', 'nullable': false},
          {'name': 'updated_at_utc', 'type': 'INTEGER', 'nullable': false},
        ],
        'assignments': [
          {
            'column': 'status',
            'value': {'source': 'literal', 'value': 'suppressed'},
          },
          {
            'column': 'terminal_reason',
            'value': {
              'source': 'parameter',
              'parameter': 'terminal_reason',
              'allowedValues': [
                'stale',
                'superseded',
                'permission_blocked',
                'channel_blocked',
              ],
            },
          },
          {
            'column': 'updated_at_utc',
            'value': {'source': 'parameter', 'parameter': 'updated_at_utc'},
          },
        ],
      });
    case 'receiver_mark_scheduled_notification_fired':
      expected.addAll({
        'parameters': [
          {'name': 'id', 'type': 'TEXT', 'nullable': false},
          {'name': 'schedule_revision', 'type': 'INTEGER', 'nullable': false},
          {'name': 'updated_at_utc', 'type': 'INTEGER', 'nullable': false},
        ],
        'assignments': [
          {
            'column': 'status',
            'value': {'source': 'literal', 'value': 'fired'},
          },
          {
            'column': 'updated_at_utc',
            'value': {'source': 'parameter', 'parameter': 'updated_at_utc'},
          },
        ],
      });
  }
  if (!_deepEquals(operation, expected)) {
    throw StateError('$operationId shape is not closed.');
  }
}

void _validateSystemRecoveryOperationExact(
  String operationId,
  Map<String, Object?> operation,
) {
  final expected = switch (operationId) {
    _systemRecoveryFutureReadId => _expectedSystemRecoveryFutureRead,
    _systemRecoveryGenerationReadId => _expectedSystemRecoveryGenerationRead,
    _systemGenerationReadId => _expectedSystemGenerationRead,
    _systemRecoveryResetId => _expectedSystemRecoveryReset,
    _systemRecoveryRecordId => _expectedSystemRecoveryRecord,
    _systemGenerationAdvanceId => _expectedSystemGenerationAdvance,
    _ => throw StateError('Unknown system recovery operation: $operationId'),
  };
  if (!_deepEquals(operation, expected)) {
    throw StateError('$operationId shape is not closed.');
  }
}

void _validateSystemRecoveryTransaction(Map<String, Object?> transaction) {
  _requireExactKeys(
    transaction,
    _expectedSystemRecoveryTransaction.keys.toSet(),
    _systemRecoveryTransactionId,
  );
  if (!_deepEquals(transaction, _expectedSystemRecoveryTransaction)) {
    throw StateError('$_systemRecoveryTransactionId semantics are not closed.');
  }
}

void _validateSystemGenerationTransaction(Map<String, Object?> transaction) {
  _requireExactKeys(
    transaction,
    _expectedSystemGenerationTransaction.keys.toSet(),
    _systemGenerationTransactionId,
  );
  if (!_deepEquals(transaction, _expectedSystemGenerationTransaction)) {
    throw StateError(
      '$_systemGenerationTransactionId semantics are not closed.',
    );
  }
}

bool _deepEquals(Object? left, Object? right) {
  if (left is Map && right is Map) {
    if (left.length != right.length ||
        !left.keys.toSet().containsAll(right.keys)) {
      return false;
    }
    return left.keys.every((key) => _deepEquals(left[key], right[key]));
  }
  if (left is List && right is List) {
    if (left.length != right.length) return false;
    for (var index = 0; index < left.length; index++) {
      if (!_deepEquals(left[index], right[index])) return false;
    }
    return true;
  }
  return left == right;
}

void _validateRuntimeGenerationSemantics(Map<String, Object?> operation) {
  final updateColumns = _strings(
    operation['updateColumns'],
    'update_reminder_runtime_state.updateColumns',
  );
  if (updateColumns.contains('requested_generation')) {
    throw StateError('Runtime operation must not write requested_generation.');
  }
  final assignments = {
    for (final assignment in _objects(
      operation['assignments'],
      'update_reminder_runtime_state.assignments',
    ))
      assignment['column']! as String: _object(
        assignment['value'],
        'update_reminder_runtime_state.assignment.value',
      ),
  };
  final completed = assignments['completed_generation'];
  if (completed?['source'] != 'parameter' ||
      completed?['parameter'] != 'processed_generation') {
    throw StateError(
      'completed_generation must bind directly to processed_generation.',
    );
  }
  final generationPredicates =
      _objects(
            operation['predicates'],
            'update_reminder_runtime_state.predicates',
          )
          .where(
            (predicate) => const {
              'requested_generation',
              'completed_generation',
            }.contains(predicate['column']),
          )
          .toList(growable: false);
  const expectedPredicates = <Map<String, Object>>[
    {
      'column': 'requested_generation',
      'operator': 'greater_than_or_equal',
      'operand': {'source': 'parameter', 'parameter': 'processed_generation'},
    },
    {
      'column': 'completed_generation',
      'operator': 'equals',
      'operand': {
        'source': 'parameter',
        'parameter': 'expected_completed_generation',
      },
    },
    {
      'column': 'completed_generation',
      'operator': 'less_than',
      'operand': {'source': 'parameter', 'parameter': 'processed_generation'},
    },
  ];
  if (jsonEncode(generationPredicates) != jsonEncode(expectedPredicates)) {
    throw StateError('Runtime generation predicates are not closed.');
  }
}

void _validateParameterReference(
  Map<String, Object?> value,
  Map<String, Object?>? column,
  Map<String, Map<String, Object?>> parameters,
  Set<String> referencedParameters,
  String context,
) {
  if (column == null) {
    throw StateError('$context references an unknown column.');
  }
  if (value['source'] != 'parameter') {
    return;
  }
  final parameterName = value['parameter'];
  final parameter = parameters[parameterName];
  if (parameterName is! String || parameter == null) {
    throw StateError('$context references an undeclared parameter.');
  }
  if (parameter['type'] != column['type'] ||
      (column['nullable'] == false && parameter['nullable'] == true)) {
    throw StateError('$context parameter type mismatch.');
  }
  referencedParameters.add(parameterName);
}

bool _matchesColumnType(Object? value, Map<String, Object?> column) {
  if (value == null) {
    return column['nullable'] == true;
  }
  return switch (column['type']) {
    'INTEGER' => value is int,
    'REAL' => value is num,
    'TEXT' => value is String,
    'BLOB' => value is String,
    _ => false,
  };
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

Map<String, Object?> _operationById(
  Map<String, Object?> contract,
  String operationId,
) {
  final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
  return _objects(
    gateway['allowedOperations'],
    'allowedOperations',
  ).singleWhere((operation) => operation['id'] == operationId);
}

Map<String, Object?> _predicateByColumn(
  Map<String, Object?> operation,
  String column, {
  String? operator,
}) => _objects(operation['predicates'], '${operation['id']}.predicates')
    .singleWhere(
      (predicate) =>
          predicate['column'] == column &&
          (operator == null || predicate['operator'] == operator),
    );

Map<String, Object?> _assignmentByColumn(
  Map<String, Object?> operation,
  String column,
) => _objects(
  operation['assignments'],
  '${operation['id']}.assignments',
).singleWhere((assignment) => assignment['column'] == column);

Map<String, Object?> _parameterByName(
  Map<String, Object?> operation,
  String name,
) => _objects(
  operation['parameters'],
  '${operation['id']}.parameters',
).singleWhere((parameter) => parameter['name'] == name);

Map<String, Object?> _columnByName(
  Map<String, Object?> contract,
  String tableName,
  String columnName,
) {
  final table = _objects(
    contract['tables'],
    'tables',
  ).singleWhere((candidate) => candidate['name'] == tableName);
  return _objects(
    table['columns'],
    '$tableName.columns',
  ).singleWhere((column) => column['name'] == columnName);
}

bool _runCatchingValidation(Map<String, Object?> contract) {
  try {
    _validateContractShape(contract);
    return true;
  } on StateError {
    return false;
  }
}

Map<String, Object?> _transactionById(
  Map<String, Object?> contract,
  String transactionId,
) {
  final gateway = _object(contract['kotlinGateway'], 'kotlinGateway');
  return _objects(
    gateway['transactions'],
    'transactions',
  ).singleWhere((transaction) => transaction['id'] == transactionId);
}

List<Object?> _transactions(Map<String, Object?> contract) =>
    _object(contract['kotlinGateway'], 'kotlinGateway')['transactions']!
        as List<Object?>;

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
