// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $HabitsTable extends Habits with TableInfo<$HabitsTable, Habit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _recordTypeMeta = const VerificationMeta(
    'recordType',
  );
  @override
  late final GeneratedColumn<String> recordType = GeneratedColumn<String>(
    'record_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _targetValueMilliMeta = const VerificationMeta(
    'targetValueMilli',
  );
  @override
  late final GeneratedColumn<int> targetValueMilli = GeneratedColumn<int>(
    'target_value_milli',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widgetStepMilliMeta = const VerificationMeta(
    'widgetStepMilli',
  );
  @override
  late final GeneratedColumn<int> widgetStepMilli = GeneratedColumn<int>(
    'widget_step_milli',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorTokenMeta = const VerificationMeta(
    'colorToken',
  );
  @override
  late final GeneratedColumn<String> colorToken = GeneratedColumn<String>(
    'color_token',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startsOnMeta = const VerificationMeta(
    'startsOn',
  );
  @override
  late final GeneratedColumn<String> startsOn = GeneratedColumn<String>(
    'starts_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtUtcMeta = const VerificationMeta(
    'createdAtUtc',
  );
  @override
  late final GeneratedColumn<int> createdAtUtc = GeneratedColumn<int>(
    'created_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtUtcMeta = const VerificationMeta(
    'updatedAtUtc',
  );
  @override
  late final GeneratedColumn<int> updatedAtUtc = GeneratedColumn<int>(
    'updated_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    recordType,
    unit,
    targetValueMilli,
    widgetStepMilli,
    colorToken,
    sortOrder,
    status,
    startsOn,
    createdAtUtc,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habits';
  @override
  VerificationContext validateIntegrity(
    Insertable<Habit> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('record_type')) {
      context.handle(
        _recordTypeMeta,
        recordType.isAcceptableOrUnknown(data['record_type']!, _recordTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_recordTypeMeta);
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    } else if (isInserting) {
      context.missing(_unitMeta);
    }
    if (data.containsKey('target_value_milli')) {
      context.handle(
        _targetValueMilliMeta,
        targetValueMilli.isAcceptableOrUnknown(
          data['target_value_milli']!,
          _targetValueMilliMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_targetValueMilliMeta);
    }
    if (data.containsKey('widget_step_milli')) {
      context.handle(
        _widgetStepMilliMeta,
        widgetStepMilli.isAcceptableOrUnknown(
          data['widget_step_milli']!,
          _widgetStepMilliMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_widgetStepMilliMeta);
    }
    if (data.containsKey('color_token')) {
      context.handle(
        _colorTokenMeta,
        colorToken.isAcceptableOrUnknown(data['color_token']!, _colorTokenMeta),
      );
    } else if (isInserting) {
      context.missing(_colorTokenMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('starts_on')) {
      context.handle(
        _startsOnMeta,
        startsOn.isAcceptableOrUnknown(data['starts_on']!, _startsOnMeta),
      );
    } else if (isInserting) {
      context.missing(_startsOnMeta);
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
        _createdAtUtcMeta,
        createdAtUtc.isAcceptableOrUnknown(
          data['created_at_utc']!,
          _createdAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
        _updatedAtUtcMeta,
        updatedAtUtc.isAcceptableOrUnknown(
          data['updated_at_utc']!,
          _updatedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Habit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Habit(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      recordType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_type'],
      )!,
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      targetValueMilli: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}target_value_milli'],
      )!,
      widgetStepMilli: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}widget_step_milli'],
      )!,
      colorToken: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_token'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      startsOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}starts_on'],
      )!,
      createdAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_utc'],
      )!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_utc'],
      )!,
    );
  }

  @override
  $HabitsTable createAlias(String alias) {
    return $HabitsTable(attachedDatabase, alias);
  }
}

