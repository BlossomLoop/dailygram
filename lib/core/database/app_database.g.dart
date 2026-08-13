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

class $HabitReminderConfigsTable extends HabitReminderConfigs
    with TableInfo<$HabitReminderConfigsTable, HabitReminderConfig> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitReminderConfigsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
  );
  static const VerificationMeta _followUpCountMeta = const VerificationMeta(
    'followUpCount',
  );
  @override
  late final GeneratedColumn<int> followUpCount = GeneratedColumn<int>(
    'follow_up_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(2),
  );
  static const VerificationMeta _followUpIntervalMinutesMeta =
      const VerificationMeta('followUpIntervalMinutes');
  @override
  late final GeneratedColumn<int> followUpIntervalMinutes =
      GeneratedColumn<int>(
        'follow_up_interval_minutes',
        aliasedName,
        false,
        type: DriftSqlType.int,
        requiredDuringInsert: false,
        defaultValue: const Constant(30),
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
    habitId,
    enabled,
    followUpCount,
    followUpIntervalMinutes,
    createdAtUtc,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habit_reminder_configs';
  @override
  VerificationContext validateIntegrity(
    Insertable<HabitReminderConfig> instance, {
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
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    } else if (isInserting) {
      context.missing(_enabledMeta);
    }
    if (data.containsKey('follow_up_count')) {
      context.handle(
        _followUpCountMeta,
        followUpCount.isAcceptableOrUnknown(
          data['follow_up_count']!,
          _followUpCountMeta,
        ),
      );
    }
    if (data.containsKey('follow_up_interval_minutes')) {
      context.handle(
        _followUpIntervalMinutesMeta,
        followUpIntervalMinutes.isAcceptableOrUnknown(
          data['follow_up_interval_minutes']!,
          _followUpIntervalMinutesMeta,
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
  Set<GeneratedColumn> get $primaryKey => {habitId};
  @override
  HabitReminderConfig map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HabitReminderConfig(
      habitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_id'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      followUpCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}follow_up_count'],
      )!,
      followUpIntervalMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}follow_up_interval_minutes'],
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
  $HabitReminderConfigsTable createAlias(String alias) {
    return $HabitReminderConfigsTable(attachedDatabase, alias);
  }
}

class HabitReminderConfig extends DataClass
    implements Insertable<HabitReminderConfig> {
  final String habitId;
  final bool enabled;
  final int followUpCount;
  final int followUpIntervalMinutes;
  final int createdAtUtc;
  final int updatedAtUtc;
  const HabitReminderConfig({
    required this.habitId,
    required this.enabled,
    required this.followUpCount,
    required this.followUpIntervalMinutes,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['habit_id'] = Variable<String>(habitId);
    map['enabled'] = Variable<bool>(enabled);
    map['follow_up_count'] = Variable<int>(followUpCount);
    map['follow_up_interval_minutes'] = Variable<int>(followUpIntervalMinutes);
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  HabitReminderConfigsCompanion toCompanion(bool nullToAbsent) {
    return HabitReminderConfigsCompanion(
      habitId: Value(habitId),
      enabled: Value(enabled),
      followUpCount: Value(followUpCount),
      followUpIntervalMinutes: Value(followUpIntervalMinutes),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory HabitReminderConfig.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HabitReminderConfig(
      habitId: serializer.fromJson<String>(json['habitId']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      followUpCount: serializer.fromJson<int>(json['followUpCount']),
      followUpIntervalMinutes: serializer.fromJson<int>(
        json['followUpIntervalMinutes'],
      ),
      createdAtUtc: serializer.fromJson<int>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'habitId': serializer.toJson<String>(habitId),
      'enabled': serializer.toJson<bool>(enabled),
      'followUpCount': serializer.toJson<int>(followUpCount),
      'followUpIntervalMinutes': serializer.toJson<int>(
        followUpIntervalMinutes,
      ),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  HabitReminderConfig copyWith({
    String? habitId,
    bool? enabled,
    int? followUpCount,
    int? followUpIntervalMinutes,
    int? createdAtUtc,
    int? updatedAtUtc,
  }) => HabitReminderConfig(
    habitId: habitId ?? this.habitId,
    enabled: enabled ?? this.enabled,
    followUpCount: followUpCount ?? this.followUpCount,
    followUpIntervalMinutes:
        followUpIntervalMinutes ?? this.followUpIntervalMinutes,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  HabitReminderConfig copyWithCompanion(HabitReminderConfigsCompanion data) {
    return HabitReminderConfig(
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      followUpCount: data.followUpCount.present
          ? data.followUpCount.value
          : this.followUpCount,
      followUpIntervalMinutes: data.followUpIntervalMinutes.present
          ? data.followUpIntervalMinutes.value
          : this.followUpIntervalMinutes,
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
    return (StringBuffer('HabitReminderConfig(')
          ..write('habitId: $habitId, ')
          ..write('enabled: $enabled, ')
          ..write('followUpCount: $followUpCount, ')
          ..write('followUpIntervalMinutes: $followUpIntervalMinutes, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    habitId,
    enabled,
    followUpCount,
    followUpIntervalMinutes,
    createdAtUtc,
    updatedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HabitReminderConfig &&
          other.habitId == this.habitId &&
          other.enabled == this.enabled &&
          other.followUpCount == this.followUpCount &&
          other.followUpIntervalMinutes == this.followUpIntervalMinutes &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class HabitReminderConfigsCompanion
    extends UpdateCompanion<HabitReminderConfig> {
  final Value<String> habitId;
  final Value<bool> enabled;
  final Value<int> followUpCount;
  final Value<int> followUpIntervalMinutes;
  final Value<int> createdAtUtc;
  final Value<int> updatedAtUtc;
  final Value<int> rowid;
  const HabitReminderConfigsCompanion({
    this.habitId = const Value.absent(),
    this.enabled = const Value.absent(),
    this.followUpCount = const Value.absent(),
    this.followUpIntervalMinutes = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitReminderConfigsCompanion.insert({
    required String habitId,
    required bool enabled,
    this.followUpCount = const Value.absent(),
    this.followUpIntervalMinutes = const Value.absent(),
    required int createdAtUtc,
    required int updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : habitId = Value(habitId),
       enabled = Value(enabled),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<HabitReminderConfig> custom({
    Expression<String>? habitId,
    Expression<bool>? enabled,
    Expression<int>? followUpCount,
    Expression<int>? followUpIntervalMinutes,
    Expression<int>? createdAtUtc,
    Expression<int>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (habitId != null) 'habit_id': habitId,
      if (enabled != null) 'enabled': enabled,
      if (followUpCount != null) 'follow_up_count': followUpCount,
      if (followUpIntervalMinutes != null)
        'follow_up_interval_minutes': followUpIntervalMinutes,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitReminderConfigsCompanion copyWith({
    Value<String>? habitId,
    Value<bool>? enabled,
    Value<int>? followUpCount,
    Value<int>? followUpIntervalMinutes,
    Value<int>? createdAtUtc,
    Value<int>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return HabitReminderConfigsCompanion(
      habitId: habitId ?? this.habitId,
      enabled: enabled ?? this.enabled,
      followUpCount: followUpCount ?? this.followUpCount,
      followUpIntervalMinutes:
          followUpIntervalMinutes ?? this.followUpIntervalMinutes,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (followUpCount.present) {
      map['follow_up_count'] = Variable<int>(followUpCount.value);
    }
    if (followUpIntervalMinutes.present) {
      map['follow_up_interval_minutes'] = Variable<int>(
        followUpIntervalMinutes.value,
      );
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
    return (StringBuffer('HabitReminderConfigsCompanion(')
          ..write('habitId: $habitId, ')
          ..write('enabled: $enabled, ')
          ..write('followUpCount: $followUpCount, ')
          ..write('followUpIntervalMinutes: $followUpIntervalMinutes, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HabitReminderTimesTable extends HabitReminderTimes
    with TableInfo<$HabitReminderTimesTable, HabitReminderTime> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitReminderTimesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _minuteOfDayMeta = const VerificationMeta(
    'minuteOfDay',
  );
  @override
  late final GeneratedColumn<int> minuteOfDay = GeneratedColumn<int>(
    'minute_of_day',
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    habitId,
    minuteOfDay,
    createdAtUtc,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habit_reminder_times';
  @override
  VerificationContext validateIntegrity(
    Insertable<HabitReminderTime> instance, {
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
    if (data.containsKey('minute_of_day')) {
      context.handle(
        _minuteOfDayMeta,
        minuteOfDay.isAcceptableOrUnknown(
          data['minute_of_day']!,
          _minuteOfDayMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_minuteOfDayMeta);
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
  HabitReminderTime map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HabitReminderTime(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      habitId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}habit_id'],
      )!,
      minuteOfDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minute_of_day'],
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
  $HabitReminderTimesTable createAlias(String alias) {
    return $HabitReminderTimesTable(attachedDatabase, alias);
  }
}

class HabitReminderTime extends DataClass
    implements Insertable<HabitReminderTime> {
  final String id;
  final String habitId;
  final int minuteOfDay;
  final int createdAtUtc;
  final int updatedAtUtc;
  const HabitReminderTime({
    required this.id,
    required this.habitId,
    required this.minuteOfDay,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['habit_id'] = Variable<String>(habitId);
    map['minute_of_day'] = Variable<int>(minuteOfDay);
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  HabitReminderTimesCompanion toCompanion(bool nullToAbsent) {
    return HabitReminderTimesCompanion(
      id: Value(id),
      habitId: Value(habitId),
      minuteOfDay: Value(minuteOfDay),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory HabitReminderTime.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HabitReminderTime(
      id: serializer.fromJson<String>(json['id']),
      habitId: serializer.fromJson<String>(json['habitId']),
      minuteOfDay: serializer.fromJson<int>(json['minuteOfDay']),
      createdAtUtc: serializer.fromJson<int>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'habitId': serializer.toJson<String>(habitId),
      'minuteOfDay': serializer.toJson<int>(minuteOfDay),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  HabitReminderTime copyWith({
    String? id,
    String? habitId,
    int? minuteOfDay,
    int? createdAtUtc,
    int? updatedAtUtc,
  }) => HabitReminderTime(
    id: id ?? this.id,
    habitId: habitId ?? this.habitId,
    minuteOfDay: minuteOfDay ?? this.minuteOfDay,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  HabitReminderTime copyWithCompanion(HabitReminderTimesCompanion data) {
    return HabitReminderTime(
      id: data.id.present ? data.id.value : this.id,
      habitId: data.habitId.present ? data.habitId.value : this.habitId,
      minuteOfDay: data.minuteOfDay.present
          ? data.minuteOfDay.value
          : this.minuteOfDay,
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
    return (StringBuffer('HabitReminderTime(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('minuteOfDay: $minuteOfDay, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, habitId, minuteOfDay, createdAtUtc, updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HabitReminderTime &&
          other.id == this.id &&
          other.habitId == this.habitId &&
          other.minuteOfDay == this.minuteOfDay &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class HabitReminderTimesCompanion extends UpdateCompanion<HabitReminderTime> {
  final Value<String> id;
  final Value<String> habitId;
  final Value<int> minuteOfDay;
  final Value<int> createdAtUtc;
  final Value<int> updatedAtUtc;
  final Value<int> rowid;
  const HabitReminderTimesCompanion({
    this.id = const Value.absent(),
    this.habitId = const Value.absent(),
    this.minuteOfDay = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitReminderTimesCompanion.insert({
    required String id,
    required String habitId,
    required int minuteOfDay,
    required int createdAtUtc,
    required int updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       habitId = Value(habitId),
       minuteOfDay = Value(minuteOfDay),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<HabitReminderTime> custom({
    Expression<String>? id,
    Expression<String>? habitId,
    Expression<int>? minuteOfDay,
    Expression<int>? createdAtUtc,
    Expression<int>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (habitId != null) 'habit_id': habitId,
      if (minuteOfDay != null) 'minute_of_day': minuteOfDay,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitReminderTimesCompanion copyWith({
    Value<String>? id,
    Value<String>? habitId,
    Value<int>? minuteOfDay,
    Value<int>? createdAtUtc,
    Value<int>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return HabitReminderTimesCompanion(
      id: id ?? this.id,
      habitId: habitId ?? this.habitId,
      minuteOfDay: minuteOfDay ?? this.minuteOfDay,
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
    if (habitId.present) {
      map['habit_id'] = Variable<String>(habitId.value);
    }
    if (minuteOfDay.present) {
      map['minute_of_day'] = Variable<int>(minuteOfDay.value);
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
    return (StringBuffer('HabitReminderTimesCompanion(')
          ..write('id: $id, ')
          ..write('habitId: $habitId, ')
          ..write('minuteOfDay: $minuteOfDay, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScheduledNotificationsTable extends ScheduledNotifications
    with TableInfo<$ScheduledNotificationsTable, ScheduledNotification> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScheduledNotificationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerTypeMeta = const VerificationMeta(
    'ownerType',
  );
  @override
  late final GeneratedColumn<String> ownerType = GeneratedColumn<String>(
    'owner_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ownerIdMeta = const VerificationMeta(
    'ownerId',
  );
  @override
  late final GeneratedColumn<String> ownerId = GeneratedColumn<String>(
    'owner_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceTimeIdMeta = const VerificationMeta(
    'sourceTimeId',
  );
  @override
  late final GeneratedColumn<String> sourceTimeId = GeneratedColumn<String>(
    'source_time_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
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
  static const VerificationMeta _fireAtUtcMeta = const VerificationMeta(
    'fireAtUtc',
  );
  @override
  late final GeneratedColumn<int> fireAtUtc = GeneratedColumn<int>(
    'fire_at_utc',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _expiresAtUtcMeta = const VerificationMeta(
    'expiresAtUtc',
  );
  @override
  late final GeneratedColumn<int> expiresAtUtc = GeneratedColumn<int>(
    'expires_at_utc',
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
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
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
  static const VerificationMeta _scheduleRevisionMeta = const VerificationMeta(
    'scheduleRevision',
  );
  @override
  late final GeneratedColumn<int> scheduleRevision = GeneratedColumn<int>(
    'schedule_revision',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _terminalReasonMeta = const VerificationMeta(
    'terminalReason',
  );
  @override
  late final GeneratedColumn<String> terminalReason = GeneratedColumn<String>(
    'terminal_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scheduledModeMeta = const VerificationMeta(
    'scheduledMode',
  );
  @override
  late final GeneratedColumn<String> scheduledMode = GeneratedColumn<String>(
    'scheduled_mode',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _payloadVersionMeta = const VerificationMeta(
    'payloadVersion',
  );
  @override
  late final GeneratedColumn<int> payloadVersion = GeneratedColumn<int>(
    'payload_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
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
    id,
    ownerType,
    ownerId,
    sourceTimeId,
    businessDate,
    fireAtUtc,
    expiresAtUtc,
    kind,
    sequence,
    status,
    scheduleRevision,
    terminalReason,
    scheduledMode,
    payloadVersion,
    payload,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scheduled_notifications';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScheduledNotification> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('owner_type')) {
      context.handle(
        _ownerTypeMeta,
        ownerType.isAcceptableOrUnknown(data['owner_type']!, _ownerTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerTypeMeta);
    }
    if (data.containsKey('owner_id')) {
      context.handle(
        _ownerIdMeta,
        ownerId.isAcceptableOrUnknown(data['owner_id']!, _ownerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_ownerIdMeta);
    }
    if (data.containsKey('source_time_id')) {
      context.handle(
        _sourceTimeIdMeta,
        sourceTimeId.isAcceptableOrUnknown(
          data['source_time_id']!,
          _sourceTimeIdMeta,
        ),
      );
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
    if (data.containsKey('fire_at_utc')) {
      context.handle(
        _fireAtUtcMeta,
        fireAtUtc.isAcceptableOrUnknown(data['fire_at_utc']!, _fireAtUtcMeta),
      );
    } else if (isInserting) {
      context.missing(_fireAtUtcMeta);
    }
    if (data.containsKey('expires_at_utc')) {
      context.handle(
        _expiresAtUtcMeta,
        expiresAtUtc.isAcceptableOrUnknown(
          data['expires_at_utc']!,
          _expiresAtUtcMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_expiresAtUtcMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('schedule_revision')) {
      context.handle(
        _scheduleRevisionMeta,
        scheduleRevision.isAcceptableOrUnknown(
          data['schedule_revision']!,
          _scheduleRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduleRevisionMeta);
    }
    if (data.containsKey('terminal_reason')) {
      context.handle(
        _terminalReasonMeta,
        terminalReason.isAcceptableOrUnknown(
          data['terminal_reason']!,
          _terminalReasonMeta,
        ),
      );
    }
    if (data.containsKey('scheduled_mode')) {
      context.handle(
        _scheduledModeMeta,
        scheduledMode.isAcceptableOrUnknown(
          data['scheduled_mode']!,
          _scheduledModeMeta,
        ),
      );
    }
    if (data.containsKey('payload_version')) {
      context.handle(
        _payloadVersionMeta,
        payloadVersion.isAcceptableOrUnknown(
          data['payload_version']!,
          _payloadVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadVersionMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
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
  ScheduledNotification map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduledNotification(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ownerType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_type'],
      )!,
      ownerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_id'],
      )!,
      sourceTimeId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_time_id'],
      ),
      businessDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}business_date'],
      )!,
      fireAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}fire_at_utc'],
      )!,
      expiresAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}expires_at_utc'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      scheduleRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}schedule_revision'],
      )!,
      terminalReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}terminal_reason'],
      ),
      scheduledMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scheduled_mode'],
      ),
      payloadVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}payload_version'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      updatedAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_utc'],
      )!,
    );
  }

  @override
  $ScheduledNotificationsTable createAlias(String alias) {
    return $ScheduledNotificationsTable(attachedDatabase, alias);
  }
}

class ScheduledNotification extends DataClass
    implements Insertable<ScheduledNotification> {
  final String id;
  final String ownerType;
  final String ownerId;
  final String? sourceTimeId;
  final String businessDate;
  final int fireAtUtc;
  final int expiresAtUtc;
  final String kind;
  final int sequence;
  final String status;
  final int scheduleRevision;
  final String? terminalReason;
  final String? scheduledMode;
  final int payloadVersion;
  final String payload;
  final int updatedAtUtc;
  const ScheduledNotification({
    required this.id,
    required this.ownerType,
    required this.ownerId,
    this.sourceTimeId,
    required this.businessDate,
    required this.fireAtUtc,
    required this.expiresAtUtc,
    required this.kind,
    required this.sequence,
    required this.status,
    required this.scheduleRevision,
    this.terminalReason,
    this.scheduledMode,
    required this.payloadVersion,
    required this.payload,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['owner_type'] = Variable<String>(ownerType);
    map['owner_id'] = Variable<String>(ownerId);
    if (!nullToAbsent || sourceTimeId != null) {
      map['source_time_id'] = Variable<String>(sourceTimeId);
    }
    map['business_date'] = Variable<String>(businessDate);
    map['fire_at_utc'] = Variable<int>(fireAtUtc);
    map['expires_at_utc'] = Variable<int>(expiresAtUtc);
    map['kind'] = Variable<String>(kind);
    map['sequence'] = Variable<int>(sequence);
    map['status'] = Variable<String>(status);
    map['schedule_revision'] = Variable<int>(scheduleRevision);
    if (!nullToAbsent || terminalReason != null) {
      map['terminal_reason'] = Variable<String>(terminalReason);
    }
    if (!nullToAbsent || scheduledMode != null) {
      map['scheduled_mode'] = Variable<String>(scheduledMode);
    }
    map['payload_version'] = Variable<int>(payloadVersion);
    map['payload'] = Variable<String>(payload);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  ScheduledNotificationsCompanion toCompanion(bool nullToAbsent) {
    return ScheduledNotificationsCompanion(
      id: Value(id),
      ownerType: Value(ownerType),
      ownerId: Value(ownerId),
      sourceTimeId: sourceTimeId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceTimeId),
      businessDate: Value(businessDate),
      fireAtUtc: Value(fireAtUtc),
      expiresAtUtc: Value(expiresAtUtc),
      kind: Value(kind),
      sequence: Value(sequence),
      status: Value(status),
      scheduleRevision: Value(scheduleRevision),
      terminalReason: terminalReason == null && nullToAbsent
          ? const Value.absent()
          : Value(terminalReason),
      scheduledMode: scheduledMode == null && nullToAbsent
          ? const Value.absent()
          : Value(scheduledMode),
      payloadVersion: Value(payloadVersion),
      payload: Value(payload),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory ScheduledNotification.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduledNotification(
      id: serializer.fromJson<String>(json['id']),
      ownerType: serializer.fromJson<String>(json['ownerType']),
      ownerId: serializer.fromJson<String>(json['ownerId']),
      sourceTimeId: serializer.fromJson<String?>(json['sourceTimeId']),
      businessDate: serializer.fromJson<String>(json['businessDate']),
      fireAtUtc: serializer.fromJson<int>(json['fireAtUtc']),
      expiresAtUtc: serializer.fromJson<int>(json['expiresAtUtc']),
      kind: serializer.fromJson<String>(json['kind']),
      sequence: serializer.fromJson<int>(json['sequence']),
      status: serializer.fromJson<String>(json['status']),
      scheduleRevision: serializer.fromJson<int>(json['scheduleRevision']),
      terminalReason: serializer.fromJson<String?>(json['terminalReason']),
      scheduledMode: serializer.fromJson<String?>(json['scheduledMode']),
      payloadVersion: serializer.fromJson<int>(json['payloadVersion']),
      payload: serializer.fromJson<String>(json['payload']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'ownerType': serializer.toJson<String>(ownerType),
      'ownerId': serializer.toJson<String>(ownerId),
      'sourceTimeId': serializer.toJson<String?>(sourceTimeId),
      'businessDate': serializer.toJson<String>(businessDate),
      'fireAtUtc': serializer.toJson<int>(fireAtUtc),
      'expiresAtUtc': serializer.toJson<int>(expiresAtUtc),
      'kind': serializer.toJson<String>(kind),
      'sequence': serializer.toJson<int>(sequence),
      'status': serializer.toJson<String>(status),
      'scheduleRevision': serializer.toJson<int>(scheduleRevision),
      'terminalReason': serializer.toJson<String?>(terminalReason),
      'scheduledMode': serializer.toJson<String?>(scheduledMode),
      'payloadVersion': serializer.toJson<int>(payloadVersion),
      'payload': serializer.toJson<String>(payload),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  ScheduledNotification copyWith({
    String? id,
    String? ownerType,
    String? ownerId,
    Value<String?> sourceTimeId = const Value.absent(),
    String? businessDate,
    int? fireAtUtc,
    int? expiresAtUtc,
    String? kind,
    int? sequence,
    String? status,
    int? scheduleRevision,
    Value<String?> terminalReason = const Value.absent(),
    Value<String?> scheduledMode = const Value.absent(),
    int? payloadVersion,
    String? payload,
    int? updatedAtUtc,
  }) => ScheduledNotification(
    id: id ?? this.id,
    ownerType: ownerType ?? this.ownerType,
    ownerId: ownerId ?? this.ownerId,
    sourceTimeId: sourceTimeId.present ? sourceTimeId.value : this.sourceTimeId,
    businessDate: businessDate ?? this.businessDate,
    fireAtUtc: fireAtUtc ?? this.fireAtUtc,
    expiresAtUtc: expiresAtUtc ?? this.expiresAtUtc,
    kind: kind ?? this.kind,
    sequence: sequence ?? this.sequence,
    status: status ?? this.status,
    scheduleRevision: scheduleRevision ?? this.scheduleRevision,
    terminalReason: terminalReason.present
        ? terminalReason.value
        : this.terminalReason,
    scheduledMode: scheduledMode.present
        ? scheduledMode.value
        : this.scheduledMode,
    payloadVersion: payloadVersion ?? this.payloadVersion,
    payload: payload ?? this.payload,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  ScheduledNotification copyWithCompanion(
    ScheduledNotificationsCompanion data,
  ) {
    return ScheduledNotification(
      id: data.id.present ? data.id.value : this.id,
      ownerType: data.ownerType.present ? data.ownerType.value : this.ownerType,
      ownerId: data.ownerId.present ? data.ownerId.value : this.ownerId,
      sourceTimeId: data.sourceTimeId.present
          ? data.sourceTimeId.value
          : this.sourceTimeId,
      businessDate: data.businessDate.present
          ? data.businessDate.value
          : this.businessDate,
      fireAtUtc: data.fireAtUtc.present ? data.fireAtUtc.value : this.fireAtUtc,
      expiresAtUtc: data.expiresAtUtc.present
          ? data.expiresAtUtc.value
          : this.expiresAtUtc,
      kind: data.kind.present ? data.kind.value : this.kind,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
      status: data.status.present ? data.status.value : this.status,
      scheduleRevision: data.scheduleRevision.present
          ? data.scheduleRevision.value
          : this.scheduleRevision,
      terminalReason: data.terminalReason.present
          ? data.terminalReason.value
          : this.terminalReason,
      scheduledMode: data.scheduledMode.present
          ? data.scheduledMode.value
          : this.scheduledMode,
      payloadVersion: data.payloadVersion.present
          ? data.payloadVersion.value
          : this.payloadVersion,
      payload: data.payload.present ? data.payload.value : this.payload,
      updatedAtUtc: data.updatedAtUtc.present
          ? data.updatedAtUtc.value
          : this.updatedAtUtc,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduledNotification(')
          ..write('id: $id, ')
          ..write('ownerType: $ownerType, ')
          ..write('ownerId: $ownerId, ')
          ..write('sourceTimeId: $sourceTimeId, ')
          ..write('businessDate: $businessDate, ')
          ..write('fireAtUtc: $fireAtUtc, ')
          ..write('expiresAtUtc: $expiresAtUtc, ')
          ..write('kind: $kind, ')
          ..write('sequence: $sequence, ')
          ..write('status: $status, ')
          ..write('scheduleRevision: $scheduleRevision, ')
          ..write('terminalReason: $terminalReason, ')
          ..write('scheduledMode: $scheduledMode, ')
          ..write('payloadVersion: $payloadVersion, ')
          ..write('payload: $payload, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    ownerType,
    ownerId,
    sourceTimeId,
    businessDate,
    fireAtUtc,
    expiresAtUtc,
    kind,
    sequence,
    status,
    scheduleRevision,
    terminalReason,
    scheduledMode,
    payloadVersion,
    payload,
    updatedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduledNotification &&
          other.id == this.id &&
          other.ownerType == this.ownerType &&
          other.ownerId == this.ownerId &&
          other.sourceTimeId == this.sourceTimeId &&
          other.businessDate == this.businessDate &&
          other.fireAtUtc == this.fireAtUtc &&
          other.expiresAtUtc == this.expiresAtUtc &&
          other.kind == this.kind &&
          other.sequence == this.sequence &&
          other.status == this.status &&
          other.scheduleRevision == this.scheduleRevision &&
          other.terminalReason == this.terminalReason &&
          other.scheduledMode == this.scheduledMode &&
          other.payloadVersion == this.payloadVersion &&
          other.payload == this.payload &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class ScheduledNotificationsCompanion
    extends UpdateCompanion<ScheduledNotification> {
  final Value<String> id;
  final Value<String> ownerType;
  final Value<String> ownerId;
  final Value<String?> sourceTimeId;
  final Value<String> businessDate;
  final Value<int> fireAtUtc;
  final Value<int> expiresAtUtc;
  final Value<String> kind;
  final Value<int> sequence;
  final Value<String> status;
  final Value<int> scheduleRevision;
  final Value<String?> terminalReason;
  final Value<String?> scheduledMode;
  final Value<int> payloadVersion;
  final Value<String> payload;
  final Value<int> updatedAtUtc;
  final Value<int> rowid;
  const ScheduledNotificationsCompanion({
    this.id = const Value.absent(),
    this.ownerType = const Value.absent(),
    this.ownerId = const Value.absent(),
    this.sourceTimeId = const Value.absent(),
    this.businessDate = const Value.absent(),
    this.fireAtUtc = const Value.absent(),
    this.expiresAtUtc = const Value.absent(),
    this.kind = const Value.absent(),
    this.sequence = const Value.absent(),
    this.status = const Value.absent(),
    this.scheduleRevision = const Value.absent(),
    this.terminalReason = const Value.absent(),
    this.scheduledMode = const Value.absent(),
    this.payloadVersion = const Value.absent(),
    this.payload = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScheduledNotificationsCompanion.insert({
    required String id,
    required String ownerType,
    required String ownerId,
    this.sourceTimeId = const Value.absent(),
    required String businessDate,
    required int fireAtUtc,
    required int expiresAtUtc,
    required String kind,
    required int sequence,
    required String status,
    required int scheduleRevision,
    this.terminalReason = const Value.absent(),
    this.scheduledMode = const Value.absent(),
    required int payloadVersion,
    required String payload,
    required int updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ownerType = Value(ownerType),
       ownerId = Value(ownerId),
       businessDate = Value(businessDate),
       fireAtUtc = Value(fireAtUtc),
       expiresAtUtc = Value(expiresAtUtc),
       kind = Value(kind),
       sequence = Value(sequence),
       status = Value(status),
       scheduleRevision = Value(scheduleRevision),
       payloadVersion = Value(payloadVersion),
       payload = Value(payload),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<ScheduledNotification> custom({
    Expression<String>? id,
    Expression<String>? ownerType,
    Expression<String>? ownerId,
    Expression<String>? sourceTimeId,
    Expression<String>? businessDate,
    Expression<int>? fireAtUtc,
    Expression<int>? expiresAtUtc,
    Expression<String>? kind,
    Expression<int>? sequence,
    Expression<String>? status,
    Expression<int>? scheduleRevision,
    Expression<String>? terminalReason,
    Expression<String>? scheduledMode,
    Expression<int>? payloadVersion,
    Expression<String>? payload,
    Expression<int>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ownerType != null) 'owner_type': ownerType,
      if (ownerId != null) 'owner_id': ownerId,
      if (sourceTimeId != null) 'source_time_id': sourceTimeId,
      if (businessDate != null) 'business_date': businessDate,
      if (fireAtUtc != null) 'fire_at_utc': fireAtUtc,
      if (expiresAtUtc != null) 'expires_at_utc': expiresAtUtc,
      if (kind != null) 'kind': kind,
      if (sequence != null) 'sequence': sequence,
      if (status != null) 'status': status,
      if (scheduleRevision != null) 'schedule_revision': scheduleRevision,
      if (terminalReason != null) 'terminal_reason': terminalReason,
      if (scheduledMode != null) 'scheduled_mode': scheduledMode,
      if (payloadVersion != null) 'payload_version': payloadVersion,
      if (payload != null) 'payload': payload,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScheduledNotificationsCompanion copyWith({
    Value<String>? id,
    Value<String>? ownerType,
    Value<String>? ownerId,
    Value<String?>? sourceTimeId,
    Value<String>? businessDate,
    Value<int>? fireAtUtc,
    Value<int>? expiresAtUtc,
    Value<String>? kind,
    Value<int>? sequence,
    Value<String>? status,
    Value<int>? scheduleRevision,
    Value<String?>? terminalReason,
    Value<String?>? scheduledMode,
    Value<int>? payloadVersion,
    Value<String>? payload,
    Value<int>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return ScheduledNotificationsCompanion(
      id: id ?? this.id,
      ownerType: ownerType ?? this.ownerType,
      ownerId: ownerId ?? this.ownerId,
      sourceTimeId: sourceTimeId ?? this.sourceTimeId,
      businessDate: businessDate ?? this.businessDate,
      fireAtUtc: fireAtUtc ?? this.fireAtUtc,
      expiresAtUtc: expiresAtUtc ?? this.expiresAtUtc,
      kind: kind ?? this.kind,
      sequence: sequence ?? this.sequence,
      status: status ?? this.status,
      scheduleRevision: scheduleRevision ?? this.scheduleRevision,
      terminalReason: terminalReason ?? this.terminalReason,
      scheduledMode: scheduledMode ?? this.scheduledMode,
      payloadVersion: payloadVersion ?? this.payloadVersion,
      payload: payload ?? this.payload,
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
    if (ownerType.present) {
      map['owner_type'] = Variable<String>(ownerType.value);
    }
    if (ownerId.present) {
      map['owner_id'] = Variable<String>(ownerId.value);
    }
    if (sourceTimeId.present) {
      map['source_time_id'] = Variable<String>(sourceTimeId.value);
    }
    if (businessDate.present) {
      map['business_date'] = Variable<String>(businessDate.value);
    }
    if (fireAtUtc.present) {
      map['fire_at_utc'] = Variable<int>(fireAtUtc.value);
    }
    if (expiresAtUtc.present) {
      map['expires_at_utc'] = Variable<int>(expiresAtUtc.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (scheduleRevision.present) {
      map['schedule_revision'] = Variable<int>(scheduleRevision.value);
    }
    if (terminalReason.present) {
      map['terminal_reason'] = Variable<String>(terminalReason.value);
    }
    if (scheduledMode.present) {
      map['scheduled_mode'] = Variable<String>(scheduledMode.value);
    }
    if (payloadVersion.present) {
      map['payload_version'] = Variable<int>(payloadVersion.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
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
    return (StringBuffer('ScheduledNotificationsCompanion(')
          ..write('id: $id, ')
          ..write('ownerType: $ownerType, ')
          ..write('ownerId: $ownerId, ')
          ..write('sourceTimeId: $sourceTimeId, ')
          ..write('businessDate: $businessDate, ')
          ..write('fireAtUtc: $fireAtUtc, ')
          ..write('expiresAtUtc: $expiresAtUtc, ')
          ..write('kind: $kind, ')
          ..write('sequence: $sequence, ')
          ..write('status: $status, ')
          ..write('scheduleRevision: $scheduleRevision, ')
          ..write('terminalReason: $terminalReason, ')
          ..write('scheduledMode: $scheduledMode, ')
          ..write('payloadVersion: $payloadVersion, ')
          ..write('payload: $payload, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NotificationCancellationDebtsTable extends NotificationCancellationDebts
    with
        TableInfo<
          $NotificationCancellationDebtsTable,
          NotificationCancellationDebt
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotificationCancellationDebtsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _stableIdMeta = const VerificationMeta(
    'stableId',
  );
  @override
  late final GeneratedColumn<String> stableId = GeneratedColumn<String>(
    'stable_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scheduleRevisionMeta = const VerificationMeta(
    'scheduleRevision',
  );
  @override
  late final GeneratedColumn<int> scheduleRevision = GeneratedColumn<int>(
    'schedule_revision',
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
  @override
  List<GeneratedColumn> get $columns => [
    stableId,
    scheduleRevision,
    createdAtUtc,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notification_cancellation_debts';
  @override
  VerificationContext validateIntegrity(
    Insertable<NotificationCancellationDebt> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('stable_id')) {
      context.handle(
        _stableIdMeta,
        stableId.isAcceptableOrUnknown(data['stable_id']!, _stableIdMeta),
      );
    } else if (isInserting) {
      context.missing(_stableIdMeta);
    }
    if (data.containsKey('schedule_revision')) {
      context.handle(
        _scheduleRevisionMeta,
        scheduleRevision.isAcceptableOrUnknown(
          data['schedule_revision']!,
          _scheduleRevisionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduleRevisionMeta);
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
  Set<GeneratedColumn> get $primaryKey => {stableId, scheduleRevision};
  @override
  NotificationCancellationDebt map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NotificationCancellationDebt(
      stableId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}stable_id'],
      )!,
      scheduleRevision: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}schedule_revision'],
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
  $NotificationCancellationDebtsTable createAlias(String alias) {
    return $NotificationCancellationDebtsTable(attachedDatabase, alias);
  }
}

class NotificationCancellationDebt extends DataClass
    implements Insertable<NotificationCancellationDebt> {
  final String stableId;
  final int scheduleRevision;
  final int createdAtUtc;
  final int updatedAtUtc;
  const NotificationCancellationDebt({
    required this.stableId,
    required this.scheduleRevision,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['stable_id'] = Variable<String>(stableId);
    map['schedule_revision'] = Variable<int>(scheduleRevision);
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  NotificationCancellationDebtsCompanion toCompanion(bool nullToAbsent) {
    return NotificationCancellationDebtsCompanion(
      stableId: Value(stableId),
      scheduleRevision: Value(scheduleRevision),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory NotificationCancellationDebt.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NotificationCancellationDebt(
      stableId: serializer.fromJson<String>(json['stableId']),
      scheduleRevision: serializer.fromJson<int>(json['scheduleRevision']),
      createdAtUtc: serializer.fromJson<int>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'stableId': serializer.toJson<String>(stableId),
      'scheduleRevision': serializer.toJson<int>(scheduleRevision),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  NotificationCancellationDebt copyWith({
    String? stableId,
    int? scheduleRevision,
    int? createdAtUtc,
    int? updatedAtUtc,
  }) => NotificationCancellationDebt(
    stableId: stableId ?? this.stableId,
    scheduleRevision: scheduleRevision ?? this.scheduleRevision,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  NotificationCancellationDebt copyWithCompanion(
    NotificationCancellationDebtsCompanion data,
  ) {
    return NotificationCancellationDebt(
      stableId: data.stableId.present ? data.stableId.value : this.stableId,
      scheduleRevision: data.scheduleRevision.present
          ? data.scheduleRevision.value
          : this.scheduleRevision,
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
    return (StringBuffer('NotificationCancellationDebt(')
          ..write('stableId: $stableId, ')
          ..write('scheduleRevision: $scheduleRevision, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(stableId, scheduleRevision, createdAtUtc, updatedAtUtc);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NotificationCancellationDebt &&
          other.stableId == this.stableId &&
          other.scheduleRevision == this.scheduleRevision &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class NotificationCancellationDebtsCompanion
    extends UpdateCompanion<NotificationCancellationDebt> {
  final Value<String> stableId;
  final Value<int> scheduleRevision;
  final Value<int> createdAtUtc;
  final Value<int> updatedAtUtc;
  final Value<int> rowid;
  const NotificationCancellationDebtsCompanion({
    this.stableId = const Value.absent(),
    this.scheduleRevision = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NotificationCancellationDebtsCompanion.insert({
    required String stableId,
    required int scheduleRevision,
    required int createdAtUtc,
    required int updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : stableId = Value(stableId),
       scheduleRevision = Value(scheduleRevision),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<NotificationCancellationDebt> custom({
    Expression<String>? stableId,
    Expression<int>? scheduleRevision,
    Expression<int>? createdAtUtc,
    Expression<int>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (stableId != null) 'stable_id': stableId,
      if (scheduleRevision != null) 'schedule_revision': scheduleRevision,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NotificationCancellationDebtsCompanion copyWith({
    Value<String>? stableId,
    Value<int>? scheduleRevision,
    Value<int>? createdAtUtc,
    Value<int>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return NotificationCancellationDebtsCompanion(
      stableId: stableId ?? this.stableId,
      scheduleRevision: scheduleRevision ?? this.scheduleRevision,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
      updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (stableId.present) {
      map['stable_id'] = Variable<String>(stableId.value);
    }
    if (scheduleRevision.present) {
      map['schedule_revision'] = Variable<int>(scheduleRevision.value);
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
    return (StringBuffer('NotificationCancellationDebtsCompanion(')
          ..write('stableId: $stableId, ')
          ..write('scheduleRevision: $scheduleRevision, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReminderRuntimeStateTable extends ReminderRuntimeState
    with TableInfo<$ReminderRuntimeStateTable, ReminderRuntimeStateData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReminderRuntimeStateTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _lastReconciledAtUtcMeta =
      const VerificationMeta('lastReconciledAtUtc');
  @override
  late final GeneratedColumn<int> lastReconciledAtUtc = GeneratedColumn<int>(
    'last_reconciled_at_utc',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastResultMeta = const VerificationMeta(
    'lastResult',
  );
  @override
  late final GeneratedColumn<String> lastResult = GeneratedColumn<String>(
    'last_result',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastErrorCodeMeta = const VerificationMeta(
    'lastErrorCode',
  );
  @override
  late final GeneratedColumn<String> lastErrorCode = GeneratedColumn<String>(
    'last_error_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastRecoveryEventMeta = const VerificationMeta(
    'lastRecoveryEvent',
  );
  @override
  late final GeneratedColumn<String> lastRecoveryEvent =
      GeneratedColumn<String>(
        'last_recovery_event',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _lastRecoveryAtUtcMeta = const VerificationMeta(
    'lastRecoveryAtUtc',
  );
  @override
  late final GeneratedColumn<int> lastRecoveryAtUtc = GeneratedColumn<int>(
    'last_recovery_at_utc',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scheduledCountMeta = const VerificationMeta(
    'scheduledCount',
  );
  @override
  late final GeneratedColumn<int> scheduledCount = GeneratedColumn<int>(
    'scheduled_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _capacityWaitingCountMeta =
      const VerificationMeta('capacityWaitingCount');
  @override
  late final GeneratedColumn<int> capacityWaitingCount = GeneratedColumn<int>(
    'capacity_waiting_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadVersionMeta = const VerificationMeta(
    'payloadVersion',
  );
  @override
  late final GeneratedColumn<int> payloadVersion = GeneratedColumn<int>(
    'payload_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _requestedGenerationMeta =
      const VerificationMeta('requestedGeneration');
  @override
  late final GeneratedColumn<int> requestedGeneration = GeneratedColumn<int>(
    'requested_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _completedGenerationMeta =
      const VerificationMeta('completedGeneration');
  @override
  late final GeneratedColumn<int> completedGeneration = GeneratedColumn<int>(
    'completed_generation',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    singletonId,
    lastReconciledAtUtc,
    lastResult,
    lastErrorCode,
    lastRecoveryEvent,
    lastRecoveryAtUtc,
    scheduledCount,
    retryCount,
    capacityWaitingCount,
    payloadVersion,
    requestedGeneration,
    completedGeneration,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reminder_runtime_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReminderRuntimeStateData> instance, {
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
    if (data.containsKey('last_reconciled_at_utc')) {
      context.handle(
        _lastReconciledAtUtcMeta,
        lastReconciledAtUtc.isAcceptableOrUnknown(
          data['last_reconciled_at_utc']!,
          _lastReconciledAtUtcMeta,
        ),
      );
    }
    if (data.containsKey('last_result')) {
      context.handle(
        _lastResultMeta,
        lastResult.isAcceptableOrUnknown(data['last_result']!, _lastResultMeta),
      );
    } else if (isInserting) {
      context.missing(_lastResultMeta);
    }
    if (data.containsKey('last_error_code')) {
      context.handle(
        _lastErrorCodeMeta,
        lastErrorCode.isAcceptableOrUnknown(
          data['last_error_code']!,
          _lastErrorCodeMeta,
        ),
      );
    }
    if (data.containsKey('last_recovery_event')) {
      context.handle(
        _lastRecoveryEventMeta,
        lastRecoveryEvent.isAcceptableOrUnknown(
          data['last_recovery_event']!,
          _lastRecoveryEventMeta,
        ),
      );
    }
    if (data.containsKey('last_recovery_at_utc')) {
      context.handle(
        _lastRecoveryAtUtcMeta,
        lastRecoveryAtUtc.isAcceptableOrUnknown(
          data['last_recovery_at_utc']!,
          _lastRecoveryAtUtcMeta,
        ),
      );
    }
    if (data.containsKey('scheduled_count')) {
      context.handle(
        _scheduledCountMeta,
        scheduledCount.isAcceptableOrUnknown(
          data['scheduled_count']!,
          _scheduledCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scheduledCountMeta);
    }
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
      );
    } else if (isInserting) {
      context.missing(_retryCountMeta);
    }
    if (data.containsKey('capacity_waiting_count')) {
      context.handle(
        _capacityWaitingCountMeta,
        capacityWaitingCount.isAcceptableOrUnknown(
          data['capacity_waiting_count']!,
          _capacityWaitingCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_capacityWaitingCountMeta);
    }
    if (data.containsKey('payload_version')) {
      context.handle(
        _payloadVersionMeta,
        payloadVersion.isAcceptableOrUnknown(
          data['payload_version']!,
          _payloadVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadVersionMeta);
    }
    if (data.containsKey('requested_generation')) {
      context.handle(
        _requestedGenerationMeta,
        requestedGeneration.isAcceptableOrUnknown(
          data['requested_generation']!,
          _requestedGenerationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_requestedGenerationMeta);
    }
    if (data.containsKey('completed_generation')) {
      context.handle(
        _completedGenerationMeta,
        completedGeneration.isAcceptableOrUnknown(
          data['completed_generation']!,
          _completedGenerationMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_completedGenerationMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {singletonId};
  @override
  ReminderRuntimeStateData map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReminderRuntimeStateData(
      singletonId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}singleton_id'],
      )!,
      lastReconciledAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_reconciled_at_utc'],
      ),
      lastResult: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_result'],
      )!,
      lastErrorCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error_code'],
      ),
      lastRecoveryEvent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_recovery_event'],
      ),
      lastRecoveryAtUtc: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_recovery_at_utc'],
      ),
      scheduledCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scheduled_count'],
      )!,
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
      capacityWaitingCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}capacity_waiting_count'],
      )!,
      payloadVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}payload_version'],
      )!,
      requestedGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}requested_generation'],
      )!,
      completedGeneration: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}completed_generation'],
      )!,
    );
  }

  @override
  $ReminderRuntimeStateTable createAlias(String alias) {
    return $ReminderRuntimeStateTable(attachedDatabase, alias);
  }
}

class ReminderRuntimeStateData extends DataClass
    implements Insertable<ReminderRuntimeStateData> {
  final int singletonId;
  final int? lastReconciledAtUtc;
  final String lastResult;
  final String? lastErrorCode;
  final String? lastRecoveryEvent;
  final int? lastRecoveryAtUtc;
  final int scheduledCount;
  final int retryCount;
  final int capacityWaitingCount;
  final int payloadVersion;
  final int requestedGeneration;
  final int completedGeneration;
  const ReminderRuntimeStateData({
    required this.singletonId,
    this.lastReconciledAtUtc,
    required this.lastResult,
    this.lastErrorCode,
    this.lastRecoveryEvent,
    this.lastRecoveryAtUtc,
    required this.scheduledCount,
    required this.retryCount,
    required this.capacityWaitingCount,
    required this.payloadVersion,
    required this.requestedGeneration,
    required this.completedGeneration,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['singleton_id'] = Variable<int>(singletonId);
    if (!nullToAbsent || lastReconciledAtUtc != null) {
      map['last_reconciled_at_utc'] = Variable<int>(lastReconciledAtUtc);
    }
    map['last_result'] = Variable<String>(lastResult);
    if (!nullToAbsent || lastErrorCode != null) {
      map['last_error_code'] = Variable<String>(lastErrorCode);
    }
    if (!nullToAbsent || lastRecoveryEvent != null) {
      map['last_recovery_event'] = Variable<String>(lastRecoveryEvent);
    }
    if (!nullToAbsent || lastRecoveryAtUtc != null) {
      map['last_recovery_at_utc'] = Variable<int>(lastRecoveryAtUtc);
    }
    map['scheduled_count'] = Variable<int>(scheduledCount);
    map['retry_count'] = Variable<int>(retryCount);
    map['capacity_waiting_count'] = Variable<int>(capacityWaitingCount);
    map['payload_version'] = Variable<int>(payloadVersion);
    map['requested_generation'] = Variable<int>(requestedGeneration);
    map['completed_generation'] = Variable<int>(completedGeneration);
    return map;
  }

  ReminderRuntimeStateCompanion toCompanion(bool nullToAbsent) {
    return ReminderRuntimeStateCompanion(
      singletonId: Value(singletonId),
      lastReconciledAtUtc: lastReconciledAtUtc == null && nullToAbsent
          ? const Value.absent()
          : Value(lastReconciledAtUtc),
      lastResult: Value(lastResult),
      lastErrorCode: lastErrorCode == null && nullToAbsent
          ? const Value.absent()
          : Value(lastErrorCode),
      lastRecoveryEvent: lastRecoveryEvent == null && nullToAbsent
          ? const Value.absent()
          : Value(lastRecoveryEvent),
      lastRecoveryAtUtc: lastRecoveryAtUtc == null && nullToAbsent
          ? const Value.absent()
          : Value(lastRecoveryAtUtc),
      scheduledCount: Value(scheduledCount),
      retryCount: Value(retryCount),
      capacityWaitingCount: Value(capacityWaitingCount),
      payloadVersion: Value(payloadVersion),
      requestedGeneration: Value(requestedGeneration),
      completedGeneration: Value(completedGeneration),
    );
  }

  factory ReminderRuntimeStateData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReminderRuntimeStateData(
      singletonId: serializer.fromJson<int>(json['singletonId']),
      lastReconciledAtUtc: serializer.fromJson<int?>(
        json['lastReconciledAtUtc'],
      ),
      lastResult: serializer.fromJson<String>(json['lastResult']),
      lastErrorCode: serializer.fromJson<String?>(json['lastErrorCode']),
      lastRecoveryEvent: serializer.fromJson<String?>(
        json['lastRecoveryEvent'],
      ),
      lastRecoveryAtUtc: serializer.fromJson<int?>(json['lastRecoveryAtUtc']),
      scheduledCount: serializer.fromJson<int>(json['scheduledCount']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      capacityWaitingCount: serializer.fromJson<int>(
        json['capacityWaitingCount'],
      ),
      payloadVersion: serializer.fromJson<int>(json['payloadVersion']),
      requestedGeneration: serializer.fromJson<int>(
        json['requestedGeneration'],
      ),
      completedGeneration: serializer.fromJson<int>(
        json['completedGeneration'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'singletonId': serializer.toJson<int>(singletonId),
      'lastReconciledAtUtc': serializer.toJson<int?>(lastReconciledAtUtc),
      'lastResult': serializer.toJson<String>(lastResult),
      'lastErrorCode': serializer.toJson<String?>(lastErrorCode),
      'lastRecoveryEvent': serializer.toJson<String?>(lastRecoveryEvent),
      'lastRecoveryAtUtc': serializer.toJson<int?>(lastRecoveryAtUtc),
      'scheduledCount': serializer.toJson<int>(scheduledCount),
      'retryCount': serializer.toJson<int>(retryCount),
      'capacityWaitingCount': serializer.toJson<int>(capacityWaitingCount),
      'payloadVersion': serializer.toJson<int>(payloadVersion),
      'requestedGeneration': serializer.toJson<int>(requestedGeneration),
      'completedGeneration': serializer.toJson<int>(completedGeneration),
    };
  }

  ReminderRuntimeStateData copyWith({
    int? singletonId,
    Value<int?> lastReconciledAtUtc = const Value.absent(),
    String? lastResult,
    Value<String?> lastErrorCode = const Value.absent(),
    Value<String?> lastRecoveryEvent = const Value.absent(),
    Value<int?> lastRecoveryAtUtc = const Value.absent(),
    int? scheduledCount,
    int? retryCount,
    int? capacityWaitingCount,
    int? payloadVersion,
    int? requestedGeneration,
    int? completedGeneration,
  }) => ReminderRuntimeStateData(
    singletonId: singletonId ?? this.singletonId,
    lastReconciledAtUtc: lastReconciledAtUtc.present
        ? lastReconciledAtUtc.value
        : this.lastReconciledAtUtc,
    lastResult: lastResult ?? this.lastResult,
    lastErrorCode: lastErrorCode.present
        ? lastErrorCode.value
        : this.lastErrorCode,
    lastRecoveryEvent: lastRecoveryEvent.present
        ? lastRecoveryEvent.value
        : this.lastRecoveryEvent,
    lastRecoveryAtUtc: lastRecoveryAtUtc.present
        ? lastRecoveryAtUtc.value
        : this.lastRecoveryAtUtc,
    scheduledCount: scheduledCount ?? this.scheduledCount,
    retryCount: retryCount ?? this.retryCount,
    capacityWaitingCount: capacityWaitingCount ?? this.capacityWaitingCount,
    payloadVersion: payloadVersion ?? this.payloadVersion,
    requestedGeneration: requestedGeneration ?? this.requestedGeneration,
    completedGeneration: completedGeneration ?? this.completedGeneration,
  );
  ReminderRuntimeStateData copyWithCompanion(
    ReminderRuntimeStateCompanion data,
  ) {
    return ReminderRuntimeStateData(
      singletonId: data.singletonId.present
          ? data.singletonId.value
          : this.singletonId,
      lastReconciledAtUtc: data.lastReconciledAtUtc.present
          ? data.lastReconciledAtUtc.value
          : this.lastReconciledAtUtc,
      lastResult: data.lastResult.present
          ? data.lastResult.value
          : this.lastResult,
      lastErrorCode: data.lastErrorCode.present
          ? data.lastErrorCode.value
          : this.lastErrorCode,
      lastRecoveryEvent: data.lastRecoveryEvent.present
          ? data.lastRecoveryEvent.value
          : this.lastRecoveryEvent,
      lastRecoveryAtUtc: data.lastRecoveryAtUtc.present
          ? data.lastRecoveryAtUtc.value
          : this.lastRecoveryAtUtc,
      scheduledCount: data.scheduledCount.present
          ? data.scheduledCount.value
          : this.scheduledCount,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
      capacityWaitingCount: data.capacityWaitingCount.present
          ? data.capacityWaitingCount.value
          : this.capacityWaitingCount,
      payloadVersion: data.payloadVersion.present
          ? data.payloadVersion.value
          : this.payloadVersion,
      requestedGeneration: data.requestedGeneration.present
          ? data.requestedGeneration.value
          : this.requestedGeneration,
      completedGeneration: data.completedGeneration.present
          ? data.completedGeneration.value
          : this.completedGeneration,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReminderRuntimeStateData(')
          ..write('singletonId: $singletonId, ')
          ..write('lastReconciledAtUtc: $lastReconciledAtUtc, ')
          ..write('lastResult: $lastResult, ')
          ..write('lastErrorCode: $lastErrorCode, ')
          ..write('lastRecoveryEvent: $lastRecoveryEvent, ')
          ..write('lastRecoveryAtUtc: $lastRecoveryAtUtc, ')
          ..write('scheduledCount: $scheduledCount, ')
          ..write('retryCount: $retryCount, ')
          ..write('capacityWaitingCount: $capacityWaitingCount, ')
          ..write('payloadVersion: $payloadVersion, ')
          ..write('requestedGeneration: $requestedGeneration, ')
          ..write('completedGeneration: $completedGeneration')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    singletonId,
    lastReconciledAtUtc,
    lastResult,
    lastErrorCode,
    lastRecoveryEvent,
    lastRecoveryAtUtc,
    scheduledCount,
    retryCount,
    capacityWaitingCount,
    payloadVersion,
    requestedGeneration,
    completedGeneration,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReminderRuntimeStateData &&
          other.singletonId == this.singletonId &&
          other.lastReconciledAtUtc == this.lastReconciledAtUtc &&
          other.lastResult == this.lastResult &&
          other.lastErrorCode == this.lastErrorCode &&
          other.lastRecoveryEvent == this.lastRecoveryEvent &&
          other.lastRecoveryAtUtc == this.lastRecoveryAtUtc &&
          other.scheduledCount == this.scheduledCount &&
          other.retryCount == this.retryCount &&
          other.capacityWaitingCount == this.capacityWaitingCount &&
          other.payloadVersion == this.payloadVersion &&
          other.requestedGeneration == this.requestedGeneration &&
          other.completedGeneration == this.completedGeneration);
}

class ReminderRuntimeStateCompanion
    extends UpdateCompanion<ReminderRuntimeStateData> {
  final Value<int> singletonId;
  final Value<int?> lastReconciledAtUtc;
  final Value<String> lastResult;
  final Value<String?> lastErrorCode;
  final Value<String?> lastRecoveryEvent;
  final Value<int?> lastRecoveryAtUtc;
  final Value<int> scheduledCount;
  final Value<int> retryCount;
  final Value<int> capacityWaitingCount;
  final Value<int> payloadVersion;
  final Value<int> requestedGeneration;
  final Value<int> completedGeneration;
  const ReminderRuntimeStateCompanion({
    this.singletonId = const Value.absent(),
    this.lastReconciledAtUtc = const Value.absent(),
    this.lastResult = const Value.absent(),
    this.lastErrorCode = const Value.absent(),
    this.lastRecoveryEvent = const Value.absent(),
    this.lastRecoveryAtUtc = const Value.absent(),
    this.scheduledCount = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.capacityWaitingCount = const Value.absent(),
    this.payloadVersion = const Value.absent(),
    this.requestedGeneration = const Value.absent(),
    this.completedGeneration = const Value.absent(),
  });
  ReminderRuntimeStateCompanion.insert({
    this.singletonId = const Value.absent(),
    this.lastReconciledAtUtc = const Value.absent(),
    required String lastResult,
    this.lastErrorCode = const Value.absent(),
    this.lastRecoveryEvent = const Value.absent(),
    this.lastRecoveryAtUtc = const Value.absent(),
    required int scheduledCount,
    required int retryCount,
    required int capacityWaitingCount,
    required int payloadVersion,
    required int requestedGeneration,
    required int completedGeneration,
  }) : lastResult = Value(lastResult),
       scheduledCount = Value(scheduledCount),
       retryCount = Value(retryCount),
       capacityWaitingCount = Value(capacityWaitingCount),
       payloadVersion = Value(payloadVersion),
       requestedGeneration = Value(requestedGeneration),
       completedGeneration = Value(completedGeneration);
  static Insertable<ReminderRuntimeStateData> custom({
    Expression<int>? singletonId,
    Expression<int>? lastReconciledAtUtc,
    Expression<String>? lastResult,
    Expression<String>? lastErrorCode,
    Expression<String>? lastRecoveryEvent,
    Expression<int>? lastRecoveryAtUtc,
    Expression<int>? scheduledCount,
    Expression<int>? retryCount,
    Expression<int>? capacityWaitingCount,
    Expression<int>? payloadVersion,
    Expression<int>? requestedGeneration,
    Expression<int>? completedGeneration,
  }) {
    return RawValuesInsertable({
      if (singletonId != null) 'singleton_id': singletonId,
      if (lastReconciledAtUtc != null)
        'last_reconciled_at_utc': lastReconciledAtUtc,
      if (lastResult != null) 'last_result': lastResult,
      if (lastErrorCode != null) 'last_error_code': lastErrorCode,
      if (lastRecoveryEvent != null) 'last_recovery_event': lastRecoveryEvent,
      if (lastRecoveryAtUtc != null) 'last_recovery_at_utc': lastRecoveryAtUtc,
      if (scheduledCount != null) 'scheduled_count': scheduledCount,
      if (retryCount != null) 'retry_count': retryCount,
      if (capacityWaitingCount != null)
        'capacity_waiting_count': capacityWaitingCount,
      if (payloadVersion != null) 'payload_version': payloadVersion,
      if (requestedGeneration != null)
        'requested_generation': requestedGeneration,
      if (completedGeneration != null)
        'completed_generation': completedGeneration,
    });
  }

  ReminderRuntimeStateCompanion copyWith({
    Value<int>? singletonId,
    Value<int?>? lastReconciledAtUtc,
    Value<String>? lastResult,
    Value<String?>? lastErrorCode,
    Value<String?>? lastRecoveryEvent,
    Value<int?>? lastRecoveryAtUtc,
    Value<int>? scheduledCount,
    Value<int>? retryCount,
    Value<int>? capacityWaitingCount,
    Value<int>? payloadVersion,
    Value<int>? requestedGeneration,
    Value<int>? completedGeneration,
  }) {
    return ReminderRuntimeStateCompanion(
      singletonId: singletonId ?? this.singletonId,
      lastReconciledAtUtc: lastReconciledAtUtc ?? this.lastReconciledAtUtc,
      lastResult: lastResult ?? this.lastResult,
      lastErrorCode: lastErrorCode ?? this.lastErrorCode,
      lastRecoveryEvent: lastRecoveryEvent ?? this.lastRecoveryEvent,
      lastRecoveryAtUtc: lastRecoveryAtUtc ?? this.lastRecoveryAtUtc,
      scheduledCount: scheduledCount ?? this.scheduledCount,
      retryCount: retryCount ?? this.retryCount,
      capacityWaitingCount: capacityWaitingCount ?? this.capacityWaitingCount,
      payloadVersion: payloadVersion ?? this.payloadVersion,
      requestedGeneration: requestedGeneration ?? this.requestedGeneration,
      completedGeneration: completedGeneration ?? this.completedGeneration,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (singletonId.present) {
      map['singleton_id'] = Variable<int>(singletonId.value);
    }
    if (lastReconciledAtUtc.present) {
      map['last_reconciled_at_utc'] = Variable<int>(lastReconciledAtUtc.value);
    }
    if (lastResult.present) {
      map['last_result'] = Variable<String>(lastResult.value);
    }
    if (lastErrorCode.present) {
      map['last_error_code'] = Variable<String>(lastErrorCode.value);
    }
    if (lastRecoveryEvent.present) {
      map['last_recovery_event'] = Variable<String>(lastRecoveryEvent.value);
    }
    if (lastRecoveryAtUtc.present) {
      map['last_recovery_at_utc'] = Variable<int>(lastRecoveryAtUtc.value);
    }
    if (scheduledCount.present) {
      map['scheduled_count'] = Variable<int>(scheduledCount.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (capacityWaitingCount.present) {
      map['capacity_waiting_count'] = Variable<int>(capacityWaitingCount.value);
    }
    if (payloadVersion.present) {
      map['payload_version'] = Variable<int>(payloadVersion.value);
    }
    if (requestedGeneration.present) {
      map['requested_generation'] = Variable<int>(requestedGeneration.value);
    }
    if (completedGeneration.present) {
      map['completed_generation'] = Variable<int>(completedGeneration.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReminderRuntimeStateCompanion(')
          ..write('singletonId: $singletonId, ')
          ..write('lastReconciledAtUtc: $lastReconciledAtUtc, ')
          ..write('lastResult: $lastResult, ')
          ..write('lastErrorCode: $lastErrorCode, ')
          ..write('lastRecoveryEvent: $lastRecoveryEvent, ')
          ..write('lastRecoveryAtUtc: $lastRecoveryAtUtc, ')
          ..write('scheduledCount: $scheduledCount, ')
          ..write('retryCount: $retryCount, ')
          ..write('capacityWaitingCount: $capacityWaitingCount, ')
          ..write('payloadVersion: $payloadVersion, ')
          ..write('requestedGeneration: $requestedGeneration, ')
          ..write('completedGeneration: $completedGeneration')
          ..write(')'))
        .toString();
  }
}

class $AnniversariesTable extends Anniversaries
    with TableInfo<$AnniversariesTable, Anniversary> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AnniversariesTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _calendarTypeMeta = const VerificationMeta(
    'calendarType',
  );
  @override
  late final GeneratedColumn<String> calendarType = GeneratedColumn<String>(
    'calendar_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _monthMeta = const VerificationMeta('month');
  @override
  late final GeneratedColumn<int> month = GeneratedColumn<int>(
    'month',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isLeapMonthMeta = const VerificationMeta(
    'isLeapMonth',
  );
  @override
  late final GeneratedColumn<int> isLeapMonth = GeneratedColumn<int>(
    'is_leap_month',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _repeatYearlyMeta = const VerificationMeta(
    'repeatYearly',
  );
  @override
  late final GeneratedColumn<int> repeatYearly = GeneratedColumn<int>(
    'repeat_yearly',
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
    calendarType,
    year,
    month,
    day,
    isLeapMonth,
    repeatYearly,
    colorToken,
    sortOrder,
    status,
    createdAtUtc,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'anniversaries';
  @override
  VerificationContext validateIntegrity(
    Insertable<Anniversary> instance, {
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
    if (data.containsKey('calendar_type')) {
      context.handle(
        _calendarTypeMeta,
        calendarType.isAcceptableOrUnknown(
          data['calendar_type']!,
          _calendarTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_calendarTypeMeta);
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('month')) {
      context.handle(
        _monthMeta,
        month.isAcceptableOrUnknown(data['month']!, _monthMeta),
      );
    } else if (isInserting) {
      context.missing(_monthMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('is_leap_month')) {
      context.handle(
        _isLeapMonthMeta,
        isLeapMonth.isAcceptableOrUnknown(
          data['is_leap_month']!,
          _isLeapMonthMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_isLeapMonthMeta);
    }
    if (data.containsKey('repeat_yearly')) {
      context.handle(
        _repeatYearlyMeta,
        repeatYearly.isAcceptableOrUnknown(
          data['repeat_yearly']!,
          _repeatYearlyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_repeatYearlyMeta);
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
  Anniversary map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Anniversary(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      calendarType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}calendar_type'],
      )!,
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      month: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}month'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day'],
      )!,
      isLeapMonth: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}is_leap_month'],
      )!,
      repeatYearly: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}repeat_yearly'],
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
  $AnniversariesTable createAlias(String alias) {
    return $AnniversariesTable(attachedDatabase, alias);
  }
}

class Anniversary extends DataClass implements Insertable<Anniversary> {
  final String id;
  final String name;
  final String calendarType;
  final int? year;
  final int month;
  final int day;
  final int isLeapMonth;
  final int repeatYearly;
  final String colorToken;
  final int sortOrder;
  final String status;
  final int createdAtUtc;
  final int updatedAtUtc;
  const Anniversary({
    required this.id,
    required this.name,
    required this.calendarType,
    this.year,
    required this.month,
    required this.day,
    required this.isLeapMonth,
    required this.repeatYearly,
    required this.colorToken,
    required this.sortOrder,
    required this.status,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['calendar_type'] = Variable<String>(calendarType);
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    map['month'] = Variable<int>(month);
    map['day'] = Variable<int>(day);
    map['is_leap_month'] = Variable<int>(isLeapMonth);
    map['repeat_yearly'] = Variable<int>(repeatYearly);
    map['color_token'] = Variable<String>(colorToken);
    map['sort_order'] = Variable<int>(sortOrder);
    map['status'] = Variable<String>(status);
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  AnniversariesCompanion toCompanion(bool nullToAbsent) {
    return AnniversariesCompanion(
      id: Value(id),
      name: Value(name),
      calendarType: Value(calendarType),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      month: Value(month),
      day: Value(day),
      isLeapMonth: Value(isLeapMonth),
      repeatYearly: Value(repeatYearly),
      colorToken: Value(colorToken),
      sortOrder: Value(sortOrder),
      status: Value(status),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory Anniversary.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Anniversary(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      calendarType: serializer.fromJson<String>(json['calendarType']),
      year: serializer.fromJson<int?>(json['year']),
      month: serializer.fromJson<int>(json['month']),
      day: serializer.fromJson<int>(json['day']),
      isLeapMonth: serializer.fromJson<int>(json['isLeapMonth']),
      repeatYearly: serializer.fromJson<int>(json['repeatYearly']),
      colorToken: serializer.fromJson<String>(json['colorToken']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      status: serializer.fromJson<String>(json['status']),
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
      'calendarType': serializer.toJson<String>(calendarType),
      'year': serializer.toJson<int?>(year),
      'month': serializer.toJson<int>(month),
      'day': serializer.toJson<int>(day),
      'isLeapMonth': serializer.toJson<int>(isLeapMonth),
      'repeatYearly': serializer.toJson<int>(repeatYearly),
      'colorToken': serializer.toJson<String>(colorToken),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'status': serializer.toJson<String>(status),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  Anniversary copyWith({
    String? id,
    String? name,
    String? calendarType,
    Value<int?> year = const Value.absent(),
    int? month,
    int? day,
    int? isLeapMonth,
    int? repeatYearly,
    String? colorToken,
    int? sortOrder,
    String? status,
    int? createdAtUtc,
    int? updatedAtUtc,
  }) => Anniversary(
    id: id ?? this.id,
    name: name ?? this.name,
    calendarType: calendarType ?? this.calendarType,
    year: year.present ? year.value : this.year,
    month: month ?? this.month,
    day: day ?? this.day,
    isLeapMonth: isLeapMonth ?? this.isLeapMonth,
    repeatYearly: repeatYearly ?? this.repeatYearly,
    colorToken: colorToken ?? this.colorToken,
    sortOrder: sortOrder ?? this.sortOrder,
    status: status ?? this.status,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  Anniversary copyWithCompanion(AnniversariesCompanion data) {
    return Anniversary(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      calendarType: data.calendarType.present
          ? data.calendarType.value
          : this.calendarType,
      year: data.year.present ? data.year.value : this.year,
      month: data.month.present ? data.month.value : this.month,
      day: data.day.present ? data.day.value : this.day,
      isLeapMonth: data.isLeapMonth.present
          ? data.isLeapMonth.value
          : this.isLeapMonth,
      repeatYearly: data.repeatYearly.present
          ? data.repeatYearly.value
          : this.repeatYearly,
      colorToken: data.colorToken.present
          ? data.colorToken.value
          : this.colorToken,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      status: data.status.present ? data.status.value : this.status,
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
    return (StringBuffer('Anniversary(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('calendarType: $calendarType, ')
          ..write('year: $year, ')
          ..write('month: $month, ')
          ..write('day: $day, ')
          ..write('isLeapMonth: $isLeapMonth, ')
          ..write('repeatYearly: $repeatYearly, ')
          ..write('colorToken: $colorToken, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('status: $status, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    calendarType,
    year,
    month,
    day,
    isLeapMonth,
    repeatYearly,
    colorToken,
    sortOrder,
    status,
    createdAtUtc,
    updatedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Anniversary &&
          other.id == this.id &&
          other.name == this.name &&
          other.calendarType == this.calendarType &&
          other.year == this.year &&
          other.month == this.month &&
          other.day == this.day &&
          other.isLeapMonth == this.isLeapMonth &&
          other.repeatYearly == this.repeatYearly &&
          other.colorToken == this.colorToken &&
          other.sortOrder == this.sortOrder &&
          other.status == this.status &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class AnniversariesCompanion extends UpdateCompanion<Anniversary> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> calendarType;
  final Value<int?> year;
  final Value<int> month;
  final Value<int> day;
  final Value<int> isLeapMonth;
  final Value<int> repeatYearly;
  final Value<String> colorToken;
  final Value<int> sortOrder;
  final Value<String> status;
  final Value<int> createdAtUtc;
  final Value<int> updatedAtUtc;
  final Value<int> rowid;
  const AnniversariesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.calendarType = const Value.absent(),
    this.year = const Value.absent(),
    this.month = const Value.absent(),
    this.day = const Value.absent(),
    this.isLeapMonth = const Value.absent(),
    this.repeatYearly = const Value.absent(),
    this.colorToken = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.status = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AnniversariesCompanion.insert({
    required String id,
    required String name,
    required String calendarType,
    this.year = const Value.absent(),
    required int month,
    required int day,
    required int isLeapMonth,
    required int repeatYearly,
    required String colorToken,
    required int sortOrder,
    required String status,
    required int createdAtUtc,
    required int updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       calendarType = Value(calendarType),
       month = Value(month),
       day = Value(day),
       isLeapMonth = Value(isLeapMonth),
       repeatYearly = Value(repeatYearly),
       colorToken = Value(colorToken),
       sortOrder = Value(sortOrder),
       status = Value(status),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<Anniversary> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? calendarType,
    Expression<int>? year,
    Expression<int>? month,
    Expression<int>? day,
    Expression<int>? isLeapMonth,
    Expression<int>? repeatYearly,
    Expression<String>? colorToken,
    Expression<int>? sortOrder,
    Expression<String>? status,
    Expression<int>? createdAtUtc,
    Expression<int>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (calendarType != null) 'calendar_type': calendarType,
      if (year != null) 'year': year,
      if (month != null) 'month': month,
      if (day != null) 'day': day,
      if (isLeapMonth != null) 'is_leap_month': isLeapMonth,
      if (repeatYearly != null) 'repeat_yearly': repeatYearly,
      if (colorToken != null) 'color_token': colorToken,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (status != null) 'status': status,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AnniversariesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? calendarType,
    Value<int?>? year,
    Value<int>? month,
    Value<int>? day,
    Value<int>? isLeapMonth,
    Value<int>? repeatYearly,
    Value<String>? colorToken,
    Value<int>? sortOrder,
    Value<String>? status,
    Value<int>? createdAtUtc,
    Value<int>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return AnniversariesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      calendarType: calendarType ?? this.calendarType,
      year: year ?? this.year,
      month: month ?? this.month,
      day: day ?? this.day,
      isLeapMonth: isLeapMonth ?? this.isLeapMonth,
      repeatYearly: repeatYearly ?? this.repeatYearly,
      colorToken: colorToken ?? this.colorToken,
      sortOrder: sortOrder ?? this.sortOrder,
      status: status ?? this.status,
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
    if (calendarType.present) {
      map['calendar_type'] = Variable<String>(calendarType.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (month.present) {
      map['month'] = Variable<int>(month.value);
    }
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (isLeapMonth.present) {
      map['is_leap_month'] = Variable<int>(isLeapMonth.value);
    }
    if (repeatYearly.present) {
      map['repeat_yearly'] = Variable<int>(repeatYearly.value);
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
    return (StringBuffer('AnniversariesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('calendarType: $calendarType, ')
          ..write('year: $year, ')
          ..write('month: $month, ')
          ..write('day: $day, ')
          ..write('isLeapMonth: $isLeapMonth, ')
          ..write('repeatYearly: $repeatYearly, ')
          ..write('colorToken: $colorToken, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('status: $status, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AnniversaryRemindersTable extends AnniversaryReminders
    with TableInfo<$AnniversaryRemindersTable, AnniversaryReminder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AnniversaryRemindersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _anniversaryIdMeta = const VerificationMeta(
    'anniversaryId',
  );
  @override
  late final GeneratedColumn<String> anniversaryId = GeneratedColumn<String>(
    'anniversary_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES anniversaries (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _daysBeforeMeta = const VerificationMeta(
    'daysBefore',
  );
  @override
  late final GeneratedColumn<int> daysBefore = GeneratedColumn<int>(
    'days_before',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _minuteOfDayMeta = const VerificationMeta(
    'minuteOfDay',
  );
  @override
  late final GeneratedColumn<int> minuteOfDay = GeneratedColumn<int>(
    'minute_of_day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<int> enabled = GeneratedColumn<int>(
    'enabled',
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    anniversaryId,
    daysBefore,
    minuteOfDay,
    enabled,
    createdAtUtc,
    updatedAtUtc,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'anniversary_reminders';
  @override
  VerificationContext validateIntegrity(
    Insertable<AnniversaryReminder> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('anniversary_id')) {
      context.handle(
        _anniversaryIdMeta,
        anniversaryId.isAcceptableOrUnknown(
          data['anniversary_id']!,
          _anniversaryIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_anniversaryIdMeta);
    }
    if (data.containsKey('days_before')) {
      context.handle(
        _daysBeforeMeta,
        daysBefore.isAcceptableOrUnknown(data['days_before']!, _daysBeforeMeta),
      );
    } else if (isInserting) {
      context.missing(_daysBeforeMeta);
    }
    if (data.containsKey('minute_of_day')) {
      context.handle(
        _minuteOfDayMeta,
        minuteOfDay.isAcceptableOrUnknown(
          data['minute_of_day']!,
          _minuteOfDayMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_minuteOfDayMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    } else if (isInserting) {
      context.missing(_enabledMeta);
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
  AnniversaryReminder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AnniversaryReminder(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      anniversaryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}anniversary_id'],
      )!,
      daysBefore: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}days_before'],
      )!,
      minuteOfDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}minute_of_day'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}enabled'],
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
  $AnniversaryRemindersTable createAlias(String alias) {
    return $AnniversaryRemindersTable(attachedDatabase, alias);
  }
}

class AnniversaryReminder extends DataClass
    implements Insertable<AnniversaryReminder> {
  final String id;
  final String anniversaryId;
  final int daysBefore;
  final int minuteOfDay;
  final int enabled;
  final int createdAtUtc;
  final int updatedAtUtc;
  const AnniversaryReminder({
    required this.id,
    required this.anniversaryId,
    required this.daysBefore,
    required this.minuteOfDay,
    required this.enabled,
    required this.createdAtUtc,
    required this.updatedAtUtc,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['anniversary_id'] = Variable<String>(anniversaryId);
    map['days_before'] = Variable<int>(daysBefore);
    map['minute_of_day'] = Variable<int>(minuteOfDay);
    map['enabled'] = Variable<int>(enabled);
    map['created_at_utc'] = Variable<int>(createdAtUtc);
    map['updated_at_utc'] = Variable<int>(updatedAtUtc);
    return map;
  }

  AnniversaryRemindersCompanion toCompanion(bool nullToAbsent) {
    return AnniversaryRemindersCompanion(
      id: Value(id),
      anniversaryId: Value(anniversaryId),
      daysBefore: Value(daysBefore),
      minuteOfDay: Value(minuteOfDay),
      enabled: Value(enabled),
      createdAtUtc: Value(createdAtUtc),
      updatedAtUtc: Value(updatedAtUtc),
    );
  }

  factory AnniversaryReminder.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AnniversaryReminder(
      id: serializer.fromJson<String>(json['id']),
      anniversaryId: serializer.fromJson<String>(json['anniversaryId']),
      daysBefore: serializer.fromJson<int>(json['daysBefore']),
      minuteOfDay: serializer.fromJson<int>(json['minuteOfDay']),
      enabled: serializer.fromJson<int>(json['enabled']),
      createdAtUtc: serializer.fromJson<int>(json['createdAtUtc']),
      updatedAtUtc: serializer.fromJson<int>(json['updatedAtUtc']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'anniversaryId': serializer.toJson<String>(anniversaryId),
      'daysBefore': serializer.toJson<int>(daysBefore),
      'minuteOfDay': serializer.toJson<int>(minuteOfDay),
      'enabled': serializer.toJson<int>(enabled),
      'createdAtUtc': serializer.toJson<int>(createdAtUtc),
      'updatedAtUtc': serializer.toJson<int>(updatedAtUtc),
    };
  }

  AnniversaryReminder copyWith({
    String? id,
    String? anniversaryId,
    int? daysBefore,
    int? minuteOfDay,
    int? enabled,
    int? createdAtUtc,
    int? updatedAtUtc,
  }) => AnniversaryReminder(
    id: id ?? this.id,
    anniversaryId: anniversaryId ?? this.anniversaryId,
    daysBefore: daysBefore ?? this.daysBefore,
    minuteOfDay: minuteOfDay ?? this.minuteOfDay,
    enabled: enabled ?? this.enabled,
    createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    updatedAtUtc: updatedAtUtc ?? this.updatedAtUtc,
  );
  AnniversaryReminder copyWithCompanion(AnniversaryRemindersCompanion data) {
    return AnniversaryReminder(
      id: data.id.present ? data.id.value : this.id,
      anniversaryId: data.anniversaryId.present
          ? data.anniversaryId.value
          : this.anniversaryId,
      daysBefore: data.daysBefore.present
          ? data.daysBefore.value
          : this.daysBefore,
      minuteOfDay: data.minuteOfDay.present
          ? data.minuteOfDay.value
          : this.minuteOfDay,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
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
    return (StringBuffer('AnniversaryReminder(')
          ..write('id: $id, ')
          ..write('anniversaryId: $anniversaryId, ')
          ..write('daysBefore: $daysBefore, ')
          ..write('minuteOfDay: $minuteOfDay, ')
          ..write('enabled: $enabled, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    anniversaryId,
    daysBefore,
    minuteOfDay,
    enabled,
    createdAtUtc,
    updatedAtUtc,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AnniversaryReminder &&
          other.id == this.id &&
          other.anniversaryId == this.anniversaryId &&
          other.daysBefore == this.daysBefore &&
          other.minuteOfDay == this.minuteOfDay &&
          other.enabled == this.enabled &&
          other.createdAtUtc == this.createdAtUtc &&
          other.updatedAtUtc == this.updatedAtUtc);
}

class AnniversaryRemindersCompanion
    extends UpdateCompanion<AnniversaryReminder> {
  final Value<String> id;
  final Value<String> anniversaryId;
  final Value<int> daysBefore;
  final Value<int> minuteOfDay;
  final Value<int> enabled;
  final Value<int> createdAtUtc;
  final Value<int> updatedAtUtc;
  final Value<int> rowid;
  const AnniversaryRemindersCompanion({
    this.id = const Value.absent(),
    this.anniversaryId = const Value.absent(),
    this.daysBefore = const Value.absent(),
    this.minuteOfDay = const Value.absent(),
    this.enabled = const Value.absent(),
    this.createdAtUtc = const Value.absent(),
    this.updatedAtUtc = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AnniversaryRemindersCompanion.insert({
    required String id,
    required String anniversaryId,
    required int daysBefore,
    required int minuteOfDay,
    required int enabled,
    required int createdAtUtc,
    required int updatedAtUtc,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       anniversaryId = Value(anniversaryId),
       daysBefore = Value(daysBefore),
       minuteOfDay = Value(minuteOfDay),
       enabled = Value(enabled),
       createdAtUtc = Value(createdAtUtc),
       updatedAtUtc = Value(updatedAtUtc);
  static Insertable<AnniversaryReminder> custom({
    Expression<String>? id,
    Expression<String>? anniversaryId,
    Expression<int>? daysBefore,
    Expression<int>? minuteOfDay,
    Expression<int>? enabled,
    Expression<int>? createdAtUtc,
    Expression<int>? updatedAtUtc,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (anniversaryId != null) 'anniversary_id': anniversaryId,
      if (daysBefore != null) 'days_before': daysBefore,
      if (minuteOfDay != null) 'minute_of_day': minuteOfDay,
      if (enabled != null) 'enabled': enabled,
      if (createdAtUtc != null) 'created_at_utc': createdAtUtc,
      if (updatedAtUtc != null) 'updated_at_utc': updatedAtUtc,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AnniversaryRemindersCompanion copyWith({
    Value<String>? id,
    Value<String>? anniversaryId,
    Value<int>? daysBefore,
    Value<int>? minuteOfDay,
    Value<int>? enabled,
    Value<int>? createdAtUtc,
    Value<int>? updatedAtUtc,
    Value<int>? rowid,
  }) {
    return AnniversaryRemindersCompanion(
      id: id ?? this.id,
      anniversaryId: anniversaryId ?? this.anniversaryId,
      daysBefore: daysBefore ?? this.daysBefore,
      minuteOfDay: minuteOfDay ?? this.minuteOfDay,
      enabled: enabled ?? this.enabled,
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
    if (anniversaryId.present) {
      map['anniversary_id'] = Variable<String>(anniversaryId.value);
    }
    if (daysBefore.present) {
      map['days_before'] = Variable<int>(daysBefore.value);
    }
    if (minuteOfDay.present) {
      map['minute_of_day'] = Variable<int>(minuteOfDay.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<int>(enabled.value);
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
    return (StringBuffer('AnniversaryRemindersCompanion(')
          ..write('id: $id, ')
          ..write('anniversaryId: $anniversaryId, ')
          ..write('daysBefore: $daysBefore, ')
          ..write('minuteOfDay: $minuteOfDay, ')
          ..write('enabled: $enabled, ')
          ..write('createdAtUtc: $createdAtUtc, ')
          ..write('updatedAtUtc: $updatedAtUtc, ')
          ..write('rowid: $rowid')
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
  late final $HabitReminderConfigsTable habitReminderConfigs =
      $HabitReminderConfigsTable(this);
  late final $HabitReminderTimesTable habitReminderTimes =
      $HabitReminderTimesTable(this);
  late final $ScheduledNotificationsTable scheduledNotifications =
      $ScheduledNotificationsTable(this);
  late final $NotificationCancellationDebtsTable notificationCancellationDebts =
      $NotificationCancellationDebtsTable(this);
  late final $ReminderRuntimeStateTable reminderRuntimeState =
      $ReminderRuntimeStateTable(this);
  late final $AnniversariesTable anniversaries = $AnniversariesTable(this);
  late final $AnniversaryRemindersTable anniversaryReminders =
      $AnniversaryRemindersTable(this);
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
  late final Index idxHabitReminderTimesHabitMinute = Index(
    'idx_habit_reminder_times_habit_minute',
    'CREATE UNIQUE INDEX idx_habit_reminder_times_habit_minute ON habit_reminder_times (habit_id, minute_of_day)',
  );
  late final Index idxScheduledNotificationsOwner = Index(
    'idx_scheduled_notifications_owner',
    'CREATE INDEX idx_scheduled_notifications_owner ON scheduled_notifications (owner_type, owner_id)',
  );
  late final Index idxScheduledNotificationsStatusFire = Index(
    'idx_scheduled_notifications_status_fire',
    'CREATE INDEX idx_scheduled_notifications_status_fire ON scheduled_notifications (status, fire_at_utc)',
  );
  late final Index idxScheduledNotificationsSourceFire = Index(
    'idx_scheduled_notifications_source_fire',
    'CREATE INDEX idx_scheduled_notifications_source_fire ON scheduled_notifications (source_time_id, fire_at_utc)',
  );
  late final Index idxScheduledNotificationsDueProjection = Index(
    'idx_scheduled_notifications_due_projection',
    'CREATE INDEX idx_scheduled_notifications_due_projection ON scheduled_notifications (owner_id, business_date, status, fire_at_utc)',
  );
  late final Index idxAnniversariesStatusSort = Index(
    'idx_anniversaries_status_sort',
    'CREATE INDEX idx_anniversaries_status_sort ON anniversaries (status, sort_order, id)',
  );
  late final Index idxAnniversaryRemindersAnniversaryTime = Index(
    'idx_anniversary_reminders_anniversary_time',
    'CREATE UNIQUE INDEX idx_anniversary_reminders_anniversary_time ON anniversary_reminders (anniversary_id, days_before, minute_of_day)',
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
    habitReminderConfigs,
    habitReminderTimes,
    scheduledNotifications,
    notificationCancellationDebts,
    reminderRuntimeState,
    anniversaries,
    anniversaryReminders,
    idxHabitScheduleVersionsHabitEffectiveFrom,
    idxHabitRecordsBusinessDate,
    idxHabitRecordOperationsHabitDate,
    idxHabitPausesHabitStartsOn,
    idxHabitReminderTimesHabitMinute,
    idxScheduledNotificationsOwner,
    idxScheduledNotificationsStatusFire,
    idxScheduledNotificationsSourceFire,
    idxScheduledNotificationsDueProjection,
    idxAnniversariesStatusSort,
    idxAnniversaryRemindersAnniversaryTime,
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
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'habits',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('habit_reminder_configs', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'habits',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('habit_reminder_times', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'anniversaries',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('anniversary_reminders', kind: UpdateKind.delete)],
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

  static MultiTypedResultKey<
    $HabitReminderConfigsTable,
    List<HabitReminderConfig>
  >
  _habitReminderConfigsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.habitReminderConfigs,
        aliasName: 'habits__id__habit_reminder_configs__habit_id',
      );

  $$HabitReminderConfigsTableProcessedTableManager
  get habitReminderConfigsRefs {
    final manager = $$HabitReminderConfigsTableTableManager(
      $_db,
      $_db.habitReminderConfigs,
    ).filter((f) => f.habitId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _habitReminderConfigsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$HabitReminderTimesTable, List<HabitReminderTime>>
  _habitReminderTimesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.habitReminderTimes,
        aliasName: 'habits__id__habit_reminder_times__habit_id',
      );

  $$HabitReminderTimesTableProcessedTableManager get habitReminderTimesRefs {
    final manager = $$HabitReminderTimesTableTableManager(
      $_db,
      $_db.habitReminderTimes,
    ).filter((f) => f.habitId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _habitReminderTimesRefsTable($_db),
    );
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

  Expression<bool> habitReminderConfigsRefs(
    Expression<bool> Function($$HabitReminderConfigsTableFilterComposer f) f,
  ) {
    final $$HabitReminderConfigsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.habitReminderConfigs,
      getReferencedColumn: (t) => t.habitId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitReminderConfigsTableFilterComposer(
            $db: $db,
            $table: $db.habitReminderConfigs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> habitReminderTimesRefs(
    Expression<bool> Function($$HabitReminderTimesTableFilterComposer f) f,
  ) {
    final $$HabitReminderTimesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.habitReminderTimes,
      getReferencedColumn: (t) => t.habitId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitReminderTimesTableFilterComposer(
            $db: $db,
            $table: $db.habitReminderTimes,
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

  Expression<T> habitReminderConfigsRefs<T extends Object>(
    Expression<T> Function($$HabitReminderConfigsTableAnnotationComposer a) f,
  ) {
    final $$HabitReminderConfigsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.habitReminderConfigs,
          getReferencedColumn: (t) => t.habitId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$HabitReminderConfigsTableAnnotationComposer(
                $db: $db,
                $table: $db.habitReminderConfigs,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> habitReminderTimesRefs<T extends Object>(
    Expression<T> Function($$HabitReminderTimesTableAnnotationComposer a) f,
  ) {
    final $$HabitReminderTimesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.habitReminderTimes,
          getReferencedColumn: (t) => t.habitId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$HabitReminderTimesTableAnnotationComposer(
                $db: $db,
                $table: $db.habitReminderTimes,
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
            bool habitReminderConfigsRefs,
            bool habitReminderTimesRefs,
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
                habitReminderConfigsRefs = false,
                habitReminderTimesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (habitScheduleVersionsRefs) db.habitScheduleVersions,
                    if (habitRecordsRefs) db.habitRecords,
                    if (habitRecordOperationsRefs) db.habitRecordOperations,
                    if (habitPausesRefs) db.habitPauses,
                    if (widgetBindingsRefs) db.widgetBindings,
                    if (habitReminderConfigsRefs) db.habitReminderConfigs,
                    if (habitReminderTimesRefs) db.habitReminderTimes,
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
                      if (habitReminderConfigsRefs)
                        await $_getPrefetchedData<
                          Habit,
                          $HabitsTable,
                          HabitReminderConfig
                        >(
                          currentTable: table,
                          referencedTable: $$HabitsTableReferences
                              ._habitReminderConfigsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$HabitsTableReferences(
                                db,
                                table,
                                p0,
                              ).habitReminderConfigsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.habitId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (habitReminderTimesRefs)
                        await $_getPrefetchedData<
                          Habit,
                          $HabitsTable,
                          HabitReminderTime
                        >(
                          currentTable: table,
                          referencedTable: $$HabitsTableReferences
                              ._habitReminderTimesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$HabitsTableReferences(
                                db,
                                table,
                                p0,
                              ).habitReminderTimesRefs,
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
        bool habitReminderConfigsRefs,
        bool habitReminderTimesRefs,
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
typedef $$HabitReminderConfigsTableCreateCompanionBuilder =
    HabitReminderConfigsCompanion Function({
      required String habitId,
      required bool enabled,
      Value<int> followUpCount,
      Value<int> followUpIntervalMinutes,
      required int createdAtUtc,
      required int updatedAtUtc,
      Value<int> rowid,
    });
typedef $$HabitReminderConfigsTableUpdateCompanionBuilder =
    HabitReminderConfigsCompanion Function({
      Value<String> habitId,
      Value<bool> enabled,
      Value<int> followUpCount,
      Value<int> followUpIntervalMinutes,
      Value<int> createdAtUtc,
      Value<int> updatedAtUtc,
      Value<int> rowid,
    });

final class $$HabitReminderConfigsTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $HabitReminderConfigsTable,
          HabitReminderConfig
        > {
  $$HabitReminderConfigsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $HabitsTable _habitIdTable(_$AppDatabase db) =>
      db.habits.createAlias('habit_reminder_configs__habit_id__habits__id');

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

class $$HabitReminderConfigsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitReminderConfigsTable> {
  $$HabitReminderConfigsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get followUpCount => $composableBuilder(
    column: $table.followUpCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get followUpIntervalMinutes => $composableBuilder(
    column: $table.followUpIntervalMinutes,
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

class $$HabitReminderConfigsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitReminderConfigsTable> {
  $$HabitReminderConfigsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get followUpCount => $composableBuilder(
    column: $table.followUpCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get followUpIntervalMinutes => $composableBuilder(
    column: $table.followUpIntervalMinutes,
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

class $$HabitReminderConfigsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitReminderConfigsTable> {
  $$HabitReminderConfigsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get followUpCount => $composableBuilder(
    column: $table.followUpCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get followUpIntervalMinutes => $composableBuilder(
    column: $table.followUpIntervalMinutes,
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

class $$HabitReminderConfigsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitReminderConfigsTable,
          HabitReminderConfig,
          $$HabitReminderConfigsTableFilterComposer,
          $$HabitReminderConfigsTableOrderingComposer,
          $$HabitReminderConfigsTableAnnotationComposer,
          $$HabitReminderConfigsTableCreateCompanionBuilder,
          $$HabitReminderConfigsTableUpdateCompanionBuilder,
          (HabitReminderConfig, $$HabitReminderConfigsTableReferences),
          HabitReminderConfig,
          PrefetchHooks Function({bool habitId})
        > {
  $$HabitReminderConfigsTableTableManager(
    _$AppDatabase db,
    $HabitReminderConfigsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitReminderConfigsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitReminderConfigsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$HabitReminderConfigsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> habitId = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> followUpCount = const Value.absent(),
                Value<int> followUpIntervalMinutes = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitReminderConfigsCompanion(
                habitId: habitId,
                enabled: enabled,
                followUpCount: followUpCount,
                followUpIntervalMinutes: followUpIntervalMinutes,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String habitId,
                required bool enabled,
                Value<int> followUpCount = const Value.absent(),
                Value<int> followUpIntervalMinutes = const Value.absent(),
                required int createdAtUtc,
                required int updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => HabitReminderConfigsCompanion.insert(
                habitId: habitId,
                enabled: enabled,
                followUpCount: followUpCount,
                followUpIntervalMinutes: followUpIntervalMinutes,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$HabitReminderConfigsTableReferences(db, table, e),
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
                                    $$HabitReminderConfigsTableReferences
                                        ._habitIdTable(db),
                                referencedColumn:
                                    $$HabitReminderConfigsTableReferences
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

typedef $$HabitReminderConfigsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitReminderConfigsTable,
      HabitReminderConfig,
      $$HabitReminderConfigsTableFilterComposer,
      $$HabitReminderConfigsTableOrderingComposer,
      $$HabitReminderConfigsTableAnnotationComposer,
      $$HabitReminderConfigsTableCreateCompanionBuilder,
      $$HabitReminderConfigsTableUpdateCompanionBuilder,
      (HabitReminderConfig, $$HabitReminderConfigsTableReferences),
      HabitReminderConfig,
      PrefetchHooks Function({bool habitId})
    >;
typedef $$HabitReminderTimesTableCreateCompanionBuilder =
    HabitReminderTimesCompanion Function({
      required String id,
      required String habitId,
      required int minuteOfDay,
      required int createdAtUtc,
      required int updatedAtUtc,
      Value<int> rowid,
    });
typedef $$HabitReminderTimesTableUpdateCompanionBuilder =
    HabitReminderTimesCompanion Function({
      Value<String> id,
      Value<String> habitId,
      Value<int> minuteOfDay,
      Value<int> createdAtUtc,
      Value<int> updatedAtUtc,
      Value<int> rowid,
    });

final class $$HabitReminderTimesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $HabitReminderTimesTable,
          HabitReminderTime
        > {
  $$HabitReminderTimesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $HabitsTable _habitIdTable(_$AppDatabase db) =>
      db.habits.createAlias('habit_reminder_times__habit_id__habits__id');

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

class $$HabitReminderTimesTableFilterComposer
    extends Composer<_$AppDatabase, $HabitReminderTimesTable> {
  $$HabitReminderTimesTableFilterComposer({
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

  ColumnFilters<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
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

class $$HabitReminderTimesTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitReminderTimesTable> {
  $$HabitReminderTimesTableOrderingComposer({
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

  ColumnOrderings<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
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

class $$HabitReminderTimesTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitReminderTimesTable> {
  $$HabitReminderTimesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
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

class $$HabitReminderTimesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitReminderTimesTable,
          HabitReminderTime,
          $$HabitReminderTimesTableFilterComposer,
          $$HabitReminderTimesTableOrderingComposer,
          $$HabitReminderTimesTableAnnotationComposer,
          $$HabitReminderTimesTableCreateCompanionBuilder,
          $$HabitReminderTimesTableUpdateCompanionBuilder,
          (HabitReminderTime, $$HabitReminderTimesTableReferences),
          HabitReminderTime,
          PrefetchHooks Function({bool habitId})
        > {
  $$HabitReminderTimesTableTableManager(
    _$AppDatabase db,
    $HabitReminderTimesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitReminderTimesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitReminderTimesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitReminderTimesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> habitId = const Value.absent(),
                Value<int> minuteOfDay = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitReminderTimesCompanion(
                id: id,
                habitId: habitId,
                minuteOfDay: minuteOfDay,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String habitId,
                required int minuteOfDay,
                required int createdAtUtc,
                required int updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => HabitReminderTimesCompanion.insert(
                id: id,
                habitId: habitId,
                minuteOfDay: minuteOfDay,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$HabitReminderTimesTableReferences(db, table, e),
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
                                    $$HabitReminderTimesTableReferences
                                        ._habitIdTable(db),
                                referencedColumn:
                                    $$HabitReminderTimesTableReferences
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

typedef $$HabitReminderTimesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitReminderTimesTable,
      HabitReminderTime,
      $$HabitReminderTimesTableFilterComposer,
      $$HabitReminderTimesTableOrderingComposer,
      $$HabitReminderTimesTableAnnotationComposer,
      $$HabitReminderTimesTableCreateCompanionBuilder,
      $$HabitReminderTimesTableUpdateCompanionBuilder,
      (HabitReminderTime, $$HabitReminderTimesTableReferences),
      HabitReminderTime,
      PrefetchHooks Function({bool habitId})
    >;
typedef $$ScheduledNotificationsTableCreateCompanionBuilder =
    ScheduledNotificationsCompanion Function({
      required String id,
      required String ownerType,
      required String ownerId,
      Value<String?> sourceTimeId,
      required String businessDate,
      required int fireAtUtc,
      required int expiresAtUtc,
      required String kind,
      required int sequence,
      required String status,
      required int scheduleRevision,
      Value<String?> terminalReason,
      Value<String?> scheduledMode,
      required int payloadVersion,
      required String payload,
      required int updatedAtUtc,
      Value<int> rowid,
    });
typedef $$ScheduledNotificationsTableUpdateCompanionBuilder =
    ScheduledNotificationsCompanion Function({
      Value<String> id,
      Value<String> ownerType,
      Value<String> ownerId,
      Value<String?> sourceTimeId,
      Value<String> businessDate,
      Value<int> fireAtUtc,
      Value<int> expiresAtUtc,
      Value<String> kind,
      Value<int> sequence,
      Value<String> status,
      Value<int> scheduleRevision,
      Value<String?> terminalReason,
      Value<String?> scheduledMode,
      Value<int> payloadVersion,
      Value<String> payload,
      Value<int> updatedAtUtc,
      Value<int> rowid,
    });

class $$ScheduledNotificationsTableFilterComposer
    extends Composer<_$AppDatabase, $ScheduledNotificationsTable> {
  $$ScheduledNotificationsTableFilterComposer({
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

  ColumnFilters<String> get ownerType => $composableBuilder(
    column: $table.ownerType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceTimeId => $composableBuilder(
    column: $table.sourceTimeId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fireAtUtc => $composableBuilder(
    column: $table.fireAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get expiresAtUtc => $composableBuilder(
    column: $table.expiresAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scheduleRevision => $composableBuilder(
    column: $table.scheduleRevision,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get terminalReason => $composableBuilder(
    column: $table.terminalReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scheduledMode => $composableBuilder(
    column: $table.scheduledMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get payloadVersion => $composableBuilder(
    column: $table.payloadVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ScheduledNotificationsTableOrderingComposer
    extends Composer<_$AppDatabase, $ScheduledNotificationsTable> {
  $$ScheduledNotificationsTableOrderingComposer({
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

  ColumnOrderings<String> get ownerType => $composableBuilder(
    column: $table.ownerType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerId => $composableBuilder(
    column: $table.ownerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceTimeId => $composableBuilder(
    column: $table.sourceTimeId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fireAtUtc => $composableBuilder(
    column: $table.fireAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get expiresAtUtc => $composableBuilder(
    column: $table.expiresAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scheduleRevision => $composableBuilder(
    column: $table.scheduleRevision,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get terminalReason => $composableBuilder(
    column: $table.terminalReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scheduledMode => $composableBuilder(
    column: $table.scheduledMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get payloadVersion => $composableBuilder(
    column: $table.payloadVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ScheduledNotificationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScheduledNotificationsTable> {
  $$ScheduledNotificationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get ownerType =>
      $composableBuilder(column: $table.ownerType, builder: (column) => column);

  GeneratedColumn<String> get ownerId =>
      $composableBuilder(column: $table.ownerId, builder: (column) => column);

  GeneratedColumn<String> get sourceTimeId => $composableBuilder(
    column: $table.sourceTimeId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get businessDate => $composableBuilder(
    column: $table.businessDate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fireAtUtc =>
      $composableBuilder(column: $table.fireAtUtc, builder: (column) => column);

  GeneratedColumn<int> get expiresAtUtc => $composableBuilder(
    column: $table.expiresAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get scheduleRevision => $composableBuilder(
    column: $table.scheduleRevision,
    builder: (column) => column,
  );

  GeneratedColumn<String> get terminalReason => $composableBuilder(
    column: $table.terminalReason,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scheduledMode => $composableBuilder(
    column: $table.scheduledMode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get payloadVersion => $composableBuilder(
    column: $table.payloadVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );
}

class $$ScheduledNotificationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ScheduledNotificationsTable,
          ScheduledNotification,
          $$ScheduledNotificationsTableFilterComposer,
          $$ScheduledNotificationsTableOrderingComposer,
          $$ScheduledNotificationsTableAnnotationComposer,
          $$ScheduledNotificationsTableCreateCompanionBuilder,
          $$ScheduledNotificationsTableUpdateCompanionBuilder,
          (
            ScheduledNotification,
            BaseReferences<
              _$AppDatabase,
              $ScheduledNotificationsTable,
              ScheduledNotification
            >,
          ),
          ScheduledNotification,
          PrefetchHooks Function()
        > {
  $$ScheduledNotificationsTableTableManager(
    _$AppDatabase db,
    $ScheduledNotificationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScheduledNotificationsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$ScheduledNotificationsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ScheduledNotificationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> ownerType = const Value.absent(),
                Value<String> ownerId = const Value.absent(),
                Value<String?> sourceTimeId = const Value.absent(),
                Value<String> businessDate = const Value.absent(),
                Value<int> fireAtUtc = const Value.absent(),
                Value<int> expiresAtUtc = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> scheduleRevision = const Value.absent(),
                Value<String?> terminalReason = const Value.absent(),
                Value<String?> scheduledMode = const Value.absent(),
                Value<int> payloadVersion = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ScheduledNotificationsCompanion(
                id: id,
                ownerType: ownerType,
                ownerId: ownerId,
                sourceTimeId: sourceTimeId,
                businessDate: businessDate,
                fireAtUtc: fireAtUtc,
                expiresAtUtc: expiresAtUtc,
                kind: kind,
                sequence: sequence,
                status: status,
                scheduleRevision: scheduleRevision,
                terminalReason: terminalReason,
                scheduledMode: scheduledMode,
                payloadVersion: payloadVersion,
                payload: payload,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String ownerType,
                required String ownerId,
                Value<String?> sourceTimeId = const Value.absent(),
                required String businessDate,
                required int fireAtUtc,
                required int expiresAtUtc,
                required String kind,
                required int sequence,
                required String status,
                required int scheduleRevision,
                Value<String?> terminalReason = const Value.absent(),
                Value<String?> scheduledMode = const Value.absent(),
                required int payloadVersion,
                required String payload,
                required int updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => ScheduledNotificationsCompanion.insert(
                id: id,
                ownerType: ownerType,
                ownerId: ownerId,
                sourceTimeId: sourceTimeId,
                businessDate: businessDate,
                fireAtUtc: fireAtUtc,
                expiresAtUtc: expiresAtUtc,
                kind: kind,
                sequence: sequence,
                status: status,
                scheduleRevision: scheduleRevision,
                terminalReason: terminalReason,
                scheduledMode: scheduledMode,
                payloadVersion: payloadVersion,
                payload: payload,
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

typedef $$ScheduledNotificationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ScheduledNotificationsTable,
      ScheduledNotification,
      $$ScheduledNotificationsTableFilterComposer,
      $$ScheduledNotificationsTableOrderingComposer,
      $$ScheduledNotificationsTableAnnotationComposer,
      $$ScheduledNotificationsTableCreateCompanionBuilder,
      $$ScheduledNotificationsTableUpdateCompanionBuilder,
      (
        ScheduledNotification,
        BaseReferences<
          _$AppDatabase,
          $ScheduledNotificationsTable,
          ScheduledNotification
        >,
      ),
      ScheduledNotification,
      PrefetchHooks Function()
    >;
typedef $$NotificationCancellationDebtsTableCreateCompanionBuilder =
    NotificationCancellationDebtsCompanion Function({
      required String stableId,
      required int scheduleRevision,
      required int createdAtUtc,
      required int updatedAtUtc,
      Value<int> rowid,
    });
typedef $$NotificationCancellationDebtsTableUpdateCompanionBuilder =
    NotificationCancellationDebtsCompanion Function({
      Value<String> stableId,
      Value<int> scheduleRevision,
      Value<int> createdAtUtc,
      Value<int> updatedAtUtc,
      Value<int> rowid,
    });

class $$NotificationCancellationDebtsTableFilterComposer
    extends Composer<_$AppDatabase, $NotificationCancellationDebtsTable> {
  $$NotificationCancellationDebtsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get stableId => $composableBuilder(
    column: $table.stableId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scheduleRevision => $composableBuilder(
    column: $table.scheduleRevision,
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
}

class $$NotificationCancellationDebtsTableOrderingComposer
    extends Composer<_$AppDatabase, $NotificationCancellationDebtsTable> {
  $$NotificationCancellationDebtsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get stableId => $composableBuilder(
    column: $table.stableId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scheduleRevision => $composableBuilder(
    column: $table.scheduleRevision,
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

class $$NotificationCancellationDebtsTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotificationCancellationDebtsTable> {
  $$NotificationCancellationDebtsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get stableId =>
      $composableBuilder(column: $table.stableId, builder: (column) => column);

  GeneratedColumn<int> get scheduleRevision => $composableBuilder(
    column: $table.scheduleRevision,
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
}

class $$NotificationCancellationDebtsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotificationCancellationDebtsTable,
          NotificationCancellationDebt,
          $$NotificationCancellationDebtsTableFilterComposer,
          $$NotificationCancellationDebtsTableOrderingComposer,
          $$NotificationCancellationDebtsTableAnnotationComposer,
          $$NotificationCancellationDebtsTableCreateCompanionBuilder,
          $$NotificationCancellationDebtsTableUpdateCompanionBuilder,
          (
            NotificationCancellationDebt,
            BaseReferences<
              _$AppDatabase,
              $NotificationCancellationDebtsTable,
              NotificationCancellationDebt
            >,
          ),
          NotificationCancellationDebt,
          PrefetchHooks Function()
        > {
  $$NotificationCancellationDebtsTableTableManager(
    _$AppDatabase db,
    $NotificationCancellationDebtsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotificationCancellationDebtsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$NotificationCancellationDebtsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$NotificationCancellationDebtsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> stableId = const Value.absent(),
                Value<int> scheduleRevision = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NotificationCancellationDebtsCompanion(
                stableId: stableId,
                scheduleRevision: scheduleRevision,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String stableId,
                required int scheduleRevision,
                required int createdAtUtc,
                required int updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => NotificationCancellationDebtsCompanion.insert(
                stableId: stableId,
                scheduleRevision: scheduleRevision,
                createdAtUtc: createdAtUtc,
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

typedef $$NotificationCancellationDebtsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotificationCancellationDebtsTable,
      NotificationCancellationDebt,
      $$NotificationCancellationDebtsTableFilterComposer,
      $$NotificationCancellationDebtsTableOrderingComposer,
      $$NotificationCancellationDebtsTableAnnotationComposer,
      $$NotificationCancellationDebtsTableCreateCompanionBuilder,
      $$NotificationCancellationDebtsTableUpdateCompanionBuilder,
      (
        NotificationCancellationDebt,
        BaseReferences<
          _$AppDatabase,
          $NotificationCancellationDebtsTable,
          NotificationCancellationDebt
        >,
      ),
      NotificationCancellationDebt,
      PrefetchHooks Function()
    >;
typedef $$ReminderRuntimeStateTableCreateCompanionBuilder =
    ReminderRuntimeStateCompanion Function({
      Value<int> singletonId,
      Value<int?> lastReconciledAtUtc,
      required String lastResult,
      Value<String?> lastErrorCode,
      Value<String?> lastRecoveryEvent,
      Value<int?> lastRecoveryAtUtc,
      required int scheduledCount,
      required int retryCount,
      required int capacityWaitingCount,
      required int payloadVersion,
      required int requestedGeneration,
      required int completedGeneration,
    });
typedef $$ReminderRuntimeStateTableUpdateCompanionBuilder =
    ReminderRuntimeStateCompanion Function({
      Value<int> singletonId,
      Value<int?> lastReconciledAtUtc,
      Value<String> lastResult,
      Value<String?> lastErrorCode,
      Value<String?> lastRecoveryEvent,
      Value<int?> lastRecoveryAtUtc,
      Value<int> scheduledCount,
      Value<int> retryCount,
      Value<int> capacityWaitingCount,
      Value<int> payloadVersion,
      Value<int> requestedGeneration,
      Value<int> completedGeneration,
    });

class $$ReminderRuntimeStateTableFilterComposer
    extends Composer<_$AppDatabase, $ReminderRuntimeStateTable> {
  $$ReminderRuntimeStateTableFilterComposer({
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

  ColumnFilters<int> get lastReconciledAtUtc => $composableBuilder(
    column: $table.lastReconciledAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastRecoveryEvent => $composableBuilder(
    column: $table.lastRecoveryEvent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastRecoveryAtUtc => $composableBuilder(
    column: $table.lastRecoveryAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scheduledCount => $composableBuilder(
    column: $table.scheduledCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get capacityWaitingCount => $composableBuilder(
    column: $table.capacityWaitingCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get payloadVersion => $composableBuilder(
    column: $table.payloadVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get requestedGeneration => $composableBuilder(
    column: $table.requestedGeneration,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get completedGeneration => $composableBuilder(
    column: $table.completedGeneration,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReminderRuntimeStateTableOrderingComposer
    extends Composer<_$AppDatabase, $ReminderRuntimeStateTable> {
  $$ReminderRuntimeStateTableOrderingComposer({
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

  ColumnOrderings<int> get lastReconciledAtUtc => $composableBuilder(
    column: $table.lastReconciledAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastRecoveryEvent => $composableBuilder(
    column: $table.lastRecoveryEvent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastRecoveryAtUtc => $composableBuilder(
    column: $table.lastRecoveryAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scheduledCount => $composableBuilder(
    column: $table.scheduledCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get capacityWaitingCount => $composableBuilder(
    column: $table.capacityWaitingCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get payloadVersion => $composableBuilder(
    column: $table.payloadVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get requestedGeneration => $composableBuilder(
    column: $table.requestedGeneration,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get completedGeneration => $composableBuilder(
    column: $table.completedGeneration,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReminderRuntimeStateTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReminderRuntimeStateTable> {
  $$ReminderRuntimeStateTableAnnotationComposer({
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

  GeneratedColumn<int> get lastReconciledAtUtc => $composableBuilder(
    column: $table.lastReconciledAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastResult => $composableBuilder(
    column: $table.lastResult,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastErrorCode => $composableBuilder(
    column: $table.lastErrorCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastRecoveryEvent => $composableBuilder(
    column: $table.lastRecoveryEvent,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastRecoveryAtUtc => $composableBuilder(
    column: $table.lastRecoveryAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<int> get scheduledCount => $composableBuilder(
    column: $table.scheduledCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get capacityWaitingCount => $composableBuilder(
    column: $table.capacityWaitingCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get payloadVersion => $composableBuilder(
    column: $table.payloadVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get requestedGeneration => $composableBuilder(
    column: $table.requestedGeneration,
    builder: (column) => column,
  );

  GeneratedColumn<int> get completedGeneration => $composableBuilder(
    column: $table.completedGeneration,
    builder: (column) => column,
  );
}

class $$ReminderRuntimeStateTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReminderRuntimeStateTable,
          ReminderRuntimeStateData,
          $$ReminderRuntimeStateTableFilterComposer,
          $$ReminderRuntimeStateTableOrderingComposer,
          $$ReminderRuntimeStateTableAnnotationComposer,
          $$ReminderRuntimeStateTableCreateCompanionBuilder,
          $$ReminderRuntimeStateTableUpdateCompanionBuilder,
          (
            ReminderRuntimeStateData,
            BaseReferences<
              _$AppDatabase,
              $ReminderRuntimeStateTable,
              ReminderRuntimeStateData
            >,
          ),
          ReminderRuntimeStateData,
          PrefetchHooks Function()
        > {
  $$ReminderRuntimeStateTableTableManager(
    _$AppDatabase db,
    $ReminderRuntimeStateTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReminderRuntimeStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReminderRuntimeStateTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$ReminderRuntimeStateTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> singletonId = const Value.absent(),
                Value<int?> lastReconciledAtUtc = const Value.absent(),
                Value<String> lastResult = const Value.absent(),
                Value<String?> lastErrorCode = const Value.absent(),
                Value<String?> lastRecoveryEvent = const Value.absent(),
                Value<int?> lastRecoveryAtUtc = const Value.absent(),
                Value<int> scheduledCount = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<int> capacityWaitingCount = const Value.absent(),
                Value<int> payloadVersion = const Value.absent(),
                Value<int> requestedGeneration = const Value.absent(),
                Value<int> completedGeneration = const Value.absent(),
              }) => ReminderRuntimeStateCompanion(
                singletonId: singletonId,
                lastReconciledAtUtc: lastReconciledAtUtc,
                lastResult: lastResult,
                lastErrorCode: lastErrorCode,
                lastRecoveryEvent: lastRecoveryEvent,
                lastRecoveryAtUtc: lastRecoveryAtUtc,
                scheduledCount: scheduledCount,
                retryCount: retryCount,
                capacityWaitingCount: capacityWaitingCount,
                payloadVersion: payloadVersion,
                requestedGeneration: requestedGeneration,
                completedGeneration: completedGeneration,
              ),
          createCompanionCallback:
              ({
                Value<int> singletonId = const Value.absent(),
                Value<int?> lastReconciledAtUtc = const Value.absent(),
                required String lastResult,
                Value<String?> lastErrorCode = const Value.absent(),
                Value<String?> lastRecoveryEvent = const Value.absent(),
                Value<int?> lastRecoveryAtUtc = const Value.absent(),
                required int scheduledCount,
                required int retryCount,
                required int capacityWaitingCount,
                required int payloadVersion,
                required int requestedGeneration,
                required int completedGeneration,
              }) => ReminderRuntimeStateCompanion.insert(
                singletonId: singletonId,
                lastReconciledAtUtc: lastReconciledAtUtc,
                lastResult: lastResult,
                lastErrorCode: lastErrorCode,
                lastRecoveryEvent: lastRecoveryEvent,
                lastRecoveryAtUtc: lastRecoveryAtUtc,
                scheduledCount: scheduledCount,
                retryCount: retryCount,
                capacityWaitingCount: capacityWaitingCount,
                payloadVersion: payloadVersion,
                requestedGeneration: requestedGeneration,
                completedGeneration: completedGeneration,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReminderRuntimeStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReminderRuntimeStateTable,
      ReminderRuntimeStateData,
      $$ReminderRuntimeStateTableFilterComposer,
      $$ReminderRuntimeStateTableOrderingComposer,
      $$ReminderRuntimeStateTableAnnotationComposer,
      $$ReminderRuntimeStateTableCreateCompanionBuilder,
      $$ReminderRuntimeStateTableUpdateCompanionBuilder,
      (
        ReminderRuntimeStateData,
        BaseReferences<
          _$AppDatabase,
          $ReminderRuntimeStateTable,
          ReminderRuntimeStateData
        >,
      ),
      ReminderRuntimeStateData,
      PrefetchHooks Function()
    >;
typedef $$AnniversariesTableCreateCompanionBuilder =
    AnniversariesCompanion Function({
      required String id,
      required String name,
      required String calendarType,
      Value<int?> year,
      required int month,
      required int day,
      required int isLeapMonth,
      required int repeatYearly,
      required String colorToken,
      required int sortOrder,
      required String status,
      required int createdAtUtc,
      required int updatedAtUtc,
      Value<int> rowid,
    });
typedef $$AnniversariesTableUpdateCompanionBuilder =
    AnniversariesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> calendarType,
      Value<int?> year,
      Value<int> month,
      Value<int> day,
      Value<int> isLeapMonth,
      Value<int> repeatYearly,
      Value<String> colorToken,
      Value<int> sortOrder,
      Value<String> status,
      Value<int> createdAtUtc,
      Value<int> updatedAtUtc,
      Value<int> rowid,
    });

final class $$AnniversariesTableReferences
    extends BaseReferences<_$AppDatabase, $AnniversariesTable, Anniversary> {
  $$AnniversariesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<
    $AnniversaryRemindersTable,
    List<AnniversaryReminder>
  >
  _anniversaryRemindersRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.anniversaryReminders,
        aliasName: 'anniversaries__id__anniversary_reminders__anniversary_id',
      );

  $$AnniversaryRemindersTableProcessedTableManager
  get anniversaryRemindersRefs {
    final manager = $$AnniversaryRemindersTableTableManager(
      $_db,
      $_db.anniversaryReminders,
    ).filter((f) => f.anniversaryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _anniversaryRemindersRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$AnniversariesTableFilterComposer
    extends Composer<_$AppDatabase, $AnniversariesTable> {
  $$AnniversariesTableFilterComposer({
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

  ColumnFilters<String> get calendarType => $composableBuilder(
    column: $table.calendarType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get month => $composableBuilder(
    column: $table.month,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get isLeapMonth => $composableBuilder(
    column: $table.isLeapMonth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repeatYearly => $composableBuilder(
    column: $table.repeatYearly,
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

  ColumnFilters<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> anniversaryRemindersRefs(
    Expression<bool> Function($$AnniversaryRemindersTableFilterComposer f) f,
  ) {
    final $$AnniversaryRemindersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.anniversaryReminders,
      getReferencedColumn: (t) => t.anniversaryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AnniversaryRemindersTableFilterComposer(
            $db: $db,
            $table: $db.anniversaryReminders,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AnniversariesTableOrderingComposer
    extends Composer<_$AppDatabase, $AnniversariesTable> {
  $$AnniversariesTableOrderingComposer({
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

  ColumnOrderings<String> get calendarType => $composableBuilder(
    column: $table.calendarType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get month => $composableBuilder(
    column: $table.month,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get isLeapMonth => $composableBuilder(
    column: $table.isLeapMonth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repeatYearly => $composableBuilder(
    column: $table.repeatYearly,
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

  ColumnOrderings<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AnniversariesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AnniversariesTable> {
  $$AnniversariesTableAnnotationComposer({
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

  GeneratedColumn<String> get calendarType => $composableBuilder(
    column: $table.calendarType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<int> get month =>
      $composableBuilder(column: $table.month, builder: (column) => column);

  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<int> get isLeapMonth => $composableBuilder(
    column: $table.isLeapMonth,
    builder: (column) => column,
  );

  GeneratedColumn<int> get repeatYearly => $composableBuilder(
    column: $table.repeatYearly,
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

  GeneratedColumn<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );

  Expression<T> anniversaryRemindersRefs<T extends Object>(
    Expression<T> Function($$AnniversaryRemindersTableAnnotationComposer a) f,
  ) {
    final $$AnniversaryRemindersTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.anniversaryReminders,
          getReferencedColumn: (t) => t.anniversaryId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$AnniversaryRemindersTableAnnotationComposer(
                $db: $db,
                $table: $db.anniversaryReminders,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$AnniversariesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AnniversariesTable,
          Anniversary,
          $$AnniversariesTableFilterComposer,
          $$AnniversariesTableOrderingComposer,
          $$AnniversariesTableAnnotationComposer,
          $$AnniversariesTableCreateCompanionBuilder,
          $$AnniversariesTableUpdateCompanionBuilder,
          (Anniversary, $$AnniversariesTableReferences),
          Anniversary,
          PrefetchHooks Function({bool anniversaryRemindersRefs})
        > {
  $$AnniversariesTableTableManager(_$AppDatabase db, $AnniversariesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AnniversariesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AnniversariesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AnniversariesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> calendarType = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int> month = const Value.absent(),
                Value<int> day = const Value.absent(),
                Value<int> isLeapMonth = const Value.absent(),
                Value<int> repeatYearly = const Value.absent(),
                Value<String> colorToken = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AnniversariesCompanion(
                id: id,
                name: name,
                calendarType: calendarType,
                year: year,
                month: month,
                day: day,
                isLeapMonth: isLeapMonth,
                repeatYearly: repeatYearly,
                colorToken: colorToken,
                sortOrder: sortOrder,
                status: status,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String calendarType,
                Value<int?> year = const Value.absent(),
                required int month,
                required int day,
                required int isLeapMonth,
                required int repeatYearly,
                required String colorToken,
                required int sortOrder,
                required String status,
                required int createdAtUtc,
                required int updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => AnniversariesCompanion.insert(
                id: id,
                name: name,
                calendarType: calendarType,
                year: year,
                month: month,
                day: day,
                isLeapMonth: isLeapMonth,
                repeatYearly: repeatYearly,
                colorToken: colorToken,
                sortOrder: sortOrder,
                status: status,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$AnniversariesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({anniversaryRemindersRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (anniversaryRemindersRefs) db.anniversaryReminders,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (anniversaryRemindersRefs)
                    await $_getPrefetchedData<
                      Anniversary,
                      $AnniversariesTable,
                      AnniversaryReminder
                    >(
                      currentTable: table,
                      referencedTable: $$AnniversariesTableReferences
                          ._anniversaryRemindersRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$AnniversariesTableReferences(
                            db,
                            table,
                            p0,
                          ).anniversaryRemindersRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where(
                            (e) => e.anniversaryId == item.id,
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

typedef $$AnniversariesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AnniversariesTable,
      Anniversary,
      $$AnniversariesTableFilterComposer,
      $$AnniversariesTableOrderingComposer,
      $$AnniversariesTableAnnotationComposer,
      $$AnniversariesTableCreateCompanionBuilder,
      $$AnniversariesTableUpdateCompanionBuilder,
      (Anniversary, $$AnniversariesTableReferences),
      Anniversary,
      PrefetchHooks Function({bool anniversaryRemindersRefs})
    >;
typedef $$AnniversaryRemindersTableCreateCompanionBuilder =
    AnniversaryRemindersCompanion Function({
      required String id,
      required String anniversaryId,
      required int daysBefore,
      required int minuteOfDay,
      required int enabled,
      required int createdAtUtc,
      required int updatedAtUtc,
      Value<int> rowid,
    });
typedef $$AnniversaryRemindersTableUpdateCompanionBuilder =
    AnniversaryRemindersCompanion Function({
      Value<String> id,
      Value<String> anniversaryId,
      Value<int> daysBefore,
      Value<int> minuteOfDay,
      Value<int> enabled,
      Value<int> createdAtUtc,
      Value<int> updatedAtUtc,
      Value<int> rowid,
    });

final class $$AnniversaryRemindersTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $AnniversaryRemindersTable,
          AnniversaryReminder
        > {
  $$AnniversaryRemindersTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $AnniversariesTable _anniversaryIdTable(_$AppDatabase db) => db
      .anniversaries
      .createAlias('anniversary_reminders__anniversary_id__anniversaries__id');

  $$AnniversariesTableProcessedTableManager get anniversaryId {
    final $_column = $_itemColumn<String>('anniversary_id')!;

    final manager = $$AnniversariesTableTableManager(
      $_db,
      $_db.anniversaries,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_anniversaryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AnniversaryRemindersTableFilterComposer
    extends Composer<_$AppDatabase, $AnniversaryRemindersTable> {
  $$AnniversaryRemindersTableFilterComposer({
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

  ColumnFilters<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get enabled => $composableBuilder(
    column: $table.enabled,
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

  $$AnniversariesTableFilterComposer get anniversaryId {
    final $$AnniversariesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.anniversaryId,
      referencedTable: $db.anniversaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AnniversariesTableFilterComposer(
            $db: $db,
            $table: $db.anniversaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AnniversaryRemindersTableOrderingComposer
    extends Composer<_$AppDatabase, $AnniversaryRemindersTable> {
  $$AnniversaryRemindersTableOrderingComposer({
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

  ColumnOrderings<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get enabled => $composableBuilder(
    column: $table.enabled,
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

  $$AnniversariesTableOrderingComposer get anniversaryId {
    final $$AnniversariesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.anniversaryId,
      referencedTable: $db.anniversaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AnniversariesTableOrderingComposer(
            $db: $db,
            $table: $db.anniversaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AnniversaryRemindersTableAnnotationComposer
    extends Composer<_$AppDatabase, $AnniversaryRemindersTable> {
  $$AnniversaryRemindersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get daysBefore => $composableBuilder(
    column: $table.daysBefore,
    builder: (column) => column,
  );

  GeneratedColumn<int> get minuteOfDay => $composableBuilder(
    column: $table.minuteOfDay,
    builder: (column) => column,
  );

  GeneratedColumn<int> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get createdAtUtc => $composableBuilder(
    column: $table.createdAtUtc,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtUtc => $composableBuilder(
    column: $table.updatedAtUtc,
    builder: (column) => column,
  );

  $$AnniversariesTableAnnotationComposer get anniversaryId {
    final $$AnniversariesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.anniversaryId,
      referencedTable: $db.anniversaries,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AnniversariesTableAnnotationComposer(
            $db: $db,
            $table: $db.anniversaries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AnniversaryRemindersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AnniversaryRemindersTable,
          AnniversaryReminder,
          $$AnniversaryRemindersTableFilterComposer,
          $$AnniversaryRemindersTableOrderingComposer,
          $$AnniversaryRemindersTableAnnotationComposer,
          $$AnniversaryRemindersTableCreateCompanionBuilder,
          $$AnniversaryRemindersTableUpdateCompanionBuilder,
          (AnniversaryReminder, $$AnniversaryRemindersTableReferences),
          AnniversaryReminder,
          PrefetchHooks Function({bool anniversaryId})
        > {
  $$AnniversaryRemindersTableTableManager(
    _$AppDatabase db,
    $AnniversaryRemindersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AnniversaryRemindersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AnniversaryRemindersTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AnniversaryRemindersTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> anniversaryId = const Value.absent(),
                Value<int> daysBefore = const Value.absent(),
                Value<int> minuteOfDay = const Value.absent(),
                Value<int> enabled = const Value.absent(),
                Value<int> createdAtUtc = const Value.absent(),
                Value<int> updatedAtUtc = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AnniversaryRemindersCompanion(
                id: id,
                anniversaryId: anniversaryId,
                daysBefore: daysBefore,
                minuteOfDay: minuteOfDay,
                enabled: enabled,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String anniversaryId,
                required int daysBefore,
                required int minuteOfDay,
                required int enabled,
                required int createdAtUtc,
                required int updatedAtUtc,
                Value<int> rowid = const Value.absent(),
              }) => AnniversaryRemindersCompanion.insert(
                id: id,
                anniversaryId: anniversaryId,
                daysBefore: daysBefore,
                minuteOfDay: minuteOfDay,
                enabled: enabled,
                createdAtUtc: createdAtUtc,
                updatedAtUtc: updatedAtUtc,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$AnniversaryRemindersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({anniversaryId = false}) {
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
                    if (anniversaryId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.anniversaryId,
                                referencedTable:
                                    $$AnniversaryRemindersTableReferences
                                        ._anniversaryIdTable(db),
                                referencedColumn:
                                    $$AnniversaryRemindersTableReferences
                                        ._anniversaryIdTable(db)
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

typedef $$AnniversaryRemindersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AnniversaryRemindersTable,
      AnniversaryReminder,
      $$AnniversaryRemindersTableFilterComposer,
      $$AnniversaryRemindersTableOrderingComposer,
      $$AnniversaryRemindersTableAnnotationComposer,
      $$AnniversaryRemindersTableCreateCompanionBuilder,
      $$AnniversaryRemindersTableUpdateCompanionBuilder,
      (AnniversaryReminder, $$AnniversaryRemindersTableReferences),
      AnniversaryReminder,
      PrefetchHooks Function({bool anniversaryId})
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
  $$HabitReminderConfigsTableTableManager get habitReminderConfigs =>
      $$HabitReminderConfigsTableTableManager(_db, _db.habitReminderConfigs);
  $$HabitReminderTimesTableTableManager get habitReminderTimes =>
      $$HabitReminderTimesTableTableManager(_db, _db.habitReminderTimes);
  $$ScheduledNotificationsTableTableManager get scheduledNotifications =>
      $$ScheduledNotificationsTableTableManager(
        _db,
        _db.scheduledNotifications,
      );
  $$NotificationCancellationDebtsTableTableManager
  get notificationCancellationDebts =>
      $$NotificationCancellationDebtsTableTableManager(
        _db,
        _db.notificationCancellationDebts,
      );
  $$ReminderRuntimeStateTableTableManager get reminderRuntimeState =>
      $$ReminderRuntimeStateTableTableManager(_db, _db.reminderRuntimeState);
  $$AnniversariesTableTableManager get anniversaries =>
      $$AnniversariesTableTableManager(_db, _db.anniversaries);
  $$AnniversaryRemindersTableTableManager get anniversaryReminders =>
      $$AnniversaryRemindersTableTableManager(_db, _db.anniversaryReminders);
}