class Habit extends DataClass implements Insertable<Habit> {
  final String id;
  final String name;
  final String recordType;
  final String unit;
  final int targetValueMilli;
  final int widgetStepMilli;
  final String colorToken;
  final int sortOrder;
  final String status;
  final String startsOn;
  final int createdAtUtc;
  final int updatedAtUtc;
  const Habit({
    required this.id,
    required this.name,
    required this.recordType,
    required this.unit,
    required this.targetValueMilli,
    required this.widgetStepMilli,
    required this.colorToken,
    required this.sortOrder,
    required this.status,
    required this.startsOn,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['record_type'] = Variable<String>(recordType);
    map['unit'] = Variable<String>(unit);
    map['target_value_milli'] = Variable<int>(targetValueMilli);
    map['widget_step_milli'] = Variable<int>(widgetStepMilli);
    map['color_token'] = Variable<String>(colorToken);
    map['sort_order'] = Variable<int>(sortOrder);
    map['status'] = Variable<String>(status);
    map['starts_on'] = Variable<String>(startsOn);
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  HabitsCompanion toCompanion(bool nullToAbsent) {
    return HabitsCompanion(
      id: Value(id),
      name: Value(name),
      recordType: Value(recordType),
      unit: Value(unit),
      targetValueMilli: Value(targetValueMilli),
      widgetStepMilli: Value(widgetStepMilli),
      colorToken: Value(colorToken),
      sortOrder: Value(sortOrder),
      status: Value(status),
      startsOn: Value(startsOn),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory Habit.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Habit(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      recordType: serializer.fromJson<String>(json['recordType']),
      unit: serializer.fromJson<String>(json['unit']),
      targetValueMilli: serializer.fromJson<int>(json['targetValueMilli']),
      widgetStepMilli: serializer.fromJson<int>(json['widgetStepMilli']),
      colorToken: serializer.fromJson<String>(json['colorToken']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      status: serializer.fromJson<String>(json['status']),
      startsOn: serializer.fromJson<String>(json['startsOn']),
      createdAtUtc: serializer.fromJson<int>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'recordType': serializer.toJson<String>(recordType),
      'unit': serializer.toJson<String>(unit),
      'targetValueMilli': serializer.toJson<int>(targetValueMilli),
      'widgetStepMilli': serializer.toJson<int>(widgetStepMilli),
      'colorToken': serializer.toJson<String>(colorToken),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'status': serializer.toJson<String>(status),
      'startsOn': serializer.toJson<String>(startsOn),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  Habit copyWith({
    String? id,
    String? name,
    String? recordType,
    String? unit,
    int? targetValueMilli,
    int? widgetStepMilli,
    String? colorToken,
    int? sortOrder,
    String? status,
    String? startsOn,
    int? createdAtUtc,
    int? updatedAtUtc,
  }) => Habit(
    id: id ?? this.id,
    name: name ?? this.name,
    recordType: recordType ?? this.recordType,
    unit: unit ?? this.unit,
    targetValueMilli: targetValueMilli ?? this.targetValueMilli,
    widgetStepMilli: widgetStepMilli ?? this.widgetStepMilli,
    colorToken: colorToken ?? this.colorToken,
    sortOrder: sortOrder ?? this.sortOrder,
    status: status ?? this.status,
    startsOn: startsOn ?? this.startsOn,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  Habit copyWithCompanion(HabitsCompanion data) {
    return Habit(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      recordType: data.recordType.present
          ? data.recordType.value
          : this.recordType,
      unit: data.unit.present ? data.unit.value : this.unit,
      targetValueMilli: data.targetValueMilli.present
          ? data.targetValueMilli.value
          : this.targetValueMilli,
      widgetStepMilli: data.widgetStepMilli.present
          ? data.widgetStepMilli.value
          : this.widgetStepMilli,
      colorToken: data.colorToken.present
          ? data.colorToken.value
          : this.colorToken,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      status: data.status.present ? data.status.value : this.status,
      startsOn: data.startsOn.present ? data.startsOn.value : this.startsOn,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Habit(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('recordType: $recordType, ')
          ..write('unit: $unit, ')
          ..write('targetValueMilli: $targetValueMilli, ')
          ..write('widgetStepMilli: $widgetStepMilli, ')
          ..write('colorToken: $colorToken, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('status: $status, ')
          ..write('startsOn: $startsOn, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    recordType,
    unit,
    targetValueMilli,
    widgetStepMilli,
    colorToken,
    sortOrder,
    status,
    startsOn,
    createdAtUtc,
    updatedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Habit &&
          other.id == this.id &&
          other.name == this.name &&
          other.recordType == this.recordType &&
          other.unit == this.unit &&
          other.targetValueMilli == this.targetValueMilli &&
          other.widgetStepMilli == this.widgetStepMilli &&
          other.colorToken == this.colorToken &&
          other.sortOrder == this.sortOrder &&
          other.status == this.status &&
          other.startsOn == this.startsOn &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class HabitsCompanion extends UpdateCompanion<Habit> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> recordType;
  final Value<String> unit;
  final Value<int> targetValueMilli;
  final Value<int> widgetStepMilli;
  final Value<String> colorToken;
  final Value<int> sortOrder;
  final Value<String> status;
  final Value<String> startsOn;
  final Value<int> createdAtUtc;
  final Value<int> updatedAtUtc;
  final Value<int> rowid;
  const HabitsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.recordType = const Value.absent(),
    this.unit = const Value.absent(),
    this.targetValueMilli = const Value.absent(),
    this.widgetStepMilli = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.status = const Value.absent(),
    this.startsOn = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitsCompanion.insert({
    required String id,
    required String name,
    required String recordType,
    required String unit,
    required int targetValueMilli,
    required int widgetStepMilli,
    required String colorToken,
    required int sortOrder,
    required String status,
    required String startsOn,
    required int createdAtUtc,
    required int updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       recordType = Value(recordType),
       unit = Value(unit),
       targetValueMilli = Value(targetValueMilli),
       widgetStepMilli = Value(widgetStepMilli),
       colorToken = Value(colorToken),
       sortOrder = Value(sortOrder),
       status = Value(status),
       startsOn = Value(startsOn),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<Habit> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? recordType,
    Expression<String>? unit,
    Expression<int>? targetValueMilli,
    Expression<int>? widgetStepMilli,
    Expression<String>? colorToken,
    Expression<int>? sortOrder,
    Expression<String>? status,
    Expression<String>? startsOn,
    Expression<int>? createdAtUtc,
    Expression<int>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (recordType != null) 'record_type': recordType,
      if (unit != null) 'unit': unit,
      if (targetValueMilli != null) 'target_value_milli': targetValueMilli,
      if (widgetStepMilli != null) 'widget_step_milli': widgetStepMilli,
      if (colorToken != null) 'color_token': colorToken,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (status != null) 'status': status,
      if (startsOn != null) 'starts_on': startsOn,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? recordType,
    Value<String>? unit,
    Value<int>? targetValueMilli,
    Value<int>? widgetStepMilli,
    Value<String>? colorToken,
    Value<int>? sortOrder,
    Value<String>? status,
    Value<String>? startsOn,
    Value<int>? createdAtUtc,
    Value<int>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return HabitsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      recordType: recordType ?? this.recordType,
      unit: unit ?? this.unit,
      targetValueMilli: targetValueMilli ?? this.targetValueMilli,
      widgetStepMilli: widgetStepMilli ?? this.widgetStepMilli,
      colorToken: colorToken ?? this.colorToken,
      sortOrder: sortOrder ?? this.sortOrder,
      status: status ?? this.status,
      startsOn: startsOn ?? this.startsOn,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (recordType.present) {
      map['record_type'] = Variable<String>(recordType.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (targetValueMilli.present) {
      map['target_value_milli'] = Variable<int>(targetValueMilli.value);
    }
    if (widgetStepMilli.present) {
      map['widget_step_milli'] = Variable<int>(widgetStepMilli.value);
    }
    if (colorToken.present) {
      map['color_token'] = Variable<String>(colorToken.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (startsOn.present) {
      map['starts_on'] = Variable<String>(startsOn.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<int>(createdAtUtc.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<int>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('recordType: $recordType, ')
          ..write('unit: $unit, ')
          ..write('targetValueMilli: $targetValueMilli, ')
          ..write('widgetStepMilli: $widgetStepMilli, ')
          ..write('colorToken: $colorToken, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('status: $status, ')
          ..write('startsOn: $startsOn, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HabitScheduleVersionsTable extends HabitScheduleVersions
    with TableInfo<$HabitScheduleVersionsTable, HabitScheduleVersion> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitScheduleVersionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _habitIdMeta = const VerificationMeta(
    'habitId',
  );
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
    'habit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES habits (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weekdaysMaskMeta = const VerificationMeta(
    'weekdaysMask',
  );
  @override
  late final GeneratedColumn<int> weekdaysMask = GeneratedColumn<int>(
    'weekdays_mask',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _weeklyTargetDaysMeta = const VerificationMeta(
    'weeklyTargetDays',
  );
  @override
  late final GeneratedColumn<int> weeklyTargetDays = GeneratedColumn<int>(
    'weekly_target_days',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dailyTargetValueMilliMeta =
      const VerificationMeta('dailyTargetValueMilli');
  @override
  late final GeneratedColumn<int> dailyTargetValueMilli = GeneratedColumn<int>(
    'daily_target_value_milli',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _effectiveFromMeta = const VerificationMeta(
    'effectiveFrom',
  );
  @override
  late final GeneratedColumn<String> effectiveFrom = GeneratedColumn<String>(
    'effective_from',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _effectiveUntilMeta = const VerificationMeta(
    'effectiveUntil',
  );
  @override
  late final GeneratedColumn<String> effectiveUntil = GeneratedColumn<String>(
    'effective_until',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtUtcMeta = const VerificationMeta(
    'createdAtUtc',
  );
  @override
  late final GeneratedColumn<int> createdAtUtc = GeneratedColumn<int>(
    'created_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    habitId,
    kind,
    weekdaysMask,
    weeklyTargetDays,
    dailyTargetValueMilli,
    effectiveFrom,
    effectiveUntil,
    createdAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habit_schedule_versions';
  @override
  VerificationContext validateIntegrity(
    Insertable<HabitScheduleVersion> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(
        _habitIdMeta,
        habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta),
      );
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('weekdays_mask')) {
      context.handle(
        _weekdaysMaskMeta,
        weekdaysMask.isAcceptableOrUnknown(
          data['weekdays_mask']!,
          _weekdaysMaskMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_weekdaysMaskMeta);
    }
    if (data.containsKey('weekly_target_days')) {
      context.handle(
        _weeklyTargetDaysMeta,
        weeklyTargetDays.isAcceptableOrUnknown(
          data['weekly_target_days']!,
          _weeklyTargetDaysMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_weeklyTargetDaysMeta);
    }
    if (data.containsKey('daily_target_value_milli')) {
      context.handle(
        _dailyTargetValueMilliMeta,
        dailyTargetValueMilli.isAcceptableOrUnknown(
          data['daily_target_value_milli']!,
          _dailyTargetValueMilliMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_dailyTargetValueMilliMeta);
    }
    if (data.containsKey('effective_from')) {
      context.handle(
        _effectiveFromMeta,
        effectiveFrom.isAcceptableOrUnknown(
          data['effective_from']!,
          _effectiveFromMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_effectiveFromMeta);
    }
    if (data.containsKey('effective_until')) {
      context.handle(
        _effectiveUntilMeta,
        effectiveUntil.isAcceptableOrUnknown(
          data['effective_until']!,
          _effectiveUntilMeta,
        ),
      );
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
        _createdAtUtcMeta,
        createdAtUtc.isAcceptableOrUnknown(
          data['created_at_utc']!,
          _createdAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HabitScheduleVersion map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HabitScheduleVersion(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      habitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      weekdaysMask: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weekdays_mask'],
      )!,
      weeklyTargetDays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weekly_target_days'],
      )!,
      dailyTargetValueMilli: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}daily_target_value_milli'],
      )!,
      effectiveFrom: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}effective_from'],
      )!,
      effectiveUntil: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}effective_until'],
      ),
      createdAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_utc'],
      )!,
    );
  }

  @override
  $HabitScheduleVersionsTable createAlias(String alias) {
    return $HabitScheduleVersionsTable(attachedDatabase, alias);
  }
}

class HabitScheduleVersion extends DataClass
    implements Insertable<HabitScheduleVersion> {
  final String id;
  final String habitId;
  final String kind;
  final int weekdaysMask;
  final int weeklyTargetDays;
  final int dailyTargetValueMilli;
  final String effectiveFrom;
  final String? effectiveUntil;
  final int createdAtUtc;
  const HabitScheduleVersion({
    required this.id,
    required this.habitId,
    required this.kind,
    required this.weekdaysMask,
    required this.weeklyTargetDays,
    required this.dailyTargetValueMilli,
    required this.effectiveFrom,
    this.effectiveUntil,
    required this.createdAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['habit_id'] = Variable<String>(habitId);
    map['kind'] = Variable<String>(kind);
    map['weekdays_mask'] = Variable<int>(weekdaysMask);
    map['weekly_target_days'] = Variable<int>(weeklyTargetDays);
    map['daily_target_value_milli'] = Variable<int>(dailyTargetValueMilli);
    map['effective_from'] = Variable<String>(effectiveFrom);
    if (!nullToAbsent || effectiveUntil != null) {
      map['effective_until'] = Variable<String>(effectiveUntil);
    }
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    return map;
  }

  HabitScheduleVersionsCompanion toCompanion(bool nullToAbsent) {
    return HabitScheduleVersionsCompanion(
      id: Value(id),
      habitId: Value(habitId),
      kind: Value(kind),
      weekdaysMask: Value(weekdaysMask),
      weeklyTargetDays: Value(weeklyTargetDays),
      dailyTargetValueMilli: Value(dailyTargetValueMilli),
      effectiveFrom: Value(effectiveFrom),
      effectiveUntil: effectiveUntil == null && nullToAbsent
          ? const Value.absent()
          : Value(effectiveUntil),
      createdAtUtc: Value(createdAtUtc),
    );
  }

  factory HabitScheduleVersion.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HabitScheduleVersion(
      id: serializer.fromJson<String>(json['id']),
      habitId: serializer.fromJson<String>(json['habitId']),
      kind: serializer.fromJson<String>(json['kind']),
      weekdaysMask: serializer.fromJson<int>(json['weekdaysMask']),
      weeklyTargetDays: serializer.fromJson<int>(json['weeklyTargetDays']),
      dailyTargetValueMilli: serializer.fromJson<int>(
        json['dailyTargetValueMilli'],
      ),
      effectiveFrom: serializer.fromJson<String>(json['effectiveFrom']),
      effectiveUntil: serializer.fromJson<String?>(json['effectiveUntil']),
      createdAtUtc: serializer.fromJson<int>(json['createdAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'habitId': serializer.toJson<String>(habitId),
      'kind': serializer.toJson<String>(kind),
      'weekdaysMask': serializer.toJson<int>(weekdaysMask),
      'weeklyTargetDays': serializer.toJson<int>(weeklyTargetDays),
      'dailyTargetValueMilli': serializer.toJson<int>(dailyTargetValueMilli),
      'effectiveFrom': serializer.toJson<String>(effectiveFrom),
      'effectiveUntil': serializer.toJson<String?>(effectiveUntil),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
    };
  }

  HabitScheduleVersion copyWith({
    String? id,
    String? habitId,
    String? kind,
    int? weekdaysMask,
    int? weeklyTargetDays,
    int? dailyTargetValueMilli,
    String? effectiveFrom,
    Value<String?> effectiveUntil = const Value.absent(),
    int? createdAtUtc,
  }) => HabitScheduleVersion(
    id: id ?? this.id,
    habitId: habitId ?? this.habitId,
    kind: kind ?? this.kind,
    weekdaysMask: weekdaysMask ?? this.weekdaysMask,
    weeklyTargetDays: weeklyTargetDays ?? this.weeklyTargetDays,
    dailyTargetValueMilli: dailyTargetValueMilli ?? this.dailyTargetValueMilli,
    effectiveFrom: effectiveFrom ?? this.effectiveFrom,
    effectiveUntil: effectiveUntil.present
        ? effectiveUntil.value
        : this.effectiveUntil,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
  );
  HabitScheduleVersion copyWithCompanion(HabitScheduleVersionsCompanion data) {
    return HabitScheduleVersion(
      id: data.id.present ? data.id.value : this.id,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      kind: data.kind.present ? data.kind.value : this.kind,
      weekdaysMask: data.weekdaysMask.present
          ? data.weekdaysMask.value
          : this.weekdaysMask,
      weeklyTargetDays: data.weeklyTargetDays.present
          ? data.weeklyTargetDays.value
          : this.weeklyTargetDays,
      dailyTargetValueMilli: data.dailyTargetValueMilli.present
          ? data.dailyTargetValueMilli.value
          : this.dailyTargetValueMilli,
      effectiveFrom: data.effectiveFrom.present
          ? data.effectiveFrom.value
          : this.effectiveFrom,
      effectiveUntil: data.effectiveUntil.present
          ? data.effectiveUntil.value
          : this.effectiveUntil,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HabitScheduleVersion(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('kind: $kind, ')
          ..write('weekdaysMask: $weekdaysMask, ')
          ..write('weeklyTargetDays: $weeklyTargetDays, ')
          ..write('dailyTargetValueMilli: $dailyTargetValueMilli, ')
          ..write('effectiveFrom: $effectiveFrom, ')
          ..write('effectiveUntil: $effectiveUntil, ')
          ..write('createdAtUtc: $createdAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    habitId,
    kind,
    weekdaysMask,
    weeklyTargetDays,
    dailyTargetValueMilli,
    effectiveFrom,
    effectiveUntil,
    createdAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HabitScheduleVersion &&
          other.id == this.id &&
          other.habitId == this.habitId &&
          other.kind == this.kind &&
          other.weekdaysMask == this.weekdaysMask &&
          other.weeklyTargetDays == this.weeklyTargetDays &&
          other.dailyTargetValueMilli == this.dailyTargetValueMilli &&
          other.effectiveFrom == this.effectiveFrom &&
          other.effectiveUntil == this.effectiveUntil &&
          other.createdAtUtc == this.createdAtUtc);
}

class HabitScheduleVersionsCompanion
    extends UpdateCompanion<HabitScheduleVersion> {
  final Value<String> id;
  final Value<String> habitId;
  final Value<String> kind;
  final Value<int> weekdaysMask;
  final Value<int> weeklyTargetDays;
  final Value<int> dailyTargetValueMilli;
  final Value<String> effectiveFrom;
  final Value<String?> effectiveUntil;
  final Value<int> createdAtUtc;
  final Value<int> rowid;
  const HabitScheduleVersionsCompanion({
    this.id = const Value.absent(),
    this.habitId = const Value.absent(),
    this.kind = const Value.absent(),
    this.weekdaysMask = const Value.absent(),
    this.weeklyTargetDays = const Value.absent(),
    this.dailyTargetValueMilli = const Value.absent(),
    this.effectiveFrom = const Value.absent(),
    this.effectiveUntil = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitScheduleVersionsCompanion.insert({
    required String id,
    required String habitId,
    required String kind,
    required int weekdaysMask,
    required int weeklyTargetDays,
    required int dailyTargetValueMilli,
    required String effectiveFrom,
    this.effectiveUntil = const Value.absent(),
    required int createdAtUtc,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       habitId = Value(habitId),
       kind = Value(kind),
       weekdaysMask = Value(weekdaysMask),
       weeklyTargetDays = Value(weeklyTargetDays),
       dailyTargetValueMilli = Value(dailyTargetValueMilli),
       effectiveFrom = Value(effectiveFrom),
       createdAtUtc = Value(createdAtUtc);
  static Insertable<HabitScheduleVersion> custom({
    Expression<String>? id,
    Expression<String>? habitId,
    Expression<String>? kind,
    Expression<int>? weekdaysMask,
    Expression<int>? weeklyTargetDays,
    Expression<int>? dailyTargetValueMilli,
    Expression<String>? effectiveFrom,
    Expression<String>? effectiveUntil,
    Expression<int>? createdAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (habitId != null) 'habit_id': habitId,
      if (kind != null) 'kind': kind,
      if (weekdaysMask != null) 'weekdays_mask': weekdaysMask,
      if (weeklyTargetDays != null) 'weekly_target_days': weeklyTargetDays,
      if (dailyTargetValueMilli != null)
        'daily_target_value_milli': dailyTargetValueMilli,
      if (effectiveFrom != null) 'effective_from': effectiveFrom,
      if (effectiveUntil != null) 'effective_until': effectiveUntil,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitScheduleVersionsCompanion copyWith({
    Value<String>? id,
    Value<String>? habitId,
    Value<String>? kind,
    Value<int>? weekdaysMask,
    Value<int>? weeklyTargetDays,
    Value<int>? dailyTargetValueMilli,
    Value<String>? effectiveFrom,
    Value<String?>? effectiveUntil,
    Value<int>? createdAtUtc,
    Value<int>? rowid,
  }) {
    return HabitScheduleVersionsCompanion(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      kind: kind ?? this.kind,
      weekdaysMask: weekdaysMask ?? this.weekdaysMask,
      weeklyTargetDays: weeklyTargetDays ?? this.weeklyTargetDays,
      dailyTargetValueMilli:
          dailyTargetValueMilli ?? this.dailyTargetValueMilli,
      effectiveFrom: effectiveFrom ?? this.effectiveFrom,
      effectiveUntil: effectiveUntil ?? this.effectiveUntil,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (weekdaysMask.present) {
      map['weekdays_mask'] = Variable<int>(weekdaysMask.value);
    }
    if (weeklyTargetDays.present) {
      map['weekly_target_days'] = Variable<int>(weeklyTargetDays.value);
    }
    if (dailyTargetValueMilli.present) {
      map['daily_target_value_milli'] = Variable<int>(
        dailyTargetValueMilli.value,
      );
    }
    if (effectiveFrom.present) {
      map['effective_from'] = Variable<String>(effectiveFrom.value);
    }
    if (effectiveUntil.present) {
      map['effective_until'] = Variable<String>(effectiveUntil.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<int>(createdAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitScheduleVersionsCompanion(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('kind: $kind, ')
          ..write('weekdaysMask: $weekdaysMask, ')
          ..write('weeklyTargetDays: $weeklyTargetDays, ')
          ..write('dailyTargetValueMilli: $dailyTargetValueMilli, ')
          ..write('effectiveFrom: $effectiveFrom, ')
          ..write('effectiveUntil: $effectiveUntil, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HabitRecordsTable extends HabitRecords
    with TableInfo<$HabitRecordsTable, HabitRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _habitIdMeta = const VerificationMeta(
    'habitId',
  );
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
    'habit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES habits (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _businessDateMeta = const VerificationMeta(
    'businessDate',
  );
  @override
  late final GeneratedColumn<String> businessDate = GeneratedColumn<String>(
    'business_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMilliMeta = const VerificationMeta(
    'valueMilli',
  );
  @override
  late final GeneratedColumn<int> valueMilli = GeneratedColumn<int>(
    'value_milli',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isCompleteMeta = const VerificationMeta(
    'isComplete',
  );
  @override
  late final GeneratedColumn<bool> isComplete = GeneratedColumn<bool>(
    'is_complete',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_complete" IN (0, 1))',
    ),
  );
  static const VerificationMeta _timezoneIdMeta = const VerificationMeta(
    'timezoneId',
  );
  @override
  late final GeneratedColumn<String> timezoneId = GeneratedColumn<String>(
    'timezone_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _utcOffsetMinutesMeta = const VerificationMeta(
    'utcOffsetMinutes',
  );
  @override
  late final GeneratedColumn<int> utcOffsetMinutes = GeneratedColumn<int>(
    'utc_offset_minutes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtUtcMeta = const VerificationMeta(
    'createdAtUtc',
  );
  @override
  late final GeneratedColumn<int> createdAtUtc = GeneratedColumn<int>(
    'created_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtUtcMeta = const VerificationMeta(
    'updatedAtUtc',
  );
  @override
  late final GeneratedColumn<int> updatedAtUtc = GeneratedColumn<int>(
    'updated_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _writeSourceMeta = const VerificationMeta(
    'writeSource',
  );
  @override
  late final GeneratedColumn<String> writeSource = GeneratedColumn<String>(
    'write_source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    habitId,
    businessDate,
    valueMilli,
    isComplete,
    timezoneId,
    utcOffsetMinutes,
    createdAtUtc,
    updatedAtUtc,
    writeSource,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habit_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<HabitRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('habit_id')) {
      context.handle(
        _habitIdMeta,
        habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta),
      );
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('business_date')) {
      context.handle(
        _businessDateMeta,
        businessDate.isAcceptableOrUnknown(
          data['business_date']!,
          _businessDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_businessDateMeta);
    }
    if (data.containsKey('value_milli')) {
      context.handle(
        _valueMilliMeta,
        valueMilli.isAcceptableOrUnknown(data['value_milli']!, _valueMilliMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMilliMeta);
    }
    if (data.containsKey('is_complete')) {
      context.handle(
        _isCompleteMeta,
        isComplete.isAcceptableOrUnknown(data['is_complete']!, _isCompleteMeta),
      );
    } else if (isInserting) {
      context.missing(_isCompleteMeta);
    }
    if (data.containsKey('timezone_id')) {
      context.handle(
        _timezoneIdMeta,
        timezoneId.isAcceptableOrUnknown(data['timezone_id']!, _timezoneIdMeta),
      );
    } else if (isInserting) {
      context.missing(_timezoneIdMeta);
    }
    if (data.containsKey('utc_offset_minutes')) {
      context.handle(
        _utcOffsetMinutesMeta,
        utcOffsetMinutes.isAcceptableOrUnknown(
          data['utc_offset_minutes']!,
          _utcOffsetMinutesMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_utcOffsetMinutesMeta);
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
        _createdAtUtcMeta,
        createdAtUtc.isAcceptableOrUnknown(
          data['created_at_utc']!,
          _createdAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
        _updatedAtUtcMeta,
        updatedAtUtc.isAcceptableOrUnknown(
          data['updated_at_utc']!,
          _updatedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    if (data.containsKey('write_source')) {
      context.handle(
        _writeSourceMeta,
        writeSource.isAcceptableOrUnknown(
          data['write_source']!,
          _writeSourceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_writeSourceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {habitId, businessDate};
  @override
  HabitRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HabitRecord(
      habitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_id'],
      )!,
      businessDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}business_date'],
      )!,
      valueMilli: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value_milli'],
      )!,
      isComplete: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_complete'],
      )!,
      timezoneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}timezone_id'],
      )!,
      utcOffsetMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}utc_offset_minutes'],
      )!,
      createdAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_utc'],
      )!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_utc'],
      )!,
      writeSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}write_source'],
      )!,
    );
  }

  @override
  $HabitRecordsTable createAlias(String alias) {
    return $HabitRecordsTable(attachedDatabase, alias);
  }
}

class HabitRecord extends DataClass implements Insertable<HabitRecord> {
  final String habitId;
  final String businessDate;
  final int valueMilli;
  final bool isComplete;
  final String timezoneId;
  final int utcOffsetMinutes;
  final int createdAtUtc;
  final int updatedAtUtc;
  final String writeSource;
  const HabitRecord({
    required this.habitId,
    required this.businessDate,
    required this.valueMilli,
    required this.isComplete,
    required this.timezoneId,
    required this.utcOffsetMinutes,
    required this.createdAtUtc,
    required this.updatedAtUtc,
    required this.writeSource,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['habit_id'] = Variable<String>(habitId);
    map['business_date'] = Variable<String>(businessDate);
    map['value_milli'] = Variable<int>(valueMilli);
    map['is_complete'] = Variable<bool>(isComplete);
    map['timezone_id'] = Variable<String>(timezoneId);
    map['utc_offset_minutes'] = Variable<int>(utcOffsetMinutes);
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    map['write_source'] = Variable<String>(writeSource);
    return map;
  }

  HabitRecordsCompanion toCompanion(bool nullToAbsent) {
    return HabitRecordsCompanion(
      habitId: Value(habitId),
      businessDate: Value(businessDate),
      valueMilli: Value(valueMilli),
      isComplete: Value(isComplete),
      timezoneId: Value(timezoneId),
      utcOffsetMinutes: Value(utcOffsetMinutes),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
      writeSource: Value(writeSource),
    );
  }

  factory HabitRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HabitRecord(
      habitId: serializer.fromJson<String>(json['habitId']),
      businessDate: serializer.fromJson<String>(json['businessDate']),
      valueMilli: serializer.fromJson<int>(json['valueMilli']),
      isComplete: serializer.fromJson<bool>(json['isComplete']),
      timezoneId: serializer.fromJson<String>(json['timezoneId']),
      utcOffsetMinutes: serializer.fromJson<int>(json['utcOffsetMinutes']),
      createdAtUtc: serializer.fromJson<int>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
      writeSource: serializer.fromJson<String>(json['writeSource']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'habitId': serializer.toJson<String>(habitId),
      'businessDate': serializer.toJson<String>(businessDate),
      'valueMilli': serializer.toJson<int>(valueMilli),
      'isComplete': serializer.toJson<bool>(isComplete),
      'timezoneId': serializer.toJson<String>(timezoneId),
      'utcOffsetMinutes': serializer.toJson<int>(utcOffsetMinutes),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
      'writeSource': serializer.toJson<String>(writeSource),
    };
  }

  HabitRecord copyWith({
    String? habitId,
    String? businessDate,
    int? valueMilli,
    bool? isComplete,
    String? timezoneId,
    int? utcOffsetMinutes,
    int? createdAtUtc,
    int? updatedAtUtc,
    String? writeSource,
  }) => HabitRecord(
    habitId: habitId ?? this.habitId,
    businessDate: businessDate ?? this.businessDate,
    valueMilli: valueMilli ?? this.valueMilli,
    isComplete: isComplete ?? this.isComplete,
    timezoneId: timezoneId ?? this.timezoneId,
    utcOffsetMinutes: utcOffsetMinutes ?? this.utcOffsetMinutes,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    writeSource: writeSource ?? this.writeSource,
  );
  HabitRecord copyWithCompanion(HabitRecordsCompanion data) {
    return HabitRecord(
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      businessDate: data.businessDate.present
          ? data.businessDate.value
          : this.businessDate,
      valueMilli: data.valueMilli.present
          ? data.valueMilli.value
          : this.valueMilli,
      isComplete: data.isComplete.present
          ? data.isComplete.value
          : this.isComplete,
      timezoneId: data.timezoneId.present
          ? data.timezoneId.value
          : this.timezoneId,
      utcOffsetMinutes: data.utcOffsetMinutes.present
          ? data.utcOffsetMinutes.value
          : this.utcOffsetMinutes,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
      writeSource: data.writeSource.present
          ? data.writeSource.value
          : this.writeSource,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HabitRecord(')
          ..write('habitId: $habitId, ')
          ..write('businessDate: $businessDate, ')
          ..write('valueMilli: $valueMilli, ')
          ..write('isComplete: $isComplete, ')
          ..write('timezoneId: $timezoneId, ')
          ..write('utcOffsetMinutes: $utcOffsetMinutes, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('writeSource: $writeSource')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    habitId,
    businessDate,
    valueMilli,
    isComplete,
    timezoneId,
    utcOffsetMinutes,
    createdAtUtc,
    updatedAtUtc,
    writeSource,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HabitRecord &&
          other.habitId == this.habitId &&
          other.businessDate == this.businessDate &&
          other.valueMilli == this.valueMilli &&
          other.isComplete == this.isComplete &&
          other.timezoneId == this.timezoneId &&
          other.utcOffsetMinutes == this.utcOffsetMinutes &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc &&
          other.writeSource == this.writeSource);
}

class HabitRecordsCompanion extends UpdateCompanion<HabitRecord> {
  final Value<String> habitId;
  final Value<String> businessDate;
  final Value<int> valueMilli;
  final Value<bool> isComplete;
  final Value<String> timezoneId;
  final Value<int> utcOffsetMinutes;
  final Value<int> createdAtUtc;
  final Value<int> updatedAtUtc;
  final Value<String> writeSource;
  final Value<int> rowid;
  const HabitRecordsCompanion({
    this.habitId = const Value.absent(),
    this.businessDate = const Value.absent(),
    this.valueMilli = const Value.absent(),
    this.isComplete = const Value.absent(),
    this.timezoneId = const Value.absent(),
    this.utcOffsetMinutes = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.writeSource = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitRecordsCompanion.insert({
    required String habitId,
    required String businessDate,
    required int valueMilli,
    required bool isComplete,
    required String timezoneId,
    required int utcOffsetMinutes,
    required int createdAtUtc,
    required int updatedAtUtc,
    required String writeSource,
    this.rowid = const Value.absent(),
  }) : habitId = Value(habitId),
       businessDate = Value(businessDate),
       valueMilli = Value(valueMilli),
       isComplete = Value(isComplete),
       timezoneId = Value(timezoneId),
       utcOffsetMinutes = Value(utcOffsetMinutes),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc),
       writeSource = Value(writeSource);
  static Insertable<HabitRecord> custom({
    Expression<String>? habitId,
    Expression<String>? businessDate,
    Expression<int>? valueMilli,
    Expression<bool>? isComplete,
    Expression<String>? timezoneId,
    Expression<int>? utcOffsetMinutes,
    Expression<int>? createdAtUtc,
    Expression<int>? updatedAtUtc,
    Expression<String>? writeSource,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (habitId != null) 'habit_id': habitId,
      if (businessDate != null) 'business_date': businessDate,
      if (valueMilli != null) 'value_milli': valueMilli,
      if (isComplete != null) 'is_complete': isComplete,
      if (timezoneId != null) 'timezone_id': timezoneId,
      if (utcOffsetMinutes != null) 'utc_offset_minutes': utcOffsetMinutes,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (writeSource != null) 'write_source': writeSource,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitRecordsCompanion copyWith({
    Value<String>? habitId,
    Value<String>? businessDate,
    Value<int>? valueMilli,
    Value<bool>? isComplete,
    Value<String>? timezoneId,
    Value<int>? utcOffsetMinutes,
    Value<int>? createdAtUtc,
    Value<int>? updatedAtUtc,
    Value<String>? writeSource,
    Value<int>? rowid,
  }) {
    return HabitRecordsCompanion(
      habitId: habitId ?? this.habitId,
      businessDate: businessDate ?? this.businessDate,
      valueMilli: valueMilli ?? this.valueMilli,
      isComplete: isComplete ?? this.isComplete,
      timezoneId: timezoneId ?? this.timezoneId,
      utcOffsetMinutes: utcOffsetMinutes ?? this.utcOffsetMinutes,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      writeSource: writeSource ?? this.writeSource,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (businessDate.present) {
      map['business_date'] = Variable<String>(businessDate.value);
    }
    if (valueMilli.present) {
      map['value_milli'] = Variable<int>(valueMilli.value);
    }
    if (isComplete.present) {
      map['is_complete'] = Variable<bool>(isComplete.value);
    }
    if (timezoneId.present) {
      map['timezone_id'] = Variable<String>(timezoneId.value);
    }
    if (utcOffsetMinutes.present) {
      map['utc_offset_minutes'] = Variable<int>(utcOffsetMinutes.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<int>(createdAtUtc.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<int>(updatedAtUtc.value);
    }
    if (writeSource.present) {
      map['write_source'] = Variable<String>(writeSource.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitRecordsCompanion(')
          ..write('habitId: $habitId, ')
          ..write('businessDate: $businessDate, ')
          ..write('valueMilli: $valueMilli, ')
          ..write('isComplete: $isComplete, ')
          ..write('timezoneId: $timezoneId, ')
          ..write('utcOffsetMinutes: $utcOffsetMinutes, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('writeSource: $writeSource, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HabitRecordOperationsTable extends HabitRecordOperations
    with TableInfo<$HabitRecordOperationsTable, HabitRecordOperation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitRecordOperationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _operationIdMeta = const VerificationMeta(
    'operationId',
  );
  @override
  late final GeneratedColumn<String> operationId = GeneratedColumn<String>(
    'operation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _habitIdMeta = const VerificationMeta(
    'habitId',
  );
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
    'habit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES habits (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _businessDateMeta = const VerificationMeta(
    'businessDate',
  );
  @override
  late final GeneratedColumn<String> businessDate = GeneratedColumn<String>(
    'business_date',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operationTypeMeta = const VerificationMeta(
    'operationType',
  );
  @override
  late final GeneratedColumn<String> operationType = GeneratedColumn<String>(
    'operation_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _operandMilliMeta = const VerificationMeta(
    'operandMilli',
  );
  @override
  late final GeneratedColumn<int> operandMilli = GeneratedColumn<int>(
    'operand_milli',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _appliedAtUtcMeta = const VerificationMeta(
    'appliedAtUtc',
  );
  @override
  late final GeneratedColumn<int> appliedAtUtc = GeneratedColumn<int>(
    'applied_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _writeSourceMeta = const VerificationMeta(
    'writeSource',
  );
  @override
  late final GeneratedColumn<String> writeSource = GeneratedColumn<String>(
    'write_source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    operationId,
    habitId,
    businessDate,
    operationType,
    operandMilli,
    appliedAtUtc,
    writeSource,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habit_record_operations';
  @override
  VerificationContext validateIntegrity(
    Insertable<HabitRecordOperation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('operation_id')) {
      context.handle(
        _operationIdMeta,
        operationId.isAcceptableOrUnknown(
          data['operation_id']!,
          _operationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationIdMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(
        _habitIdMeta,
        habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta),
      );
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('business_date')) {
      context.handle(
        _businessDateMeta,
        businessDate.isAcceptableOrUnknown(
          data['business_date']!,
          _businessDateMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_businessDateMeta);
    }
    if (data.containsKey('operation_type')) {
      context.handle(
        _operationTypeMeta,
        operationType.isAcceptableOrUnknown(
          data['operation_type']!,
          _operationTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operationTypeMeta);
    }
    if (data.containsKey('operand_milli')) {
      context.handle(
        _operandMilliMeta,
        operandMilli.isAcceptableOrUnknown(
          data['operand_milli']!,
          _operandMilliMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_operandMilliMeta);
    }
    if (data.containsKey('applied_at_utc')) {
      context.handle(
        _appliedAtUtcMeta,
        appliedAtUtc.isAcceptableOrUnknown(
          data['applied_at_utc']!,
          _appliedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_appliedAtUtcMeta);
    }
    if (data.containsKey('write_source')) {
      context.handle(
        _writeSourceMeta,
        writeSource.isAcceptableOrUnknown(
          data['write_source']!,
          _writeSourceMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_writeSourceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {operationId};
  @override
  HabitRecordOperation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HabitRecordOperation(
      operationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_id'],
      )!,
      habitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_id'],
      )!,
      businessDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}business_date'],
      )!,
      operationType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}operation_type'],
      )!,
      operandMilli: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}operand_milli'],
      )!,
      appliedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}applied_at_utc'],
      )!,
      writeSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}write_source'],
      )!,
    );
  }

  @override
  $HabitRecordOperationsTable createAlias(String alias) {
    return $HabitRecordOperationsTable(attachedDatabase, alias);
  }
}

class HabitRecordOperation extends DataClass
    implements Insertable<HabitRecordOperation> {
  final String operationId;
  final String habitId;
  final String businessDate;
  final String operationType;
  final int operandMilli;
  final int appliedAtUtc;
  final String writeSource;
  const HabitRecordOperation({
    required this.operationId,
    required this.habitId,
    required this.businessDate,
    required this.operationType,
    required this.operandMilli,
    required this.appliedAtUtc,
    required this.writeSource,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['operation_id'] = Variable<String>(operationId);
    map['habit_id'] = Variable<String>(habitId);
    map['business_date'] = Variable<String>(businessDate);
    map['operation_type'] = Variable<String>(operationType);
    map['operand_milli'] = Variable<int>(operandMilli);
    map['applied_at_utc'] = Variable<int>(appliedAtUtc);
    map['write_source'] = Variable<String>(writeSource);
    return map;
  }

  HabitRecordOperationsCompanion toCompanion(bool nullToAbsent) {
    return HabitRecordOperationsCompanion(
      operationId: Value(operationId),
      habitId: Value(habitId),
      businessDate: Value(businessDate),
      operationType: Value(operationType),
      operandMilli: Value(operandMilli),
      appliedAtUtc: Value(appliedAtUtc),
      writeSource: Value(writeSource),
    );
  }

  factory HabitRecordOperation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HabitRecordOperation(
      operationId: serializer.fromJson<String>(json['operationId']),
      habitId: serializer.fromJson<String>(json['habitId']),
      businessDate: serializer.fromJson<String>(json['businessDate']),
      operationType: serializer.fromJson<String>(json['operationType']),
      operandMilli: serializer.fromJson<int>(json['operandMilli']),
      appliedAtUtc: serializer.fromJson<int>(json['appliedAtUtc']),
      writeSource: serializer.fromJson<String>(json['writeSource']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'operationId': serializer.toJson<String>(operationId),
      'habitId': serializer.toJson<String>(habitId),
      'businessDate': serializer.toJson<String>(businessDate),
      'operationType': serializer.toJson<String>(operationType),
      'operandMilli': serializer.toJson<int>(operandMilli),
      'appliedAtUtc': serializer.toJson<int>(appliedAtUtc),
      'writeSource': serializer.toJson<String>(writeSource),
    };
  }

  HabitRecordOperation copyWith({
    String? operationId,
    String? habitId,
    String? businessDate,
    String? operationType,
    int? operandMilli,
    int? appliedAtUtc,
    String? writeSource,
  }) => HabitRecordOperation(
    operationId: operationId ?? this.operationId,
    habitId: habitId ?? this.habitId,
    businessDate: businessDate ?? this.businessDate,
    operationType: operationType ?? this.operationType,
    operandMilli: operandMilli ?? this.operandMilli,
    appliedAtUtc: appliedAtUtc ?? this.appliedAtUtc,
    writeSource: writeSource ?? this.writeSource,
  );
  HabitRecordOperation copyWithCompanion(HabitRecordOperationsCompanion data) {
    return HabitRecordOperation(
      operationId: data.operationId.present
          ? data.operationId.value
          : this.operationId,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      businessDate: data.businessDate.present
          ? data.businessDate.value
          : this.businessDate,
      operationType: data.operationType.present
          ? data.operationType.value
          : this.operationType,
      operandMilli: data.operandMilli.present
          ? data.operandMilli.value
          : this.operandMilli,
      appliedAtUtc: data.appliedAtUtc.present
          ? data.appliedAtUtc.value
          : this.appliedAtUtc,
      writeSource: data.writeSource.present
          ? data.writeSource.value
          : this.writeSource,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HabitRecordOperation(')
          ..write('operationId: $operationId, ')
          ..write('habitId: $habitId, ')
          ..write('businessDate: $businessDate, ')
          ..write('operationType: $operationType, ')
          ..write('operandMilli: $operandMilli, ')
          ..write('appliedAtUtc: $appliedAtUtc, ')
          ..write('writeSource: $writeSource')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    operationId,
    habitId,
    businessDate,
    operationType,
    operandMilli,
    appliedAtUtc,
    writeSource,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HabitRecordOperation &&
          other.operationId == this.operationId &&
          other.habitId == this.habitId &&
          other.businessDate == this.businessDate &&
          other.operationType == this.operationType &&
          other.operandMilli == this.operandMilli &&
          other.appliedAtUtc == this.appliedAtUtc &&
          other.writeSource == this.writeSource);
}

class HabitRecordOperationsCompanion
    extends UpdateCompanion<HabitRecordOperation> {
  final Value<String> operationId;
  final Value<String> habitId;
  final Value<String> businessDate;
  final Value<String> operationType;
  final Value<int> operandMilli;
  final Value<int> appliedAtUtc;
  final Value<String> writeSource;
  final Value<int> rowid;
  const HabitRecordOperationsCompanion({
    this.operationId = const Value.absent(),
    this.habitId = const Value.absent(),
    this.businessDate = const Value.absent(),
    this.operationType = const Value.absent(),
    this.operandMilli = const Value.absent(),
    this.appliedAtUtc = const Value.absent(),
    this.writeSource = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitRecordOperationsCompanion.insert({
    required String operationId,
    required String habitId,
    required String businessDate,
    required String operationType,
    required int operandMilli,
    required int appliedAtUtc,
    required String writeSource,
    this.rowid = const Value.absent(),
  }) : operationId = Value(operationId),
       habitId = Value(habitId),
       businessDate = Value(businessDate),
       operationType = Value(operationType),
       operandMilli = Value(operandMilli),
       appliedAtUtc = Value(appliedAtUtc),
       writeSource = Value(writeSource);
  static Insertable<HabitRecordOperation> custom({
    Expression<String>? operationId,
    Expression<String>? habitId,
    Expression<String>? businessDate,
    Expression<String>? operationType,
    Expression<int>? operandMilli,
    Expression<int>? appliedAtUtc,
    Expression<String>? writeSource,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (operationId != null) 'operation_id': operationId,
      if (habitId != null) 'habit_id': habitId,
      if (businessDate != null) 'business_date': businessDate,
      if (operationType != null) 'operation_type': operationType,
      if (operandMilli != null) 'operand_milli': operandMilli,
      if (appliedAtUtc != null) 'applied_at_utc': appliedAtUtc,
      if (writeSource != null) 'write_source': writeSource,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitRecordOperationsCompanion copyWith({
    Value<String>? operationId,
    Value<String>? habitId,
    Value<String>? businessDate,
    Value<String>? operationType,
    Value<int>? operandMilli,
    Value<int>? appliedAtUtc,
    Value<String>? writeSource,
    Value<int>? rowid,
  }) {
    return HabitRecordOperationsCompanion(
      operationId: operationId ?? this.operationId,
      habitId: habitId ?? this.habitId,
      businessDate: businessDate ?? this.businessDate,
      operationType: operationType ?? this.operationType,
      operandMilli: operandMilli ?? this.operandMilli,
      appliedAtUtc: appliedAtUtc ?? this.appliedAtUtc,
      writeSource: writeSource ?? this.writeSource,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (operationId.present) {
      map['operation_id'] = Variable<String>(operationId.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (businessDate.present) {
      map['business_date'] = Variable<String>(businessDate.value);
    }
    if (operationType.present) {
      map['operation_type'] = Variable<String>(operationType.value);
    }
    if (operandMilli.present) {
      map['operand_milli'] = Variable<int>(operandMilli.value);
    }
    if (appliedAtUtc.present) {
      map['applied_at_utc'] = Variable<int>(appliedAtUtc.value);
    }
    if (writeSource.present) {
      map['write_source'] = Variable<String>(writeSource.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitRecordOperationsCompanion(')
          ..write('operationId: $operationId, ')
          ..write('habitId: $habitId, ')
          ..write('businessDate: $businessDate, ')
          ..write('operationType: $operationType, ')
          ..write('operandMilli: $operandMilli, ')
          ..write('appliedAtUtc: $appliedAtUtc, ')
          ..write('writeSource: $writeSource, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HabitPausesTable extends HabitPauses
    with TableInfo<$HabitPausesTable, HabitPause> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitPausesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _habitIdMeta = const VerificationMeta(
    'habitId',
  );
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
    'habit_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES habits (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _startsOnMeta = const VerificationMeta(
    'startsOn',
  );
  @override
  late final GeneratedColumn<String> startsOn = GeneratedColumn<String>(
    'starts_on',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endsOnMeta = const VerificationMeta('endsOn');
  @override
  late final GeneratedColumn<String> endsOn = GeneratedColumn<String>(
    'ends_on',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtUtcMeta = const VerificationMeta(
    'createdAtUtc',
  );
  @override
  late final GeneratedColumn<int> createdAtUtc = GeneratedColumn<int>(
    'created_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    habitId,
    startsOn,
    endsOn,
    createdAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habit_pauses';
  @override
  VerificationContext validateIntegrity(
    Insertable<HabitPause> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(
        _habitIdMeta,
        habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta),
      );
    } else if (isInserting) {
      context.missing(_habitIdMeta);
    }
    if (data.containsKey('starts_on')) {
      context.handle(
        _startsOnMeta,
        startsOn.isAcceptableOrUnknown(data['starts_on']!, _startsOnMeta),
      );
    } else if (isInserting) {
      context.missing(_startsOnMeta);
    }
    if (data.containsKey('ends_on')) {
      context.handle(
        _endsOnMeta,
        endsOn.isAcceptableOrUnknown(data['ends_on']!, _endsOnMeta),
      );
    }
    if (data.containsKey('created_at_utc')) {
      context.handle(
        _createdAtUtcMeta,
        createdAtUtc.isAcceptableOrUnknown(
          data['created_at_utc']!,
          _createdAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  HabitPause map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HabitPause(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      habitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_id'],
      )!,
      startsOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}starts_on'],
      )!,
      endsOn: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ends_on'],
      ),
      createdAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_utc'],
      )!,
    );
  }

  @override
  $HabitPausesTable createAlias(String alias) {
    return $HabitPausesTable(attachedDatabase, alias);
  }
}

class HabitPause extends DataClass implements Insertable<HabitPause> {
  final String id;
  final String habitId;
  final String startsOn;
  final String? endsOn;
  final int createdAtUtc;
  const HabitPause({
    required this.id,
    required this.habitId,
    required this.startsOn,
    this.endsOn,
    required this.createdAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['habit_id'] = Variable<String>(habitId);
    map['starts_on'] = Variable<String>(startsOn);
    if (!nullToAbsent || endsOn != null) {
      map['ends_on'] = Variable<String>(endsOn);
    }
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    return map;
  }

  HabitPausesCompanion toCompanion(bool nullToAbsent) {
    return HabitPausesCompanion(
      id: Value(id),
      habitId: Value(habitId),
      startsOn: Value(startsOn),
      endsOn: endsOn == null && nullToAbsent
          ? const Value.absent()
          : Value(endsOn),
      createdAtUtc: Value(createdAtUtc),
    );
  }

  factory HabitPause.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HabitPause(
      id: serializer.fromJson<String>(json['id']),
      habitId: serializer.fromJson<String>(json['habitId']),
      startsOn: serializer.fromJson<String>(json['startsOn']),
      endsOn: serializer.fromJson<String?>(json['endsOn']),
      createdAtUtc: serializer.fromJson<int>(json['createdAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'habitId': serializer.toJson<String>(habitId),
      'startsOn': serializer.toJson<String>(startsOn),
      'endsOn': serializer.toJson<String?>(endsOn),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
    };
  }

  HabitPause copyWith({
    String? id,
    String? habitId,
    String? startsOn,
    Value<String?> endsOn = const Value.absent(),
    int? createdAtUtc,
  }) => HabitPause(
    id: id ?? this.id,
    habitId: habitId ?? this.habitId,
    startsOn: startsOn ?? this.startsOn,
    endsOn: endsOn.present ? endsOn.value : this.endsOn,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
  );
  HabitPause copyWithCompanion(HabitPausesCompanion data) {
    return HabitPause(
      id: data.id.present ? data.id.value : this.id,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      startsOn: data.startsOn.present ? data.startsOn.value : this.startsOn,
      endsOn: data.endsOn.present ? data.endsOn.value : this.endsOn,
      createdAtUtc: data.createdAtUtc.present
          ? data.createdAtUtc.value
          : this.createdAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HabitPause(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('startsOn: $startsOn, ')
          ..write('endsOn: $endsOn, ')
          ..write('createdAtUtc: $createdAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, habitId, startsOn, endsOn, createdAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HabitPause &&
          other.id == this.id &&
          other.habitId == this.habitId &&
          other.startsOn == this.startsOn &&
          other.endsOn == this.endsOn &&
          other.createdAtUtc == this.createdAtUtc);
}

class HabitPausesCompanion extends UpdateCompanion<HabitPause> {
  final Value<String> id;
  final Value<String> habitId;
  final Value<String> startsOn;
  final Value<String?> endsOn;
  final Value<int> createdAtUtc;
  final Value<int> rowid;
  const HabitPausesCompanion({
    this.id = const Value.absent(),
    this.habitId = const Value.absent(),
    this.startsOn = const Value.absent(),
    this.endsOn = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitPausesCompanion.insert({
    required String id,
    required String habitId,
    required String startsOn,
    this.endsOn = const Value.absent(),
    required int createdAtUtc,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       habitId = Value(habitId),
       startsOn = Value(startsOn),
       createdAtUtc = Value(createdAtUtc);
  static Insertable<HabitPause> custom({
    Expression<String>? id,
    Expression<String>? habitId,
    Expression<String>? startsOn,
    Expression<String>? endsOn,
    Expression<int>? createdAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (habitId != null) 'habit_id': habitId,
      if (startsOn != null) 'starts_on': startsOn,
      if (endsOn != null) 'ends_on': endsOn,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitPausesCompanion copyWith({
    Value<String>? id,
    Value<String>? habitId,
    Value<String>? startsOn,
    Value<String?>? endsOn,
    Value<int>? createdAtUtc,
    Value<int>? rowid,
  }) {
    return HabitPausesCompanion(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      startsOn: startsOn ?? this.startsOn,
      endsOn: endsOn ?? this.endsOn,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (startsOn.present) {
      map['starts_on'] = Variable<String>(startsOn.value);
    }
    if (endsOn.present) {
      map['ends_on'] = Variable<String>(endsOn.value);
    }
    if (createdAtUtc.present) {
      map['created_at_utc'] = Variable<int>(createdAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitPausesCompanion(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('startsOn: $startsOn, ')
          ..write('endsOn: $endsOn, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueJsonMeta = const VerificationMeta(
    'valueJson',
  );
  @override
  late final GeneratedColumn<String> valueJson = GeneratedColumn<String>(
    'value_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtUtcMeta = const VerificationMeta(
    'updatedAtUtc',
  );
  @override
  late final GeneratedColumn<int> updatedAtUtc = GeneratedColumn<int>(
    'updated_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, valueJson, updatedAtUtc];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value_json')) {
      context.handle(
        _valueJsonMeta,
        valueJson.isAcceptableOrUnknown(data['value_json']!, _valueJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_valueJsonMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
        _updatedAtUtcMeta,
        updatedAtUtc.isAcceptableOrUnknown(
          data['updated_at_utc']!,
          _updatedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      valueJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value_json'],
      )!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_utc'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSetting extends DataClass implements Insertable<AppSetting> {
  final String key;
  final String valueJson;
  final int updatedAtUtc;
  const AppSetting({
    required this.key,
    required this.valueJson,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value_json'] = Variable<String>(valueJson);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(
      key: Value(key),
      valueJson: Value(valueJson),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory AppSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSetting(
      key: serializer.fromJson<String>(json['key']),
      valueJson: serializer.fromJson<String>(json['valueJson']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'valueJson': serializer.toJson<String>(valueJson),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  AppSetting copyWith({String? key, String? valueJson, int? updatedAtUtc}) =>
      AppSetting(
        key: key ?? this.key,
        valueJson: valueJson ?? this.valueJson,
        updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      );
  AppSetting copyWithCompanion(AppSettingsCompanion data) {
    return AppSetting(
      key: data.key.present ? data.key.value : this.key,
      valueJson: data.valueJson.present ? data.valueJson.value : this.valueJson,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSetting(')
          ..write('key: $key, ')
          ..write('valueJson: $valueJson, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, valueJson, updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSetting &&
          other.key == this.key &&
          other.valueJson == this.valueJson &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class AppSettingsCompanion extends UpdateCompanion<AppSetting> {
  final Value<String> key;
  final Value<String> valueJson;
  final Value<int> updatedAtUtc;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.valueJson = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String valueJson,
    required int updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       valueJson = Value(valueJson),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<AppSetting> custom({
    Expression<String>? key,
    Expression<String>? valueJson,
    Expression<int>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (valueJson != null) 'value_json': valueJson,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? valueJson,
    Value<int>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      valueJson: valueJson ?? this.valueJson,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (valueJson.present) {
      map['value_json'] = Variable<String>(valueJson.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<int>(updatedAtUtc.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('valueJson: $valueJson, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WidgetBindingsTable extends WidgetBindings
    with TableInfo<$WidgetBindingsTable, WidgetBinding> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WidgetBindingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _platformWidgetIdMeta = const VerificationMeta(
    'platformWidgetId',
  );
  @override
  late final GeneratedColumn<int> platformWidgetId = GeneratedColumn<int>(
    'platform_widget_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _habitIdMeta = const VerificationMeta(
    'habitId',
  );
  @override
  late final GeneratedColumn<String> habitId = GeneratedColumn<String>(
    'habit_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES habits (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _sizeClassMeta = const VerificationMeta(
    'sizeClass',
  );
  @override
  late final GeneratedColumn<String> sizeClass = GeneratedColumn<String>(
    'size_class',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtUtcMeta = const VerificationMeta(
    'updatedAtUtc',
  );
  @override
  late final GeneratedColumn<int> updatedAtUtc = GeneratedColumn<int>(
    'updated_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    platformWidgetId,
    kind,
    habitId,
    sizeClass,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'widget_bindings';
  @override
  VerificationContext validateIntegrity(
    Insertable<WidgetBinding> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('platform_widget_id')) {
      context.handle(
        _platformWidgetIdMeta,
        platformWidgetId.isAcceptableOrUnknown(
          data['platform_widget_id']!,
          _platformWidgetIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_platformWidgetIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('habit_id')) {
      context.handle(
        _habitIdMeta,
        habitId.isAcceptableOrUnknown(data['habit_id']!, _habitIdMeta),
      );
    }
    if (data.containsKey('size_class')) {
      context.handle(
        _sizeClassMeta,
        sizeClass.isAcceptableOrUnknown(data['size_class']!, _sizeClassMeta),
      );
    } else if (isInserting) {
      context.missing(_sizeClassMeta);
    }
    if (data.containsKey('updated_at_utc')) {
      context.handle(
        _updatedAtUtcMeta,
        updatedAtUtc.isAcceptableOrUnknown(
          data['updated_at_utc']!,
          _updatedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {platformWidgetId};
  @override
  WidgetBinding map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WidgetBinding(
      platformWidgetId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}platform_widget_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      habitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_id'],
      ),
      sizeClass: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}size_class'],
      )!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_utc'],
      )!,
    );
  }

  @override
  $WidgetBindingsTable createAlias(String alias) {
    return $WidgetBindingsTable(attachedDatabase, alias);
  }

  @override
  bool get withoutRowId => true;
}

class WidgetBinding extends DataClass implements Insertable<WidgetBinding> {
  final int platformWidgetId;
  final String kind;
  final String? habitId;
  final String sizeClass;
  final int updatedAtUtc;
  const WidgetBinding({
    required this.platformWidgetId,
    required this.kind,
    this.habitId,
    required this.sizeClass,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['platform_widget_id'] = Variable<int>(platformWidgetId);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || habitId != null) {
      map['habit_id'] = Variable<String>(habitId);
    }
    map['size_class'] = Variable<String>(sizeClass);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  WidgetBindingsCompanion toCompanion(bool nullToAbsent) {
    return WidgetBindingsCompanion(
      platformWidgetId: Value(platformWidgetId),
      kind: Value(kind),
      habitId: habitId == null && nullToAbsent
          ? const Value.absent()
          : Value(habitId),
      sizeClass: Value(sizeClass),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory WidgetBinding.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WidgetBinding(
      platformWidgetId: serializer.fromJson<int>(json['platformWidgetId']),
      kind: serializer.fromJson<String>(json['kind']),
      habitId: serializer.fromJson<String?>(json['habitId']),
      sizeClass: serializer.fromJson<String>(json['sizeClass']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'platformWidgetId': serializer.toJson<int>(platformWidgetId),
      'kind': serializer.toJson<String>(kind),
      'habitId': serializer.toJson<String?>(habitId),
      'sizeClass': serializer.toJson<String>(sizeClass),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  WidgetBinding copyWith({
    int? platformWidgetId,
    String? kind,
    Value<String?> habitId = const Value.absent(),
    String? sizeClass,
    int? updatedAtUtc,
  }) => WidgetBinding(
    platformWidgetId: platformWidgetId ?? this.platformWidgetId,
    kind: kind ?? this.kind,
    habitId: habitId.present ? habitId.value : this.habitId,
    sizeClass: sizeClass ?? this.sizeClass,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  WidgetBinding copyWithCompanion(WidgetBindingsCompanion data) {
    return WidgetBinding(
      platformWidgetId: data.platformWidgetId.present
          ? data.platformWidgetId.value
          : this.platformWidgetId,
      kind: data.kind.present ? data.kind.value : this.kind,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      sizeClass: data.sizeClass.present ? data.sizeClass.value : this.sizeClass,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WidgetBinding(')
          ..write('platformWidgetId: $platformWidgetId, ')
          ..write('kind: $kind, ')
          ..write('habitId: $habitId, ')
          ..write('sizeClass: $sizeClass, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(platformWidgetId, kind, habitId, sizeClass, updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WidgetBinding &&
          other.platformWidgetId == this.platformWidgetId &&
          other.kind == this.kind &&
          other.habitId == this.habitId &&
          other.sizeClass == this.sizeClass &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class WidgetBindingsCompanion extends UpdateCompanion<WidgetBinding> {
  final Value<int> platformWidgetId;
  final Value<String> kind;
  final Value<String?> habitId;
  final Value<String> sizeClass;
  final Value<int> updatedAtUtc;
  const WidgetBindingsCompanion({
    this.platformWidgetId = const Value.absent(),
    this.kind = const Value.absent(),
    this.habitId = const Value.absent(),
    this.sizeClass = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
  });
  WidgetBindingsCompanion.insert({
    required int platformWidgetId,
    required String kind,
    this.habitId = const Value.absent(),
    required String sizeClass,
    required int updatedAtUtc,
  }) : platformWidgetId = Value(platformWidgetId),
       kind = Value(kind),
       sizeClass = Value(sizeClass),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<WidgetBinding> custom({
    Expression<int>? platformWidgetId,
    Expression<String>? kind,
    Expression<String>? habitId,
    Expression<String>? sizeClass,
    Expression<int>? updatedAtUtc,
  }) {
    return RawValuesInsertable({
      if (platformWidgetId != null) 'platform_widget_id': platformWidgetId,
      if (kind != null) 'kind': kind,
      if (habitId != null) 'habit_id': habitId,
      if (sizeClass != null) 'size_class': sizeClass,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
    });
  }

  WidgetBindingsCompanion copyWith({
    Value<int>? platformWidgetId,
    Value<String>? kind,
    Value<String?>? habitId,
    Value<String>? sizeClass,
    Value<int>? updatedAtUtc,
  }) {
    return WidgetBindingsCompanion(
      platformWidgetId: platformWidgetId ?? this.platformWidgetId,
      kind: kind ?? this.kind,
      habitId: habitId ?? this.habitId,
      sizeClass: sizeClass ?? this.sizeClass,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (platformWidgetId.present) {
      map['platform_widget_id'] = Variable<int>(platformWidgetId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (sizeClass.present) {
      map['size_class'] = Variable<String>(sizeClass.value);
    }
    if (updatedAtUtc.present) {
      map['updated_at_utc'] = Variable<int>(updatedAtUtc.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WidgetBindingsCompanion(')
          ..write('platformWidgetId: $platformWidgetId, ')
          ..write('kind: $kind, ')
          ..write('habitId: $habitId, ')
          ..write('sizeClass: $sizeClass, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }
}

class $SchemaMetadataTable extends SchemaMetadata
    with TableInfo<$SchemaMetadataTable, SchemaMetadataData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SchemaMetadataTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _singletonIdMeta = const VerificationMeta(
    'singletonId',
  );
  @override
  late final GeneratedColumn<int> singletonId = GeneratedColumn<int>(
    'singleton_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _schemaVersionMeta = const VerificationMeta(
    'schemaVersion',
  );
  @override
  late final GeneratedColumn<int> schemaVersion = GeneratedColumn<int>(
    'schema_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _minimumReaderVersionMeta =
      const VerificationMeta('minimumReaderVersion');
  @override
  late final GeneratedColumn<int> minimumReaderVersion = GeneratedColumn<int>(
    'minimum_reader_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _migratedAtUtcMeta = const VerificationMeta(
    'migratedAtUtc',
  );
  @override
  late final GeneratedColumn<int> migratedAtUtc = GeneratedColumn<int>(
    'migrated_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    singletonId,
    schemaVersion,
    minimumReaderVersion,
    migratedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schema_metadata';
  @override
  VerificationContext validateIntegrity(
    Insertable<SchemaMetadataData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('singleton_id')) {
      context.handle(
        _singletonIdMeta,
        singletonId.isAcceptableOrUnknown(
          data['singleton_id']!,
          _singletonIdMeta,
        ),
      );
    }
    if (data.containsKey('schema_version')) {
      context.handle(
        _schemaVersionMeta,
        schemaVersion.isAcceptableOrUnknown(
          data['schema_version']!,
          _schemaVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_schemaVersionMeta);
    }
    if (data.containsKey('minimum_reader_version')) {
      context.handle(
        _minimumReaderVersionMeta,
        minimumReaderVersion.isAcceptableOrUnknown(
          data['minimum_reader_version']!,
          _minimumReaderVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_minimumReaderVersionMeta);
    }
    if (data.containsKey('migrated_at_utc')) {
      context.handle(
        _migratedAtUtcMeta,
        migratedAtUtc.isAcceptableOrUnknown(
          data['migrated_at_utc']!,
          _migratedAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_migratedAtUtcMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {singletonId};
  @override
  SchemaMetadataData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SchemaMetadataData(
      singletonId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}singleton_id'],
      )!,
      schemaVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}schema_version'],
      )!,
      minimumReaderVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minimum_reader_version'],
      )!,
      migratedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}migrated_at_utc'],
      )!,
    );
  }

  @override
  $SchemaMetadataTable createAlias(String alias) {
    return $SchemaMetadataTable(attachedDatabase, alias);
  }
}

class SchemaMetadataData extends DataClass
    implements Insertable<SchemaMetadataData> {
  final int singletonId;
  final int schemaVersion;
  final int minimumReaderVersion;
  final int migratedAtUtc;
  const SchemaMetadataData({
    required this.singletonId,
    required this.schemaVersion,
    required this.minimumReaderVersion,
    required this.migratedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['singleton_id'] = Variable<int>(singletonId);
    map['schema_version'] = Variable<int>(schemaVersion);
    map['minimum_reader_version'] = Variable<int>(minimumReaderVersion);
    map['migrated_at_utc'] = Variable<int>(migratedAtUtc);
    return map;
  }

  SchemaMetadataCompanion toCompanion(bool nullToAbsent) {
    return SchemaMetadataCompanion(
      singletonId: Value(singletonId),
      schemaVersion: Value(schemaVersion),
      minimumReaderVersion: Value(minimumReaderVersion),
      migratedAtUtc: Value(migratedAtUtc),
    );
  }

  factory SchemaMetadataData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SchemaMetadataData(
      singletonId: serializer.fromJson<int>(json['singletonId']),
      schemaVersion: serializer.fromJson<int>(json['schemaVersion']),
      minimumReaderVersion: serializer.fromJson<int>(
        json['minimumReaderVersion'],
      ),
      migratedAtUtc: serializer.fromJson<int>(json['migratedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'singletonId': serializer.toJson<int>(singletonId),
      'schemaVersion': serializer.toJson<int>(schemaVersion),
      'minimumReaderVersion': serializer.toJson<int>(minimumReaderVersion),
      'migratedAtUtc': serializer.toJson<int>(migratedAtUtc),
    };
  }

  SchemaMetadataData copyWith({
    int? singletonId,
    int? schemaVersion,
    int? minimumReaderVersion,
    int? migratedAtUtc,
  }) => SchemaMetadataData(
    singletonId: singletonId ?? this.singletonId,
    schemaVersion: schemaVersion ?? this.schemaVersion,
    minimumReaderVersion: minimumReaderVersion ?? this.minimumReaderVersion,
    migratedAtUtc: migratedAtUtc ?? this.migratedAtUtc,
  );
  SchemaMetadataData copyWithCompanion(SchemaMetadataCompanion data) {
    return SchemaMetadataData(
      singletonId: data.singletonId.present
          ? data.singletonId.value
          : this.singletonId,
      schemaVersion: data.schemaVersion.present
          ? data.schemaVersion.value
          : this.schemaVersion,
      minimumReaderVersion: data.minimumReaderVersion.present
          ? data.minimumReaderVersion.value
          : this.minimumReaderVersion,
      migratedAtUtc: data.migratedAtUtc.present
          ? data.migratedAtUtc.value
          : this.migratedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SchemaMetadataData(')
          ..write('singletonId: $singletonId, ')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('minimumReaderVersion: $minimumReaderVersion, ')
          ..write('migratedAtUtc: $migratedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    singletonId,
    schemaVersion,
    minimumReaderVersion,
    migratedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SchemaMetadataData &&
          other.singletonId == this.singletonId &&
          other.schemaVersion == this.schemaVersion &&
          other.minimumReaderVersion == this.minimumReaderVersion &&
          other.migratedAtUtc == this.migratedAtUtc);
}

class SchemaMetadataCompanion extends UpdateCompanion<SchemaMetadataData> {
  final Value<int> singletonId;
  final Value<int> schemaVersion;
  final Value<int> minimumReaderVersion;
  final Value<int> migratedAtUtc;
  const SchemaMetadataCompanion({
    this.singletonId = const Value.absent(),
    this.schemaVersion = const Value.absent(),
    this.minimumReaderVersion = const Value.absent(),
    this.migratedAtUtc = const Value.absent(),
  });
  SchemaMetadataCompanion.insert({
    this.singletonId = const Value.absent(),
    required int schemaVersion,
    required int minimumReaderVersion,
    required int migratedAtUtc,
  }) : schemaVersion = Value(schemaVersion),
       minimumReaderVersion = Value(minimumReaderVersion),
       migratedAtUtc = Value(migratedAtUtc);
  static Insertable<SchemaMetadataData> custom({
    Expression<int>? singletonId,
    Expression<int>? schemaVersion,
    Expression<int>? minimumReaderVersion,
    Expression<int>? migratedAtUtc,
  }) {
    return RawValuesInsertable({
      if (singletonId != null) 'singleton_id': singletonId,
      if (schemaVersion != null) 'schema_version': schemaVersion,
      if (minimumReaderVersion != null)
        'minimum_reader_version': minimumReaderVersion,
      if (migratedAtUtc != null) 'migrated_at_utc': migratedAtUtc,
    });
  }

  SchemaMetadataCompanion copyWith({
    Value<int>? singletonId,
    Value<int>? schemaVersion,
    Value<int>? minimumReaderVersion,
    Value<int>? migratedAtUtc,
  }) {
    return SchemaMetadataCompanion(
      singletonId: singletonId ?? this.singletonId,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      minimumReaderVersion: minimumReaderVersion ?? this.minimumReaderVersion,
      migratedAtUtc: migratedAtUtc ?? this.migratedAtUtc,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (singletonId.present) {
      map['singleton_id'] = Variable<int>(singletonId.value);
    }
    if (schemaVersion.present) {
      map['schema_version'] = Variable<int>(schemaVersion.value);
    }
    if (minimumReaderVersion.present) {
      map['minimum_reader_version'] = Variable<int>(minimumReaderVersion.value);
    }
    if (migratedAtUtc.present) {
      map['migrated_at_utc'] = Variable<int>(migratedAtUtc.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SchemaMetadataCompanion(')
          ..write('singletonId: $singletonId, ')
          ..write('schemaVersion: $schemaVersion, ')
          ..write('minimumReaderVersion: $minimumReaderVersion, ')
          ..write('migratedAtUtc: $migratedAtUtc')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $HabitsTable habits = $HabitsTable(this);
  late final $HabitScheduleVersionsTable habitScheduleVersions =
      $HabitScheduleVersionsTable(this);
  late final $HabitRecordsTable habitRecords = $HabitRecordsTable(this);
  late final $HabitRecordOperationsTable habitRecordOperations =
      $HabitRecordOperationsTable(this);
  late final $HabitPausesTable habitPauses = $HabitPausesTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final $WidgetBindingsTable widgetBindings = $WidgetBindingsTable(this);
  late final $SchemaMetadataTable schemaMetadata = $SchemaMetadataTable(this);
  late final Index idxHabitScheduleVersionsHabitEffectiveFrom = Index(
    'idx_habit_schedule_versions_habit_effective_from',
    'CREATE INDEX idx_habit_schedule_versions_habit_effective_from ON habit_schedule_versions (habit_id, effective_from)',
  );
  late final Index idxHabitRecordsBusinessDate = Index(
    'idx_habit_records_business_date',
    'CREATE INDEX idx_habit_records_business_date ON habit_records (business_date)',
  );
  late final Index idxHabitRecordOperationsHabitDate = Index(
    'idx_habit_record_operations_habit_date',
    'CREATE INDEX idx_habit_record_operations_habit_date ON habit_record_operations (habit_id, business_date)',
  );
  late final Index idxHabitPausesHabitStartsOn = Index(
    'idx_habit_pauses_habit_starts_on',
    'CREATE INDEX idx_habit_pauses_habit_starts_on ON habit_pauses (habit_id, starts_on)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    habits,
    habitScheduleVersions,
    habitRecords,
    habitRecordOperations,
    habitPauses,
    appSettings,
    widgetBindings,
    schemaMetadata,
    idxHabitScheduleVersionsHabitEffectiveFrom,
    idxHabitRecordsBusinessDate,
    idxHabitRecordOperationsHabitDate,
    idxHabitPausesHabitStartsOn,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'habits',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('habit_schedule_versions', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'habits',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('habit_records', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'habits',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('habit_record_operations', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'habits',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('habit_pauses', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'habits',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('widget_bindings', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$HabitsTableCreateCompanionBuilder =
    HabitsCompanion Function({
      required String id,
      required String name,
      required String recordType,
      required String unit,
      required int targetValueMilli,
      required int widgetStepMilli,
      required String colorToken,
      required int sortOrder,
      required String status,
      required String startsOn,
      required int createdAtUtc,
      required int updatedAtUtc,
      Value<int> rowid,
    });
typedef $$HabitsTableUpdateCompanionBuilder =
    HabitsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> recordType,
      Value<String> unit,
      Value<int> targetValueMilli,
      Value<int> widgetStepMilli,
      Value<String> colorToken,
      Value<int> sortOrder,
      Value<String> status,
      Value<String> startsOn,
      Value<int> createdAtUtc,
      Value<int> updatedAtUtc,
      Value<int> rowid,
    });

final class $$HabitsTableReferences
    extends BaseReferences<_$AppDatabase, $HabitsTable, Habit> {
  $$HabitsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<
    $HabitScheduleVersionsTable,
    List<HabitScheduleVersion>
  >
  _habitScheduleVersionsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.habitScheduleVersions,
        aliasName: 'habits__id__habit_schedule_versions__habit_id',
      );

  $$HabitScheduleVersionsTableProcessedTableManager
  get habitScheduleVersionsRefs {
    final manager = $$HabitScheduleVersionsTableTableManager(
      $_db,
      $_db.habitScheduleVersions,
    ).filter((f) => f.habitId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _habitScheduleVersionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$HabitRecordsTable, List<HabitRecord>>
  _habitRecordsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.habitRecords,
    aliasName: 'habits__id__habit_records__habit_id',
  );

  $$HabitRecordsTableProcessedTableManager get habitRecordsRefs {
    final manager = $$HabitRecordsTableTableManager(
      $_db,
      $_db.habitRecords,
    ).filter((f) => f.habitId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_habitRecordsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $HabitRecordOperationsTable,
    List<HabitRecordOperation>
  >
  _habitRecordOperationsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.habitRecordOperations,
        aliasName: 'habits__id__habit_record_operations__habit_id',
      );

  $$HabitRecordOperationsTableProcessedTableManager
  get habitRecordOperationsRefs {
    final manager = $$HabitRecordOperationsTableTableManager(
      $_db,
      $_db.habitRecordOperations,
    ).filter((f) => f.habitId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _habitRecordOperationsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$HabitPausesTable, List<HabitPause>>
  _habitPausesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.habitPauses,
    aliasName: 'habits__id__habit_pauses__habit_id',
  );

  $$HabitPausesTableProcessedTableManager get habitPausesRefs {
    final manager = $$HabitPausesTableTableManager(
      $_db,
      $_db.habitPauses,
    ).filter((f) => f.habitId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_habitPausesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$WidgetBindingsTable, List<WidgetBinding>>
  _widgetBindingsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.widgetBindings,
    aliasName: 'habits__id__widget_bindings__habit_id',
  );

  $$WidgetBindingsTableProcessedTableManager get widgetBindingsRefs {
    final manager = $$WidgetBindingsTableTableManager(
      $_db,
      $_db.widgetBindings,
    ).filter((f) => f.habitId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_widgetBindingsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$HabitsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recordType => $composableBuilder(
    column: $table.recordType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get targetValueMilli => $composableBuilder(
    column: $table.targetValueMilli,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get widgetStepMilli => $composableBuilder(
    column: $table.widgetStepMilli,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> habitScheduleVersionsRefs(
    Expression<bool> Function($$HabitScheduleVersionsTableFilterComposer f) f,
  ) {
    final $$HabitScheduleVersionsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.habitScheduleVersions,
          getReferencedColumn: (t) => t.habitId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$HabitScheduleVersionsTableFilterComposer(
                $db: $db,
                $table: $db.habitScheduleVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> habitRecordsRefs(
    Expression<bool> Function($$HabitRecordsTableFilterComposer f) f,
  ) {
    final $$HabitRecordsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.habitRecords,
      getReferencedColumn: (t) => t.habitId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitRecordsTableFilterComposer(
            $db: $db,
            $table: $db.habitRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> habitRecordOperationsRefs(
    Expression<bool> Function($$HabitRecordOperationsTableFilterComposer f) f,
  ) {
    final $$HabitRecordOperationsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.habitRecordOperations,
          getReferencedColumn: (t) => t.habitId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$HabitRecordOperationsTableFilterComposer(
                $db: $db,
                $table: $db.habitRecordOperations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> habitPausesRefs(
    Expression<bool> Function($$HabitPausesTableFilterComposer f) f,
  ) {
    final $$HabitPausesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.habitPauses,
      getReferencedColumn: (t) => t.habitId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitPausesTableFilterComposer(
            $db: $db,
            $table: $db.habitPauses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> widgetBindingsRefs(
    Expression<bool> Function($$WidgetBindingsTableFilterComposer f) f,
  ) {
    final $$WidgetBindingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.widgetBindings,
      getReferencedColumn: (t) => t.habitId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WidgetBindingsTableFilterComposer(
            $db: $db,
            $table: $db.widgetBindings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$HabitsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recordType => $composableBuilder(
    column: $table.recordType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get targetValueMilli => $composableBuilder(
    column: $table.targetValueMilli,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get widgetStepMilli => $composableBuilder(
    column: $table.widgetStepMilli,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HabitsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get recordType => $composableBuilder(
    column: $table.recordType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<int> get targetValueMilli => $composableBuilder(
    column: $table.targetValueMilli,
    builder: (column) => column,
  );

  GeneratedColumn<int> get widgetStepMilli => $composableBuilder(
    column: $table.widgetStepMilli,
    builder: (column) => column,
  );

  GeneratedColumn<String> get colorToken => $composableBuilder(
    column: $table.colorToken,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get startsOn =>
      $composableBuilder(column: $table.startsOn, builder: (column) => column);

  GeneratedColumn<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );

  Expression<T> habitScheduleVersionsRefs<T extends Object>(
    Expression<T> Function($$HabitScheduleVersionsTableAnnotationComposer a) f,
  ) {
    final $$HabitScheduleVersionsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.habitScheduleVersions,
          getReferencedColumn: (t) => t.habitId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$HabitScheduleVersionsTableAnnotationComposer(
                $db: $db,
                $table: $db.habitScheduleVersions,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> habitRecordsRefs<T extends Object>(
    Expression<T> Function($$HabitRecordsTableAnnotationComposer a) f,
  ) {
    final $$HabitRecordsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.habitRecords,
      getReferencedColumn: (t) => t.habitId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitRecordsTableAnnotationComposer(
            $db: $db,
            $table: $db.habitRecords,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> habitRecordOperationsRefs<T extends Object>(
    Expression<T> Function($$HabitRecordOperationsTableAnnotationComposer a) f,
  ) {
    final $$HabitRecordOperationsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.habitRecordOperations,
          getReferencedColumn: (t) => t.habitId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$HabitRecordOperationsTableAnnotationComposer(
                $db: $db,
                $table: $db.habitRecordOperations,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> habitPausesRefs<T extends Object>(
    Expression<T> Function($$HabitPausesTableAnnotationComposer a) f,
  ) {
    final $$HabitPausesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.habitPauses,
      getReferencedColumn: (t) => t.habitId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitPausesTableAnnotationComposer(
            $db: $db,
            $table: $db.habitPauses,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> widgetBindingsRefs<T extends Object>(
    Expression<T> Function($$WidgetBindingsTableAnnotationComposer a) f,
  ) {
    final $$WidgetBindingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.widgetBindings,
      getReferencedColumn: (t) => t.habitId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$WidgetBindingsTableAnnotationComposer(
            $db: $db,
            $table: $db.widgetBindings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$HabitsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitsTable,
          Habit,
          $$HabitsTableFilterComposer,
          $$HabitsTableOrderingComposer,
          $$HabitsTableAnnotationComposer,
          $$HabitsTableCreateCompanionBuilder,
          $$HabitsTableUpdateCompanionBuilder,
          (Habit, $$HabitsTableReferences),
          Habit,
          PrefetchHooks Function({
            bool habitScheduleVersionsRefs,
            bool habitRecordsRefs,
            bool habitRecordOperationsRefs,
            bool habitPausesRefs,
            bool widgetBindingsRefs,
          })
        > {
  $$HabitsTableTableManager(_$AppDatabase db, $HabitsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> recordType = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<int> targetValueMilli = const Value.absent(),
                Value<int> widgetStepMilli = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> startsOn = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitsCompanion(
                id: id,
                name: name,
                recordType: recordType,
                unit: unit,
                targetValueMilli: targetValueMilli,
                widgetStepMilli: widgetStepMilli,
                colorToken: colorToken,
                sortOrder: sortOrder,
                status: status,
                startsOn: startsOn,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String recordType,
                required String unit,
                required int targetValueMilli,
                required int widgetStepMilli,
                required String colorToken,
                required int sortOrder,
                required String status,
                required String startsOn,
                required int createdAtUtc,
                required int updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => HabitsCompanion.insert(
                id: id,
                name: name,
                recordType: recordType,
                unit: unit,
                targetValueMilli: targetValueMilli,
                widgetStepMilli: widgetStepMilli,
                colorToken: colorToken,
                sortOrder: sortOrder,
                status: status,
                startsOn: startsOn,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$HabitsTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                habitScheduleVersionsRefs = false,
                habitRecordsRefs = false,
                habitRecordOperationsRefs = false,
                habitPausesRefs = false,
                widgetBindingsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (habitScheduleVersionsRefs) db.habitScheduleVersions,
                    if (habitRecordsRefs) db.habitRecords,
                    if (habitRecordOperationsRefs) db.habitRecordOperations,
                    if (habitPausesRefs) db.habitPauses,
                    if (widgetBindingsRefs) db.widgetBindings,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (habitScheduleVersionsRefs)
                        await $_getPrefetchedData<
                          Habit,
                          $HabitsTable,
                          HabitScheduleVersion
                        >(
                          currentTable: table,
                          referencedTable: $$HabitsTableReferences
                              ._habitScheduleVersionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$HabitsTableReferences(
                                db,
                                table,
                                p0,
                              ).habitScheduleVersionsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.habitId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (habitRecordsRefs)
                        await $_getPrefetchedData<
                          Habit,
                          $HabitsTable,
                          HabitRecord
                        >(
                          currentTable: table,
                          referencedTable: $$HabitsTableReferences
                              ._habitRecordsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$HabitsTableReferences(
                                db,
                                table,
                                p0,
                              ).habitRecordsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.habitId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (habitRecordOperationsRefs)
                        await $_getPrefetchedData<
                          Habit,
                          $HabitsTable,
                          HabitRecordOperation
                        >(
                          currentTable: table,
                          referencedTable: $$HabitsTableReferences
                              ._habitRecordOperationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$HabitsTableReferences(
                                db,
                                table,
                                p0,
                              ).habitRecordOperationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.habitId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (habitPausesRefs)
                        await $_getPrefetchedData<
                          Habit,
                          $HabitsTable,
                          HabitPause
                        >(
                          currentTable: table,
                          referencedTable: $$HabitsTableReferences
                              ._habitPausesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$HabitsTableReferences(
                                db,
                                table,
                                p0,
                              ).habitPausesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.habitId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (widgetBindingsRefs)
                        await $_getPrefetchedData<
                          Habit,
                          $HabitsTable,
                          WidgetBinding
                        >(
                          currentTable: table,
                          referencedTable: $$HabitsTableReferences
                              ._widgetBindingsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$HabitsTableReferences(
                                db,
                                table,
                                p0,
                              ).widgetBindingsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.habitId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$HabitsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitsTable,
      Habit,
      $$HabitsTableFilterComposer,
      $$HabitsTableOrderingComposer,
      $$HabitsTableAnnotationComposer,
      $$HabitsTableCreateCompanionBuilder,
      $$HabitsTableUpdateCompanionBuilder,
      (Habit, $$HabitsTableReferences),
      Habit,
      PrefetchHooks Function({
        bool habitScheduleVersionsRefs,
        bool habitRecordsRefs,
        bool habitRecordOperationsRefs,
        bool habitPausesRefs,
        bool widgetBindingsRefs,
      })
    >;
typedef $$HabitScheduleVersionsTableCreateCompanionBuilder =
    HabitScheduleVersionsCompanion Function({
      required String id,
      required String habitId,
      required String kind,
      required int weekdaysMask,
      required int weeklyTargetDays,
      required int dailyTargetValueMilli,
      required String effectiveFrom,
      Value<String?> effectiveUntil,
      required int createdAtUtc,
      Value<int> rowid,
    });
typedef $$HabitScheduleVersionsTableUpdateCompanionBuilder =
    HabitScheduleVersionsCompanion Function({
      Value<String> id,
      Value<String> habitId,
      Value<String> kind,
      Value<int> weekdaysMask,
      Value<int> weeklyTargetDays,
      Value<int> dailyTargetValueMilli,
      Value<String> effectiveFrom,
      Value<String?> effectiveUntil,
      Value<int> createdAtUtc,
      Value<int> rowid,
    });

final class $$HabitScheduleVersionsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $HabitScheduleVersionsTable,
          HabitScheduleVersion
        > {
  $$HabitScheduleVersionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $HabitsTable _habitIdTable(_$AppDatabase db) =>
      db.habits.createAlias('habit_schedule_versions__habit_id__habits__id');

  $$HabitsTableProcessedTableManager get habitId {
    final $_column = $_itemColumn<String>('habit_id')!;

    final manager = $$HabitsTableTableManager(
      $_db,
      $_db.habits,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_habitIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$HabitScheduleVersionsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitScheduleVersionsTable> {
  $$HabitScheduleVersionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weekdaysMask => $composableBuilder(
    column: $table.weekdaysMask,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weeklyTargetDays => $composableBuilder(
    column: $table.weeklyTargetDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dailyTargetValueMilli => $composableBuilder(
    column: $table.dailyTargetValueMilli,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get effectiveFrom => $composableBuilder(
    column: $table.effectiveFrom,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get effectiveUntil => $composableBuilder(
    column: $table.effectiveUntil,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  $$HabitsTableFilterComposer get habitId {
    final $$HabitsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableFilterComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitScheduleVersionsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitScheduleVersionsTable> {
  $$HabitScheduleVersionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weekdaysMask => $composableBuilder(
    column: $table.weekdaysMask,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weeklyTargetDays => $composableBuilder(
    column: $table.weeklyTargetDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dailyTargetValueMilli => $composableBuilder(
    column: $table.dailyTargetValueMilli,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get effectiveFrom => $composableBuilder(
    column: $table.effectiveFrom,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get effectiveUntil => $composableBuilder(
    column: $table.effectiveUntil,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  $$HabitsTableOrderingComposer get habitId {
    final $$HabitsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableOrderingComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitScheduleVersionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitScheduleVersionsTable> {
  $$HabitScheduleVersionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get weekdaysMask => $composableBuilder(
    column: $table.weekdaysMask,
    builder: (column) => column,
  );

  GeneratedColumn<int> get weeklyTargetDays => $composableBuilder(
    column: $table.weeklyTargetDays,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dailyTargetValueMilli => $composableBuilder(
    column: $table.dailyTargetValueMilli,
    builder: (column) => column,
  );

  GeneratedColumn<String> get effectiveFrom => $composableBuilder(
    column: $table.effectiveFrom,
    builder: (column) => column,
  );

  GeneratedColumn<String> get effectiveUntil => $composableBuilder(
    column: $table.effectiveUntil,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  $$HabitsTableAnnotationComposer get habitId {
    final $$HabitsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableAnnotationComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitScheduleVersionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitScheduleVersionsTable,
          HabitScheduleVersion,
          $$HabitScheduleVersionsTableFilterComposer,
          $$HabitScheduleVersionsTableOrderingComposer,
          $$HabitScheduleVersionsTableAnnotationComposer,
          $$HabitScheduleVersionsTableCreateCompanionBuilder,
          $$HabitScheduleVersionsTableUpdateCompanionBuilder,
          (HabitScheduleVersion, $$HabitScheduleVersionsTableReferences),
          HabitScheduleVersion,
          PrefetchHooks Function({bool habitId})
        > {
  $$HabitScheduleVersionsTableTableManager(
    _$AppDatabase db,
    $HabitScheduleVersionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitScheduleVersionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$HabitScheduleVersionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$HabitScheduleVersionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> habitId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> weekdaysMask = const Value.absent(),
                Value<int> weeklyTargetDays = const Value.absent(),
                Value<int> dailyTargetValueMilli = const Value.absent(),
                Value<String> effectiveFrom = const Value.absent(),
                Value<String?> effectiveUntil = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitScheduleVersionsCompanion(
                id: id,
                habitId: habitId,
                kind: kind,
                weekdaysMask: weekdaysMask,
                weeklyTargetDays: weeklyTargetDays,
                dailyTargetValueMilli: dailyTargetValueMilli,
                effectiveFrom: effectiveFrom,
                effectiveUntil: effectiveUntil,
                createdAtUtc: createdAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String habitId,
                required String kind,
                required int weekdaysMask,
                required int weeklyTargetDays,
                required int dailyTargetValueMilli,
                required String effectiveFrom,
                Value<String?> effectiveUntil = const Value.absent(),
                required int createdAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => HabitScheduleVersionsCompanion.insert(
                id: id,
                habitId: habitId,
                kind: kind,
                weekdaysMask: weekdaysMask,
                weeklyTargetDays: weeklyTargetDays,
                dailyTargetValueMilli: dailyTargetValueMilli,
                effectiveFrom: effectiveFrom,
                effectiveUntil: effectiveUntil,
                createdAtUtc: createdAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$HabitScheduleVersionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({habitId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (habitId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.habitId,
                                referencedTable:
                                    $$HabitScheduleVersionsTableReferences
                                        ._habitIdTable(db),
                                referencedColumn:
                                    $$HabitScheduleVersionsTableReferences
                                        ._habitIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$HabitScheduleVersionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitScheduleVersionsTable,
      HabitScheduleVersion,
      $$HabitScheduleVersionsTableFilterComposer,
      $$HabitScheduleVersionsTableOrderingComposer,
      $$HabitScheduleVersionsTableAnnotationComposer,
      $$HabitScheduleVersionsTableCreateCompanionBuilder,
      $$HabitScheduleVersionsTableUpdateCompanionBuilder,
      (HabitScheduleVersion, $$HabitScheduleVersionsTableReferences),
      HabitScheduleVersion,
      PrefetchHooks Function({bool habitId})
    >;
typedef $$HabitRecordsTableCreateCompanionBuilder =
    HabitRecordsCompanion Function({
      required String habitId,
      required String businessDate,
      required int valueMilli,
      required bool isComplete,
      required String timezoneId,
      required int utcOffsetMinutes,
      required int createdAtUtc,
      required int updatedAtUtc,
      required String writeSource,
      Value<int> rowid,
    });
typedef $$HabitRecordsTableUpdateCompanionBuilder =
    HabitRecordsCompanion Function({
      Value<String> habitId,
      Value<String> businessDate,
      Value<int> valueMilli,
      Value<bool> isComplete,
      Value<String> timezoneId,
      Value<int> utcOffsetMinutes,
      Value<int> createdAtUtc,
      Value<int> updatedAtUtc,
      Value<String> writeSource,
      Value<int> rowid,
    });

final class $$HabitRecordsTableReferences
    extends BaseReferences<_$AppDatabase, $HabitRecordsTable, HabitRecord> {
  $$HabitRecordsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $HabitsTable _habitIdTable(_$AppDatabase db) =>
      db.habits.createAlias('habit_records__habit_id__habits__id');

  $$HabitsTableProcessedTableManager get habitId {
    final $_column = $_itemColumn<String>('habit_id')!;

    final manager = $$HabitsTableTableManager(
      $_db,
      $_db.habits,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_habitIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$HabitRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitRecordsTable> {
  $$HabitRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get valueMilli => $composableBuilder(
    column: $table.valueMilli,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get timezoneId => $composableBuilder(
    column: $table.timezoneId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get utcOffsetMinutes => $composableBuilder(
    column: $table.utcOffsetMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get writeSource => $composableBuilder(
    column: $table.writeSource,
    builder: (column) => ColumnFilters(column),
  );

  $$HabitsTableFilterComposer get habitId {
    final $$HabitsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableFilterComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitRecordsTable> {
  $$HabitRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get valueMilli => $composableBuilder(
    column: $table.valueMilli,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get timezoneId => $composableBuilder(
    column: $table.timezoneId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get utcOffsetMinutes => $composableBuilder(
    column: $table.utcOffsetMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get writeSource => $composableBuilder(
    column: $table.writeSource,
    builder: (column) => ColumnOrderings(column),
  );

  $$HabitsTableOrderingComposer get habitId {
    final $$HabitsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableOrderingComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitRecordsTable> {
  $$HabitRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get valueMilli => $composableBuilder(
    column: $table.valueMilli,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isComplete => $composableBuilder(
    column: $table.isComplete,
    builder: (column) => column,
  );

  GeneratedColumn<String> get timezoneId => $composableBuilder(
    column: $table.timezoneId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get utcOffsetMinutes => $composableBuilder(
    column: $table.utcOffsetMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<String> get writeSource => $composableBuilder(
    column: $table.writeSource,
    builder: (column) => column,
  );

  $$HabitsTableAnnotationComposer get habitId {
    final $$HabitsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableAnnotationComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitRecordsTable,
          HabitRecord,
          $$HabitRecordsTableFilterComposer,
          $$HabitRecordsTableOrderingComposer,
          $$HabitRecordsTableAnnotationComposer,
          $$HabitRecordsTableCreateCompanionBuilder,
          $$HabitRecordsTableUpdateCompanionBuilder,
          (HabitRecord, $$HabitRecordsTableReferences),
          HabitRecord,
          PrefetchHooks Function({bool habitId})
        > {
  $$HabitRecordsTableTableManager(_$AppDatabase db, $HabitRecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> habitId = const Value.absent(),
                Value<String> businessDate = const Value.absent(),
                Value<int> valueMilli = const Value.absent(),
                Value<bool> isComplete = const Value.absent(),
                Value<String> timezoneId = const Value.absent(),
                Value<int> utcOffsetMinutes = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<String> writeSource = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitRecordsCompanion(
                habitId: habitId,
                businessDate: businessDate,
                valueMilli: valueMilli,
                isComplete: isComplete,
                timezoneId: timezoneId,
                utcOffsetMinutes: utcOffsetMinutes,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                writeSource: writeSource,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String habitId,
                required String businessDate,
                required int valueMilli,
                required bool isComplete,
                required String timezoneId,
                required int utcOffsetMinutes,
                required int createdAtUtc,
                required int updatedAtUtc,
                required String writeSource,
                Value<int> rowid = const Value.absent(),
              }) => HabitRecordsCompanion.insert(
                habitId: habitId,
                businessDate: businessDate,
                valueMilli: valueMilli,
                isComplete: isComplete,
                timezoneId: timezoneId,
                utcOffsetMinutes: utcOffsetMinutes,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                writeSource: writeSource,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$HabitRecordsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({habitId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (habitId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.habitId,
                                referencedTable: $$HabitRecordsTableReferences
                                    ._habitIdTable(db),
                                referencedColumn: $$HabitRecordsTableReferences
                                    ._habitIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$HabitRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitRecordsTable,
      HabitRecord,
      $$HabitRecordsTableFilterComposer,
      $$HabitRecordsTableOrderingComposer,
      $$HabitRecordsTableAnnotationComposer,
      $$HabitRecordsTableCreateCompanionBuilder,
      $$HabitRecordsTableUpdateCompanionBuilder,
      (HabitRecord, $$HabitRecordsTableReferences),
      HabitRecord,
      PrefetchHooks Function({bool habitId})
    >;
typedef $$HabitRecordOperationsTableCreateCompanionBuilder =
    HabitRecordOperationsCompanion Function({
      required String operationId,
      required String habitId,
      required String businessDate,
      required String operationType,
      required int operandMilli,
      required int appliedAtUtc,
      required String writeSource,
      Value<int> rowid,
    });
typedef $$HabitRecordOperationsTableUpdateCompanionBuilder =
    HabitRecordOperationsCompanion Function({
      Value<String> operationId,
      Value<String> habitId,
      Value<String> businessDate,
      Value<String> operationType,
      Value<int> operandMilli,
      Value<int> appliedAtUtc,
      Value<String> writeSource,
      Value<int> rowid,
    });

final class $$HabitRecordOperationsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $HabitRecordOperationsTable,
          HabitRecordOperation
        > {
  $$HabitRecordOperationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $HabitsTable _habitIdTable(_$AppDatabase db) =>
      db.habits.createAlias('habit_record_operations__habit_id__habits__id');

  $$HabitsTableProcessedTableManager get habitId {
    final $_column = $_itemColumn<String>('habit_id')!;

    final manager = $$HabitsTableTableManager(
      $_db,
      $_db.habits,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_habitIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$HabitRecordOperationsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitRecordOperationsTable> {
  $$HabitRecordOperationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get operationType => $composableBuilder(
    column: $table.operationType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get operandMilli => $composableBuilder(
    column: $table.operandMilli,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get appliedAtUtc => $composableBuilder(
    column: $table.appliedAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get writeSource => $composableBuilder(
    column: $table.writeSource,
    builder: (column) => ColumnFilters(column),
  );

  $$HabitsTableFilterComposer get habitId {
    final $$HabitsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableFilterComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitRecordOperationsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitRecordOperationsTable> {
  $$HabitRecordOperationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get operationType => $composableBuilder(
    column: $table.operationType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get operandMilli => $composableBuilder(
    column: $table.operandMilli,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get appliedAtUtc => $composableBuilder(
    column: $table.appliedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get writeSource => $composableBuilder(
    column: $table.writeSource,
    builder: (column) => ColumnOrderings(column),
  );

  $$HabitsTableOrderingComposer get habitId {
    final $$HabitsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableOrderingComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitRecordOperationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitRecordOperationsTable> {
  $$HabitRecordOperationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get operationId => $composableBuilder(
    column: $table.operationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get operationType => $composableBuilder(
    column: $table.operationType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get operandMilli => $composableBuilder(
    column: $table.operandMilli,
    builder: (column) => column,
  );

  GeneratedColumn<int> get appliedAtUtc => $composableBuilder(
    column: $table.appliedAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<String> get writeSource => $composableBuilder(
    column: $table.writeSource,
    builder: (column) => column,
  );

  $$HabitsTableAnnotationComposer get habitId {
    final $$HabitsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableAnnotationComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitRecordOperationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitRecordOperationsTable,
          HabitRecordOperation,
          $$HabitRecordOperationsTableFilterComposer,
          $$HabitRecordOperationsTableOrderingComposer,
          $$HabitRecordOperationsTableAnnotationComposer,
          $$HabitRecordOperationsTableCreateCompanionBuilder,
          $$HabitRecordOperationsTableUpdateCompanionBuilder,
          (HabitRecordOperation, $$HabitRecordOperationsTableReferences),
          HabitRecordOperation,
          PrefetchHooks Function({bool habitId})
        > {
  $$HabitRecordOperationsTableTableManager(
    _$AppDatabase db,
    $HabitRecordOperationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitRecordOperationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$HabitRecordOperationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$HabitRecordOperationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> operationId = const Value.absent(),
                Value<String> habitId = const Value.absent(),
                Value<String> businessDate = const Value.absent(),
                Value<String> operationType = const Value.absent(),
                Value<int> operandMilli = const Value.absent(),
                Value<int> appliedAtUtc = const Value.absent(),
                Value<String> writeSource = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitRecordOperationsCompanion(
                operationId: operationId,
                habitId: habitId,
                businessDate: businessDate,
                operationType: operationType,
                operandMilli: operandMilli,
                appliedAtUtc: appliedAtUtc,
                writeSource: writeSource,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String operationId,
                required String habitId,
                required String businessDate,
                required String operationType,
                required int operandMilli,
                required int appliedAtUtc,
                required String writeSource,
                Value<int> rowid = const Value.absent(),
              }) => HabitRecordOperationsCompanion.insert(
                operationId: operationId,
                habitId: habitId,
                businessDate: businessDate,
                operationType: operationType,
                operandMilli: operandMilli,
                appliedAtUtc: appliedAtUtc,
                writeSource: writeSource,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$HabitRecordOperationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({habitId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (habitId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.habitId,
                                referencedTable:
                                    $$HabitRecordOperationsTableReferences
                                        ._habitIdTable(db),
                                referencedColumn:
                                    $$HabitRecordOperationsTableReferences
                                        ._habitIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$HabitRecordOperationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitRecordOperationsTable,
      HabitRecordOperation,
      $$HabitRecordOperationsTableFilterComposer,
      $$HabitRecordOperationsTableOrderingComposer,
      $$HabitRecordOperationsTableAnnotationComposer,
      $$HabitRecordOperationsTableCreateCompanionBuilder,
      $$HabitRecordOperationsTableUpdateCompanionBuilder,
      (HabitRecordOperation, $$HabitRecordOperationsTableReferences),
      HabitRecordOperation,
      PrefetchHooks Function({bool habitId})
    >;
typedef $$HabitPausesTableCreateCompanionBuilder =
    HabitPausesCompanion Function({
      required String id,
      required String habitId,
      required String startsOn,
      Value<String?> endsOn,
      required int createdAtUtc,
      Value<int> rowid,
    });
typedef $$HabitPausesTableUpdateCompanionBuilder =
    HabitPausesCompanion Function({
      Value<String> id,
      Value<String> habitId,
      Value<String> startsOn,
      Value<String?> endsOn,
      Value<int> createdAtUtc,
      Value<int> rowid,
    });

final class $$HabitPausesTableReferences
    extends BaseReferences<_$AppDatabase, $HabitPausesTable, HabitPause> {
  $$HabitPausesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $HabitsTable _habitIdTable(_$AppDatabase db) =>
      db.habits.createAlias('habit_pauses__habit_id__habits__id');

  $$HabitsTableProcessedTableManager get habitId {
    final $_column = $_itemColumn<String>('habit_id')!;

    final manager = $$HabitsTableTableManager(
      $_db,
      $_db.habits,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_habitIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$HabitPausesTableFilterComposer
    extends Composer<_$AppDatabase, $HabitPausesTable> {
  $$HabitPausesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endsOn => $composableBuilder(
    column: $table.endsOn,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  $$HabitsTableFilterComposer get habitId {
    final $$HabitsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableFilterComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitPausesTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitPausesTable> {
  $$HabitPausesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startsOn => $composableBuilder(
    column: $table.startsOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endsOn => $composableBuilder(
    column: $table.endsOn,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  $$HabitsTableOrderingComposer get habitId {
    final $$HabitsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableOrderingComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitPausesTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitPausesTable> {
  $$HabitPausesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get startsOn =>
      $composableBuilder(column: $table.startsOn, builder: (column) => column);

  GeneratedColumn<String> get endsOn =>
      $composableBuilder(column: $table.endsOn, builder: (column) => column);

  GeneratedColumn<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  $$HabitsTableAnnotationComposer get habitId {
    final $$HabitsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableAnnotationComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitPausesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitPausesTable,
          HabitPause,
          $$HabitPausesTableFilterComposer,
          $$HabitPausesTableOrderingComposer,
          $$HabitPausesTableAnnotationComposer,
          $$HabitPausesTableCreateCompanionBuilder,
          $$HabitPausesTableUpdateCompanionBuilder,
          (HabitPause, $$HabitPausesTableReferences),
          HabitPause,
          PrefetchHooks Function({bool habitId})
        > {
  $$HabitPausesTableTableManager(_$AppDatabase db, $HabitPausesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitPausesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitPausesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitPausesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> habitId = const Value.absent(),
                Value<String> startsOn = const Value.absent(),
                Value<String?> endsOn = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitPausesCompanion(
                id: id,
                habitId: habitId,
                startsOn: startsOn,
                endsOn: endsOn,
                createdAtUtc: createdAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String habitId,
                required String startsOn,
                Value<String?> endsOn = const Value.absent(),
                required int createdAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => HabitPausesCompanion.insert(
                id: id,
                habitId: habitId,
                startsOn: startsOn,
                endsOn: endsOn,
                createdAtUtc: createdAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$HabitPausesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({habitId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (habitId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.habitId,
                                referencedTable: $$HabitPausesTableReferences
                                    ._habitIdTable(db),
                                referencedColumn: $$HabitPausesTableReferences
                                    ._habitIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$HabitPausesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitPausesTable,
      HabitPause,
      $$HabitPausesTableFilterComposer,
      $$HabitPausesTableOrderingComposer,
      $$HabitPausesTableAnnotationComposer,
      $$HabitPausesTableCreateCompanionBuilder,
      $$HabitPausesTableUpdateCompanionBuilder,
      (HabitPause, $$HabitPausesTableReferences),
      HabitPause,
      PrefetchHooks Function({bool habitId})
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String valueJson,
      required int updatedAtUtc,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> valueJson,
      Value<int> updatedAtUtc,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get valueJson => $composableBuilder(
    column: $table.valueJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get valueJson =>
      $composableBuilder(column: $table.valueJson, builder: (column) => column);

  GeneratedColumn<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSetting,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSetting,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
          ),
          AppSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> valueJson = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(
                key: key,
                valueJson: valueJson,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                required String valueJson,
                required int updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                valueJson: valueJson,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSetting,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
      ),
      AppSetting,
      PrefetchHooks Function()
    >;
typedef $$WidgetBindingsTableCreateCompanionBuilder =
    WidgetBindingsCompanion Function({
      required int platformWidgetId,
      required String kind,
      Value<String?> habitId,
      required String sizeClass,
      required int updatedAtUtc,
    });
typedef $$WidgetBindingsTableUpdateCompanionBuilder =
    WidgetBindingsCompanion Function({
      Value<int> platformWidgetId,
      Value<String> kind,
      Value<String?> habitId,
      Value<String> sizeClass,
      Value<int> updatedAtUtc,
    });

final class $$WidgetBindingsTableReferences
    extends BaseReferences<_$AppDatabase, $WidgetBindingsTable, WidgetBinding> {
  $$WidgetBindingsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $HabitsTable _habitIdTable(_$AppDatabase db) =>
      db.habits.createAlias('widget_bindings__habit_id__habits__id');

  $$HabitsTableProcessedTableManager? get habitId {
    final $_column = $_itemColumn<String>('habit_id');
    if ($_column == null) return null;
    final manager = $$HabitsTableTableManager(
      $_db,
      $_db.habits,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_habitIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$WidgetBindingsTableFilterComposer
    extends Composer<_$AppDatabase, $WidgetBindingsTable> {
  $$WidgetBindingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get platformWidgetId => $composableBuilder(
    column: $table.platformWidgetId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sizeClass => $composableBuilder(
    column: $table.sizeClass,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  $$HabitsTableFilterComposer get habitId {
    final $$HabitsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableFilterComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WidgetBindingsTableOrderingComposer
    extends Composer<_$AppDatabase, $WidgetBindingsTable> {
  $$WidgetBindingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get platformWidgetId => $composableBuilder(
    column: $table.platformWidgetId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sizeClass => $composableBuilder(
    column: $table.sizeClass,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  $$HabitsTableOrderingComposer get habitId {
    final $$HabitsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableOrderingComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WidgetBindingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $WidgetBindingsTable> {
  $$WidgetBindingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get platformWidgetId => $composableBuilder(
    column: $table.platformWidgetId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get sizeClass =>
      $composableBuilder(column: $table.sizeClass, builder: (column) => column);

  GeneratedColumn<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );

  $$HabitsTableAnnotationComposer get habitId {
    final $$HabitsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habitId,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableAnnotationComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$WidgetBindingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $WidgetBindingsTable,
          WidgetBinding,
          $$WidgetBindingsTableFilterComposer,
          $$WidgetBindingsTableOrderingComposer,
          $$WidgetBindingsTableAnnotationComposer,
          $$WidgetBindingsTableCreateCompanionBuilder,
          $$WidgetBindingsTableUpdateCompanionBuilder,
          (WidgetBinding, $$WidgetBindingsTableReferences),
          WidgetBinding,
          PrefetchHooks Function({bool habitId})
        > {
  $$WidgetBindingsTableTableManager(
    _$AppDatabase db,
    $WidgetBindingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WidgetBindingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WidgetBindingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WidgetBindingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> platformWidgetId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String?> habitId = const Value.absent(),
                Value<String> sizeClass = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
              }) => WidgetBindingsCompanion(
                platformWidgetId: platformWidgetId,
                kind: kind,
                habitId: habitId,
                sizeClass: sizeClass,
                updatedAtUtc: updatedAtUtc,
              ),
          createCompanionCallback:
              ({
                required int platformWidgetId,
                required String kind,
                Value<String?> habitId = const Value.absent(),
                required String sizeClass,
                required int updatedAtUtc,
              }) => WidgetBindingsCompanion.insert(
                platformWidgetId: platformWidgetId,
                kind: kind,
                habitId: habitId,
                sizeClass: sizeClass,
                updatedAtUtc: updatedAtUtc,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$WidgetBindingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({habitId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (habitId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.habitId,
                                referencedTable: $$WidgetBindingsTableReferences
                                    ._habitIdTable(db),
                                referencedColumn:
                                    $$WidgetBindingsTableReferences
                                        ._habitIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$WidgetBindingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $WidgetBindingsTable,
      WidgetBinding,
      $$WidgetBindingsTableFilterComposer,
      $$WidgetBindingsTableOrderingComposer,
      $$WidgetBindingsTableAnnotationComposer,
      $$WidgetBindingsTableCreateCompanionBuilder,
      $$WidgetBindingsTableUpdateCompanionBuilder,
      (WidgetBinding, $$WidgetBindingsTableReferences),
      WidgetBinding,
      PrefetchHooks Function({bool habitId})
    >;
typedef $$SchemaMetadataTableCreateCompanionBuilder =
    SchemaMetadataCompanion Function({
      Value<int> singletonId,
      required int schemaVersion,
      required int minimumReaderVersion,
      required int migratedAtUtc,
    });
typedef $$SchemaMetadataTableUpdateCompanionBuilder =
    SchemaMetadataCompanion Function({
      Value<int> singletonId,
      Value<int> schemaVersion,
      Value<int> minimumReaderVersion,
      Value<int> migratedAtUtc,
    });

class $$SchemaMetadataTableFilterComposer
    extends Composer<_$AppDatabase, $SchemaMetadataTable> {
  $$SchemaMetadataTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minimumReaderVersion => $composableBuilder(
    column: $table.minimumReaderVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get migratedAtUtc => $composableBuilder(
    column: $table.migratedAtUtc,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SchemaMetadataTableOrderingComposer
    extends Composer<_$AppDatabase, $SchemaMetadataTable> {
  $$SchemaMetadataTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minimumReaderVersion => $composableBuilder(
    column: $table.minimumReaderVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get migratedAtUtc => $composableBuilder(
    column: $table.migratedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SchemaMetadataTableAnnotationComposer
    extends Composer<_$AppDatabase, $SchemaMetadataTable> {
  $$SchemaMetadataTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get singletonId => $composableBuilder(
    column: $table.singletonId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get schemaVersion => $composableBuilder(
    column: $table.schemaVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get minimumReaderVersion => $composableBuilder(
    column: $table.minimumReaderVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get migratedAtUtc => $composableBuilder(
    column: $table.migratedAtUtc,
    builder: (column) => column,
  );
}

class $$SchemaMetadataTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SchemaMetadataTable,
          SchemaMetadataData,
          $$SchemaMetadataTableFilterComposer,
          $$SchemaMetadataTableOrderingComposer,
          $$SchemaMetadataTableAnnotationComposer,
          $$SchemaMetadataTableCreateCompanionBuilder,
          $$SchemaMetadataTableUpdateCompanionBuilder,
          (
            SchemaMetadataData,
            BaseReferences<
              _$AppDatabase,
              $SchemaMetadataTable,
              SchemaMetadataData
            >,
          ),
          SchemaMetadataData,
          PrefetchHooks Function()
        > {
  $$SchemaMetadataTableTableManager(
    _$AppDatabase db,
    $SchemaMetadataTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SchemaMetadataTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SchemaMetadataTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SchemaMetadataTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> singletonId = const Value.absent(),
                Value<int> schemaVersion = const Value.absent(),
                Value<int> minimumReaderVersion = const Value.absent(),
                Value<int> migratedAtUtc = const Value.absent(),
              }) => SchemaMetadataCompanion(
                singletonId: singletonId,
                schemaVersion: schemaVersion,
                minimumReaderVersion: minimumReaderVersion,
                migratedAtUtc: migratedAtUtc,
              ),
          createCompanionCallback:
              ({
                Value<int> singletonId = const Value.absent(),
                required int schemaVersion,
                required int minimumReaderVersion,
                required int migratedAtUtc,
              }) => SchemaMetadataCompanion.insert(
                singletonId: singletonId,
                schemaVersion: schemaVersion,
                minimumReaderVersion: minimumReaderVersion,
                migratedAtUtc: migratedAtUtc,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SchemaMetadataTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SchemaMetadataTable,
      SchemaMetadataData,
      $$SchemaMetadataTableFilterComposer,
      $$SchemaMetadataTableOrderingComposer,
      $$SchemaMetadataTableAnnotationComposer,
      $$SchemaMetadataTableCreateCompanionBuilder,
      $$SchemaMetadataTableUpdateCompanionBuilder,
      (
        SchemaMetadataData,
        BaseReferences<_$AppDatabase, $SchemaMetadataTable, SchemaMetadataData>,
      ),
      SchemaMetadataData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$HabitsTableTableManager get habits =>
      $$HabitsTableTableManager(_db, _db.habits);
  $$HabitScheduleVersionsTableTableManager get habitScheduleVersions =>
      $$HabitScheduleVersionsTableTableManager(_db, _db.habitScheduleVersions);
  $$HabitRecordsTableTableManager get habitRecords =>
      $$HabitRecordsTableTableManager(_db, _db.habitRecords);
  $$HabitRecordOperationsTableTableManager get habitRecordOperations =>
      $$HabitRecordOperationsTableTableManager(_db, _db.habitRecordOperations);
  $$HabitPausesTableTableManager get habitPauses =>
      $$HabitPausesTableTableManager(_db, _db.habitPauses);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
  $$WidgetBindingsTableTableManager get widgetBindings =>
      $$WidgetBindingsTableTableManager(_db, _db.widgetBindings);
  $$SchemaMetadataTableTableManager get schemaMetadata =>
      $$SchemaMetadataTableTableManager(_db, _db.schemaMetadata);
}
