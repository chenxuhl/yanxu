// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'db.dart';

// ignore_for_file: type=lint
class $RecordingsTable extends Recordings
    with TableInfo<$RecordingsTable, Recording> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecordingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _materialIdMeta = const VerificationMeta(
    'materialId',
  );
  @override
  late final GeneratedColumn<String> materialId = GeneratedColumn<String>(
    'material_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecMeta = const VerificationMeta(
    'durationSec',
  );
  @override
  late final GeneratedColumn<int> durationSec = GeneratedColumn<int>(
    'duration_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transcriptMeta = const VerificationMeta(
    'transcript',
  );
  @override
  late final GeneratedColumn<String> transcript = GeneratedColumn<String>(
    'transcript',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accuracyMeta = const VerificationMeta(
    'accuracy',
  );
  @override
  late final GeneratedColumn<double> accuracy = GeneratedColumn<double>(
    'accuracy',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    materialId,
    filePath,
    createdAt,
    durationSec,
    transcript,
    accuracy,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recordings';
  @override
  VerificationContext validateIntegrity(
    Insertable<Recording> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('material_id')) {
      context.handle(
        _materialIdMeta,
        materialId.isAcceptableOrUnknown(data['material_id']!, _materialIdMeta),
      );
    } else if (isInserting) {
      context.missing(_materialIdMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('duration_sec')) {
      context.handle(
        _durationSecMeta,
        durationSec.isAcceptableOrUnknown(
          data['duration_sec']!,
          _durationSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationSecMeta);
    }
    if (data.containsKey('transcript')) {
      context.handle(
        _transcriptMeta,
        transcript.isAcceptableOrUnknown(data['transcript']!, _transcriptMeta),
      );
    }
    if (data.containsKey('accuracy')) {
      context.handle(
        _accuracyMeta,
        accuracy.isAcceptableOrUnknown(data['accuracy']!, _accuracyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Recording map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Recording(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      materialId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}material_id'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      durationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_sec'],
      )!,
      transcript: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transcript'],
      ),
      accuracy: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}accuracy'],
      ),
    );
  }

  @override
  $RecordingsTable createAlias(String alias) {
    return $RecordingsTable(attachedDatabase, alias);
  }
}

class Recording extends DataClass implements Insertable<Recording> {
  final int id;
  final String materialId;
  final String filePath;
  final DateTime createdAt;
  final int durationSec;
  final String? transcript;
  final double? accuracy;
  const Recording({
    required this.id,
    required this.materialId,
    required this.filePath,
    required this.createdAt,
    required this.durationSec,
    this.transcript,
    this.accuracy,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['material_id'] = Variable<String>(materialId);
    map['file_path'] = Variable<String>(filePath);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['duration_sec'] = Variable<int>(durationSec);
    if (!nullToAbsent || transcript != null) {
      map['transcript'] = Variable<String>(transcript);
    }
    if (!nullToAbsent || accuracy != null) {
      map['accuracy'] = Variable<double>(accuracy);
    }
    return map;
  }

  RecordingsCompanion toCompanion(bool nullToAbsent) {
    return RecordingsCompanion(
      id: Value(id),
      materialId: Value(materialId),
      filePath: Value(filePath),
      createdAt: Value(createdAt),
      durationSec: Value(durationSec),
      transcript: transcript == null && nullToAbsent
          ? const Value.absent()
          : Value(transcript),
      accuracy: accuracy == null && nullToAbsent
          ? const Value.absent()
          : Value(accuracy),
    );
  }

  factory Recording.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Recording(
      id: serializer.fromJson<int>(json['id']),
      materialId: serializer.fromJson<String>(json['materialId']),
      filePath: serializer.fromJson<String>(json['filePath']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      durationSec: serializer.fromJson<int>(json['durationSec']),
      transcript: serializer.fromJson<String?>(json['transcript']),
      accuracy: serializer.fromJson<double?>(json['accuracy']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'materialId': serializer.toJson<String>(materialId),
      'filePath': serializer.toJson<String>(filePath),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'durationSec': serializer.toJson<int>(durationSec),
      'transcript': serializer.toJson<String?>(transcript),
      'accuracy': serializer.toJson<double?>(accuracy),
    };
  }

  Recording copyWith({
    int? id,
    String? materialId,
    String? filePath,
    DateTime? createdAt,
    int? durationSec,
    Value<String?> transcript = const Value.absent(),
    Value<double?> accuracy = const Value.absent(),
  }) => Recording(
    id: id ?? this.id,
    materialId: materialId ?? this.materialId,
    filePath: filePath ?? this.filePath,
    createdAt: createdAt ?? this.createdAt,
    durationSec: durationSec ?? this.durationSec,
    transcript: transcript.present ? transcript.value : this.transcript,
    accuracy: accuracy.present ? accuracy.value : this.accuracy,
  );
  Recording copyWithCompanion(RecordingsCompanion data) {
    return Recording(
      id: data.id.present ? data.id.value : this.id,
      materialId: data.materialId.present
          ? data.materialId.value
          : this.materialId,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      durationSec: data.durationSec.present
          ? data.durationSec.value
          : this.durationSec,
      transcript: data.transcript.present
          ? data.transcript.value
          : this.transcript,
      accuracy: data.accuracy.present ? data.accuracy.value : this.accuracy,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Recording(')
          ..write('id: $id, ')
          ..write('materialId: $materialId, ')
          ..write('filePath: $filePath, ')
          ..write('createdAt: $createdAt, ')
          ..write('durationSec: $durationSec, ')
          ..write('transcript: $transcript, ')
          ..write('accuracy: $accuracy')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    materialId,
    filePath,
    createdAt,
    durationSec,
    transcript,
    accuracy,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Recording &&
          other.id == this.id &&
          other.materialId == this.materialId &&
          other.filePath == this.filePath &&
          other.createdAt == this.createdAt &&
          other.durationSec == this.durationSec &&
          other.transcript == this.transcript &&
          other.accuracy == this.accuracy);
}

class RecordingsCompanion extends UpdateCompanion<Recording> {
  final Value<int> id;
  final Value<String> materialId;
  final Value<String> filePath;
  final Value<DateTime> createdAt;
  final Value<int> durationSec;
  final Value<String?> transcript;
  final Value<double?> accuracy;
  const RecordingsCompanion({
    this.id = const Value.absent(),
    this.materialId = const Value.absent(),
    this.filePath = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.transcript = const Value.absent(),
    this.accuracy = const Value.absent(),
  });
  RecordingsCompanion.insert({
    this.id = const Value.absent(),
    required String materialId,
    required String filePath,
    required DateTime createdAt,
    required int durationSec,
    this.transcript = const Value.absent(),
    this.accuracy = const Value.absent(),
  }) : materialId = Value(materialId),
       filePath = Value(filePath),
       createdAt = Value(createdAt),
       durationSec = Value(durationSec);
  static Insertable<Recording> custom({
    Expression<int>? id,
    Expression<String>? materialId,
    Expression<String>? filePath,
    Expression<DateTime>? createdAt,
    Expression<int>? durationSec,
    Expression<String>? transcript,
    Expression<double>? accuracy,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (materialId != null) 'material_id': materialId,
      if (filePath != null) 'file_path': filePath,
      if (createdAt != null) 'created_at': createdAt,
      if (durationSec != null) 'duration_sec': durationSec,
      if (transcript != null) 'transcript': transcript,
      if (accuracy != null) 'accuracy': accuracy,
    });
  }

  RecordingsCompanion copyWith({
    Value<int>? id,
    Value<String>? materialId,
    Value<String>? filePath,
    Value<DateTime>? createdAt,
    Value<int>? durationSec,
    Value<String?>? transcript,
    Value<double?>? accuracy,
  }) {
    return RecordingsCompanion(
      id: id ?? this.id,
      materialId: materialId ?? this.materialId,
      filePath: filePath ?? this.filePath,
      createdAt: createdAt ?? this.createdAt,
      durationSec: durationSec ?? this.durationSec,
      transcript: transcript ?? this.transcript,
      accuracy: accuracy ?? this.accuracy,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (materialId.present) {
      map['material_id'] = Variable<String>(materialId.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (durationSec.present) {
      map['duration_sec'] = Variable<int>(durationSec.value);
    }
    if (transcript.present) {
      map['transcript'] = Variable<String>(transcript.value);
    }
    if (accuracy.present) {
      map['accuracy'] = Variable<double>(accuracy.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecordingsCompanion(')
          ..write('id: $id, ')
          ..write('materialId: $materialId, ')
          ..write('filePath: $filePath, ')
          ..write('createdAt: $createdAt, ')
          ..write('durationSec: $durationSec, ')
          ..write('transcript: $transcript, ')
          ..write('accuracy: $accuracy')
          ..write(')'))
        .toString();
  }
}

class $DailyStateTable extends DailyState
    with TableInfo<$DailyStateTable, DailyStateData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyStateTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<int> day = GeneratedColumn<int>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _doneMeta = const VerificationMeta('done');
  @override
  late final GeneratedColumn<bool> done = GeneratedColumn<bool>(
    'done',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("done" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [day, done];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_state';
  @override
  VerificationContext validateIntegrity(
    Insertable<DailyStateData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    }
    if (data.containsKey('done')) {
      context.handle(
        _doneMeta,
        done.isAcceptableOrUnknown(data['done']!, _doneMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {day};
  @override
  DailyStateData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyStateData(
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}day'],
      )!,
      done: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}done'],
      )!,
    );
  }

  @override
  $DailyStateTable createAlias(String alias) {
    return $DailyStateTable(attachedDatabase, alias);
  }
}

class DailyStateData extends DataClass implements Insertable<DailyStateData> {
  final int day;
  final bool done;
  const DailyStateData({required this.day, required this.done});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['day'] = Variable<int>(day);
    map['done'] = Variable<bool>(done);
    return map;
  }

  DailyStateCompanion toCompanion(bool nullToAbsent) {
    return DailyStateCompanion(day: Value(day), done: Value(done));
  }

  factory DailyStateData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyStateData(
      day: serializer.fromJson<int>(json['day']),
      done: serializer.fromJson<bool>(json['done']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'day': serializer.toJson<int>(day),
      'done': serializer.toJson<bool>(done),
    };
  }

  DailyStateData copyWith({int? day, bool? done}) =>
      DailyStateData(day: day ?? this.day, done: done ?? this.done);
  DailyStateData copyWithCompanion(DailyStateCompanion data) {
    return DailyStateData(
      day: data.day.present ? data.day.value : this.day,
      done: data.done.present ? data.done.value : this.done,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyStateData(')
          ..write('day: $day, ')
          ..write('done: $done')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(day, done);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyStateData &&
          other.day == this.day &&
          other.done == this.done);
}

class DailyStateCompanion extends UpdateCompanion<DailyStateData> {
  final Value<int> day;
  final Value<bool> done;
  const DailyStateCompanion({
    this.day = const Value.absent(),
    this.done = const Value.absent(),
  });
  DailyStateCompanion.insert({
    this.day = const Value.absent(),
    this.done = const Value.absent(),
  });
  static Insertable<DailyStateData> custom({
    Expression<int>? day,
    Expression<bool>? done,
  }) {
    return RawValuesInsertable({
      if (day != null) 'day': day,
      if (done != null) 'done': done,
    });
  }

  DailyStateCompanion copyWith({Value<int>? day, Value<bool>? done}) {
    return DailyStateCompanion(day: day ?? this.day, done: done ?? this.done);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (day.present) {
      map['day'] = Variable<int>(day.value);
    }
    if (done.present) {
      map['done'] = Variable<bool>(done.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DailyStateCompanion(')
          ..write('day: $day, ')
          ..write('done: $done')
          ..write(')'))
        .toString();
  }
}

class $MaterialStatsTable extends MaterialStats
    with TableInfo<$MaterialStatsTable, MaterialStat> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MaterialStatsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _materialIdMeta = const VerificationMeta(
    'materialId',
  );
  @override
  late final GeneratedColumn<String> materialId = GeneratedColumn<String>(
    'material_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _openCountMeta = const VerificationMeta(
    'openCount',
  );
  @override
  late final GeneratedColumn<int> openCount = GeneratedColumn<int>(
    'open_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastOpenedAtMeta = const VerificationMeta(
    'lastOpenedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastOpenedAt = GeneratedColumn<DateTime>(
    'last_opened_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [materialId, openCount, lastOpenedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'material_stats';
  @override
  VerificationContext validateIntegrity(
    Insertable<MaterialStat> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('material_id')) {
      context.handle(
        _materialIdMeta,
        materialId.isAcceptableOrUnknown(data['material_id']!, _materialIdMeta),
      );
    } else if (isInserting) {
      context.missing(_materialIdMeta);
    }
    if (data.containsKey('open_count')) {
      context.handle(
        _openCountMeta,
        openCount.isAcceptableOrUnknown(data['open_count']!, _openCountMeta),
      );
    }
    if (data.containsKey('last_opened_at')) {
      context.handle(
        _lastOpenedAtMeta,
        lastOpenedAt.isAcceptableOrUnknown(
          data['last_opened_at']!,
          _lastOpenedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastOpenedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {materialId};
  @override
  MaterialStat map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MaterialStat(
      materialId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}material_id'],
      )!,
      openCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}open_count'],
      )!,
      lastOpenedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_opened_at'],
      )!,
    );
  }

  @override
  $MaterialStatsTable createAlias(String alias) {
    return $MaterialStatsTable(attachedDatabase, alias);
  }
}

class MaterialStat extends DataClass implements Insertable<MaterialStat> {
  final String materialId;
  final int openCount;
  final DateTime lastOpenedAt;
  const MaterialStat({
    required this.materialId,
    required this.openCount,
    required this.lastOpenedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['material_id'] = Variable<String>(materialId);
    map['open_count'] = Variable<int>(openCount);
    map['last_opened_at'] = Variable<DateTime>(lastOpenedAt);
    return map;
  }

  MaterialStatsCompanion toCompanion(bool nullToAbsent) {
    return MaterialStatsCompanion(
      materialId: Value(materialId),
      openCount: Value(openCount),
      lastOpenedAt: Value(lastOpenedAt),
    );
  }

  factory MaterialStat.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MaterialStat(
      materialId: serializer.fromJson<String>(json['materialId']),
      openCount: serializer.fromJson<int>(json['openCount']),
      lastOpenedAt: serializer.fromJson<DateTime>(json['lastOpenedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'materialId': serializer.toJson<String>(materialId),
      'openCount': serializer.toJson<int>(openCount),
      'lastOpenedAt': serializer.toJson<DateTime>(lastOpenedAt),
    };
  }

  MaterialStat copyWith({
    String? materialId,
    int? openCount,
    DateTime? lastOpenedAt,
  }) => MaterialStat(
    materialId: materialId ?? this.materialId,
    openCount: openCount ?? this.openCount,
    lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
  );
  MaterialStat copyWithCompanion(MaterialStatsCompanion data) {
    return MaterialStat(
      materialId: data.materialId.present
          ? data.materialId.value
          : this.materialId,
      openCount: data.openCount.present ? data.openCount.value : this.openCount,
      lastOpenedAt: data.lastOpenedAt.present
          ? data.lastOpenedAt.value
          : this.lastOpenedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MaterialStat(')
          ..write('materialId: $materialId, ')
          ..write('openCount: $openCount, ')
          ..write('lastOpenedAt: $lastOpenedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(materialId, openCount, lastOpenedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MaterialStat &&
          other.materialId == this.materialId &&
          other.openCount == this.openCount &&
          other.lastOpenedAt == this.lastOpenedAt);
}

class MaterialStatsCompanion extends UpdateCompanion<MaterialStat> {
  final Value<String> materialId;
  final Value<int> openCount;
  final Value<DateTime> lastOpenedAt;
  final Value<int> rowid;
  const MaterialStatsCompanion({
    this.materialId = const Value.absent(),
    this.openCount = const Value.absent(),
    this.lastOpenedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MaterialStatsCompanion.insert({
    required String materialId,
    this.openCount = const Value.absent(),
    required DateTime lastOpenedAt,
    this.rowid = const Value.absent(),
  }) : materialId = Value(materialId),
       lastOpenedAt = Value(lastOpenedAt);
  static Insertable<MaterialStat> custom({
    Expression<String>? materialId,
    Expression<int>? openCount,
    Expression<DateTime>? lastOpenedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (materialId != null) 'material_id': materialId,
      if (openCount != null) 'open_count': openCount,
      if (lastOpenedAt != null) 'last_opened_at': lastOpenedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MaterialStatsCompanion copyWith({
    Value<String>? materialId,
    Value<int>? openCount,
    Value<DateTime>? lastOpenedAt,
    Value<int>? rowid,
  }) {
    return MaterialStatsCompanion(
      materialId: materialId ?? this.materialId,
      openCount: openCount ?? this.openCount,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (materialId.present) {
      map['material_id'] = Variable<String>(materialId.value);
    }
    if (openCount.present) {
      map['open_count'] = Variable<int>(openCount.value);
    }
    if (lastOpenedAt.present) {
      map['last_opened_at'] = Variable<DateTime>(lastOpenedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MaterialStatsCompanion(')
          ..write('materialId: $materialId, ')
          ..write('openCount: $openCount, ')
          ..write('lastOpenedAt: $lastOpenedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SpeechAttemptsTable extends SpeechAttempts
    with TableInfo<$SpeechAttemptsTable, SpeechAttempt> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SpeechAttemptsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _topicIdMeta = const VerificationMeta(
    'topicId',
  );
  @override
  late final GeneratedColumn<String> topicId = GeneratedColumn<String>(
    'topic_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationSecMeta = const VerificationMeta(
    'durationSec',
  );
  @override
  late final GeneratedColumn<int> durationSec = GeneratedColumn<int>(
    'duration_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transcriptMeta = const VerificationMeta(
    'transcript',
  );
  @override
  late final GeneratedColumn<String> transcript = GeneratedColumn<String>(
    'transcript',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reviewMeta = const VerificationMeta('review');
  @override
  late final GeneratedColumn<String> review = GeneratedColumn<String>(
    'review',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metricsMeta = const VerificationMeta(
    'metrics',
  );
  @override
  late final GeneratedColumn<String> metrics = GeneratedColumn<String>(
    'metrics',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    topicId,
    filePath,
    createdAt,
    durationSec,
    transcript,
    review,
    metrics,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'speech_attempts';
  @override
  VerificationContext validateIntegrity(
    Insertable<SpeechAttempt> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('topic_id')) {
      context.handle(
        _topicIdMeta,
        topicId.isAcceptableOrUnknown(data['topic_id']!, _topicIdMeta),
      );
    } else if (isInserting) {
      context.missing(_topicIdMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('duration_sec')) {
      context.handle(
        _durationSecMeta,
        durationSec.isAcceptableOrUnknown(
          data['duration_sec']!,
          _durationSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_durationSecMeta);
    }
    if (data.containsKey('transcript')) {
      context.handle(
        _transcriptMeta,
        transcript.isAcceptableOrUnknown(data['transcript']!, _transcriptMeta),
      );
    }
    if (data.containsKey('review')) {
      context.handle(
        _reviewMeta,
        review.isAcceptableOrUnknown(data['review']!, _reviewMeta),
      );
    }
    if (data.containsKey('metrics')) {
      context.handle(
        _metricsMeta,
        metrics.isAcceptableOrUnknown(data['metrics']!, _metricsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SpeechAttempt map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SpeechAttempt(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      topicId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}topic_id'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      durationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_sec'],
      )!,
      transcript: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transcript'],
      ),
      review: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}review'],
      ),
      metrics: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metrics'],
      ),
    );
  }

  @override
  $SpeechAttemptsTable createAlias(String alias) {
    return $SpeechAttemptsTable(attachedDatabase, alias);
  }
}

class SpeechAttempt extends DataClass implements Insertable<SpeechAttempt> {
  final int id;
  final String topicId;
  final String filePath;
  final DateTime createdAt;
  final int durationSec;
  final String? transcript;
  final String? review;
  final String? metrics;
  const SpeechAttempt({
    required this.id,
    required this.topicId,
    required this.filePath,
    required this.createdAt,
    required this.durationSec,
    this.transcript,
    this.review,
    this.metrics,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['topic_id'] = Variable<String>(topicId);
    map['file_path'] = Variable<String>(filePath);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['duration_sec'] = Variable<int>(durationSec);
    if (!nullToAbsent || transcript != null) {
      map['transcript'] = Variable<String>(transcript);
    }
    if (!nullToAbsent || review != null) {
      map['review'] = Variable<String>(review);
    }
    if (!nullToAbsent || metrics != null) {
      map['metrics'] = Variable<String>(metrics);
    }
    return map;
  }

  SpeechAttemptsCompanion toCompanion(bool nullToAbsent) {
    return SpeechAttemptsCompanion(
      id: Value(id),
      topicId: Value(topicId),
      filePath: Value(filePath),
      createdAt: Value(createdAt),
      durationSec: Value(durationSec),
      transcript: transcript == null && nullToAbsent
          ? const Value.absent()
          : Value(transcript),
      review: review == null && nullToAbsent
          ? const Value.absent()
          : Value(review),
      metrics: metrics == null && nullToAbsent
          ? const Value.absent()
          : Value(metrics),
    );
  }

  factory SpeechAttempt.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SpeechAttempt(
      id: serializer.fromJson<int>(json['id']),
      topicId: serializer.fromJson<String>(json['topicId']),
      filePath: serializer.fromJson<String>(json['filePath']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      durationSec: serializer.fromJson<int>(json['durationSec']),
      transcript: serializer.fromJson<String?>(json['transcript']),
      review: serializer.fromJson<String?>(json['review']),
      metrics: serializer.fromJson<String?>(json['metrics']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'topicId': serializer.toJson<String>(topicId),
      'filePath': serializer.toJson<String>(filePath),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'durationSec': serializer.toJson<int>(durationSec),
      'transcript': serializer.toJson<String?>(transcript),
      'review': serializer.toJson<String?>(review),
      'metrics': serializer.toJson<String?>(metrics),
    };
  }

  SpeechAttempt copyWith({
    int? id,
    String? topicId,
    String? filePath,
    DateTime? createdAt,
    int? durationSec,
    Value<String?> transcript = const Value.absent(),
    Value<String?> review = const Value.absent(),
    Value<String?> metrics = const Value.absent(),
  }) => SpeechAttempt(
    id: id ?? this.id,
    topicId: topicId ?? this.topicId,
    filePath: filePath ?? this.filePath,
    createdAt: createdAt ?? this.createdAt,
    durationSec: durationSec ?? this.durationSec,
    transcript: transcript.present ? transcript.value : this.transcript,
    review: review.present ? review.value : this.review,
    metrics: metrics.present ? metrics.value : this.metrics,
  );
  SpeechAttempt copyWithCompanion(SpeechAttemptsCompanion data) {
    return SpeechAttempt(
      id: data.id.present ? data.id.value : this.id,
      topicId: data.topicId.present ? data.topicId.value : this.topicId,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      durationSec: data.durationSec.present
          ? data.durationSec.value
          : this.durationSec,
      transcript: data.transcript.present
          ? data.transcript.value
          : this.transcript,
      review: data.review.present ? data.review.value : this.review,
      metrics: data.metrics.present ? data.metrics.value : this.metrics,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SpeechAttempt(')
          ..write('id: $id, ')
          ..write('topicId: $topicId, ')
          ..write('filePath: $filePath, ')
          ..write('createdAt: $createdAt, ')
          ..write('durationSec: $durationSec, ')
          ..write('transcript: $transcript, ')
          ..write('review: $review, ')
          ..write('metrics: $metrics')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    topicId,
    filePath,
    createdAt,
    durationSec,
    transcript,
    review,
    metrics,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SpeechAttempt &&
          other.id == this.id &&
          other.topicId == this.topicId &&
          other.filePath == this.filePath &&
          other.createdAt == this.createdAt &&
          other.durationSec == this.durationSec &&
          other.transcript == this.transcript &&
          other.review == this.review &&
          other.metrics == this.metrics);
}

class SpeechAttemptsCompanion extends UpdateCompanion<SpeechAttempt> {
  final Value<int> id;
  final Value<String> topicId;
  final Value<String> filePath;
  final Value<DateTime> createdAt;
  final Value<int> durationSec;
  final Value<String?> transcript;
  final Value<String?> review;
  final Value<String?> metrics;
  const SpeechAttemptsCompanion({
    this.id = const Value.absent(),
    this.topicId = const Value.absent(),
    this.filePath = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.transcript = const Value.absent(),
    this.review = const Value.absent(),
    this.metrics = const Value.absent(),
  });
  SpeechAttemptsCompanion.insert({
    this.id = const Value.absent(),
    required String topicId,
    required String filePath,
    required DateTime createdAt,
    required int durationSec,
    this.transcript = const Value.absent(),
    this.review = const Value.absent(),
    this.metrics = const Value.absent(),
  }) : topicId = Value(topicId),
       filePath = Value(filePath),
       createdAt = Value(createdAt),
       durationSec = Value(durationSec);
  static Insertable<SpeechAttempt> custom({
    Expression<int>? id,
    Expression<String>? topicId,
    Expression<String>? filePath,
    Expression<DateTime>? createdAt,
    Expression<int>? durationSec,
    Expression<String>? transcript,
    Expression<String>? review,
    Expression<String>? metrics,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (topicId != null) 'topic_id': topicId,
      if (filePath != null) 'file_path': filePath,
      if (createdAt != null) 'created_at': createdAt,
      if (durationSec != null) 'duration_sec': durationSec,
      if (transcript != null) 'transcript': transcript,
      if (review != null) 'review': review,
      if (metrics != null) 'metrics': metrics,
    });
  }

  SpeechAttemptsCompanion copyWith({
    Value<int>? id,
    Value<String>? topicId,
    Value<String>? filePath,
    Value<DateTime>? createdAt,
    Value<int>? durationSec,
    Value<String?>? transcript,
    Value<String?>? review,
    Value<String?>? metrics,
  }) {
    return SpeechAttemptsCompanion(
      id: id ?? this.id,
      topicId: topicId ?? this.topicId,
      filePath: filePath ?? this.filePath,
      createdAt: createdAt ?? this.createdAt,
      durationSec: durationSec ?? this.durationSec,
      transcript: transcript ?? this.transcript,
      review: review ?? this.review,
      metrics: metrics ?? this.metrics,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (topicId.present) {
      map['topic_id'] = Variable<String>(topicId.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (durationSec.present) {
      map['duration_sec'] = Variable<int>(durationSec.value);
    }
    if (transcript.present) {
      map['transcript'] = Variable<String>(transcript.value);
    }
    if (review.present) {
      map['review'] = Variable<String>(review.value);
    }
    if (metrics.present) {
      map['metrics'] = Variable<String>(metrics.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SpeechAttemptsCompanion(')
          ..write('id: $id, ')
          ..write('topicId: $topicId, ')
          ..write('filePath: $filePath, ')
          ..write('createdAt: $createdAt, ')
          ..write('durationSec: $durationSec, ')
          ..write('transcript: $transcript, ')
          ..write('review: $review, ')
          ..write('metrics: $metrics')
          ..write(')'))
        .toString();
  }
}

class $CustomTopicsTable extends CustomTopics
    with TableInfo<$CustomTopicsTable, CustomTopic> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CustomTopicsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeLimitSecMeta = const VerificationMeta(
    'timeLimitSec',
  );
  @override
  late final GeneratedColumn<int> timeLimitSec = GeneratedColumn<int>(
    'time_limit_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hintMeta = const VerificationMeta('hint');
  @override
  late final GeneratedColumn<String> hint = GeneratedColumn<String>(
    'hint',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _primaryDimMeta = const VerificationMeta(
    'primaryDim',
  );
  @override
  late final GeneratedColumn<String> primaryDim = GeneratedColumn<String>(
    'primary_dim',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _subDimsMeta = const VerificationMeta(
    'subDims',
  );
  @override
  late final GeneratedColumn<String> subDims = GeneratedColumn<String>(
    'sub_dims',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    category,
    title,
    timeLimitSec,
    hint,
    createdAt,
    primaryDim,
    subDims,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'custom_topics';
  @override
  VerificationContext validateIntegrity(
    Insertable<CustomTopic> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('time_limit_sec')) {
      context.handle(
        _timeLimitSecMeta,
        timeLimitSec.isAcceptableOrUnknown(
          data['time_limit_sec']!,
          _timeLimitSecMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timeLimitSecMeta);
    }
    if (data.containsKey('hint')) {
      context.handle(
        _hintMeta,
        hint.isAcceptableOrUnknown(data['hint']!, _hintMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('primary_dim')) {
      context.handle(
        _primaryDimMeta,
        primaryDim.isAcceptableOrUnknown(data['primary_dim']!, _primaryDimMeta),
      );
    }
    if (data.containsKey('sub_dims')) {
      context.handle(
        _subDimsMeta,
        subDims.isAcceptableOrUnknown(data['sub_dims']!, _subDimsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CustomTopic map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CustomTopic(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      timeLimitSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time_limit_sec'],
      )!,
      hint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hint'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      primaryDim: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}primary_dim'],
      ),
      subDims: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sub_dims'],
      ),
    );
  }

  @override
  $CustomTopicsTable createAlias(String alias) {
    return $CustomTopicsTable(attachedDatabase, alias);
  }
}

class CustomTopic extends DataClass implements Insertable<CustomTopic> {
  final String id;
  final String category;
  final String title;
  final int timeLimitSec;
  final String? hint;
  final DateTime createdAt;
  final String? primaryDim;
  final String? subDims;
  const CustomTopic({
    required this.id,
    required this.category,
    required this.title,
    required this.timeLimitSec,
    this.hint,
    required this.createdAt,
    this.primaryDim,
    this.subDims,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category'] = Variable<String>(category);
    map['title'] = Variable<String>(title);
    map['time_limit_sec'] = Variable<int>(timeLimitSec);
    if (!nullToAbsent || hint != null) {
      map['hint'] = Variable<String>(hint);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || primaryDim != null) {
      map['primary_dim'] = Variable<String>(primaryDim);
    }
    if (!nullToAbsent || subDims != null) {
      map['sub_dims'] = Variable<String>(subDims);
    }
    return map;
  }

  CustomTopicsCompanion toCompanion(bool nullToAbsent) {
    return CustomTopicsCompanion(
      id: Value(id),
      category: Value(category),
      title: Value(title),
      timeLimitSec: Value(timeLimitSec),
      hint: hint == null && nullToAbsent ? const Value.absent() : Value(hint),
      createdAt: Value(createdAt),
      primaryDim: primaryDim == null && nullToAbsent
          ? const Value.absent()
          : Value(primaryDim),
      subDims: subDims == null && nullToAbsent
          ? const Value.absent()
          : Value(subDims),
    );
  }

  factory CustomTopic.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CustomTopic(
      id: serializer.fromJson<String>(json['id']),
      category: serializer.fromJson<String>(json['category']),
      title: serializer.fromJson<String>(json['title']),
      timeLimitSec: serializer.fromJson<int>(json['timeLimitSec']),
      hint: serializer.fromJson<String?>(json['hint']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      primaryDim: serializer.fromJson<String?>(json['primaryDim']),
      subDims: serializer.fromJson<String?>(json['subDims']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'category': serializer.toJson<String>(category),
      'title': serializer.toJson<String>(title),
      'timeLimitSec': serializer.toJson<int>(timeLimitSec),
      'hint': serializer.toJson<String?>(hint),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'primaryDim': serializer.toJson<String?>(primaryDim),
      'subDims': serializer.toJson<String?>(subDims),
    };
  }

  CustomTopic copyWith({
    String? id,
    String? category,
    String? title,
    int? timeLimitSec,
    Value<String?> hint = const Value.absent(),
    DateTime? createdAt,
    Value<String?> primaryDim = const Value.absent(),
    Value<String?> subDims = const Value.absent(),
  }) => CustomTopic(
    id: id ?? this.id,
    category: category ?? this.category,
    title: title ?? this.title,
    timeLimitSec: timeLimitSec ?? this.timeLimitSec,
    hint: hint.present ? hint.value : this.hint,
    createdAt: createdAt ?? this.createdAt,
    primaryDim: primaryDim.present ? primaryDim.value : this.primaryDim,
    subDims: subDims.present ? subDims.value : this.subDims,
  );
  CustomTopic copyWithCompanion(CustomTopicsCompanion data) {
    return CustomTopic(
      id: data.id.present ? data.id.value : this.id,
      category: data.category.present ? data.category.value : this.category,
      title: data.title.present ? data.title.value : this.title,
      timeLimitSec: data.timeLimitSec.present
          ? data.timeLimitSec.value
          : this.timeLimitSec,
      hint: data.hint.present ? data.hint.value : this.hint,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      primaryDim: data.primaryDim.present
          ? data.primaryDim.value
          : this.primaryDim,
      subDims: data.subDims.present ? data.subDims.value : this.subDims,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CustomTopic(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('title: $title, ')
          ..write('timeLimitSec: $timeLimitSec, ')
          ..write('hint: $hint, ')
          ..write('createdAt: $createdAt, ')
          ..write('primaryDim: $primaryDim, ')
          ..write('subDims: $subDims')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    category,
    title,
    timeLimitSec,
    hint,
    createdAt,
    primaryDim,
    subDims,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CustomTopic &&
          other.id == this.id &&
          other.category == this.category &&
          other.title == this.title &&
          other.timeLimitSec == this.timeLimitSec &&
          other.hint == this.hint &&
          other.createdAt == this.createdAt &&
          other.primaryDim == this.primaryDim &&
          other.subDims == this.subDims);
}

class CustomTopicsCompanion extends UpdateCompanion<CustomTopic> {
  final Value<String> id;
  final Value<String> category;
  final Value<String> title;
  final Value<int> timeLimitSec;
  final Value<String?> hint;
  final Value<DateTime> createdAt;
  final Value<String?> primaryDim;
  final Value<String?> subDims;
  final Value<int> rowid;
  const CustomTopicsCompanion({
    this.id = const Value.absent(),
    this.category = const Value.absent(),
    this.title = const Value.absent(),
    this.timeLimitSec = const Value.absent(),
    this.hint = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.primaryDim = const Value.absent(),
    this.subDims = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CustomTopicsCompanion.insert({
    required String id,
    required String category,
    required String title,
    required int timeLimitSec,
    this.hint = const Value.absent(),
    required DateTime createdAt,
    this.primaryDim = const Value.absent(),
    this.subDims = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       category = Value(category),
       title = Value(title),
       timeLimitSec = Value(timeLimitSec),
       createdAt = Value(createdAt);
  static Insertable<CustomTopic> custom({
    Expression<String>? id,
    Expression<String>? category,
    Expression<String>? title,
    Expression<int>? timeLimitSec,
    Expression<String>? hint,
    Expression<DateTime>? createdAt,
    Expression<String>? primaryDim,
    Expression<String>? subDims,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (category != null) 'category': category,
      if (title != null) 'title': title,
      if (timeLimitSec != null) 'time_limit_sec': timeLimitSec,
      if (hint != null) 'hint': hint,
      if (createdAt != null) 'created_at': createdAt,
      if (primaryDim != null) 'primary_dim': primaryDim,
      if (subDims != null) 'sub_dims': subDims,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CustomTopicsCompanion copyWith({
    Value<String>? id,
    Value<String>? category,
    Value<String>? title,
    Value<int>? timeLimitSec,
    Value<String?>? hint,
    Value<DateTime>? createdAt,
    Value<String?>? primaryDim,
    Value<String?>? subDims,
    Value<int>? rowid,
  }) {
    return CustomTopicsCompanion(
      id: id ?? this.id,
      category: category ?? this.category,
      title: title ?? this.title,
      timeLimitSec: timeLimitSec ?? this.timeLimitSec,
      hint: hint ?? this.hint,
      createdAt: createdAt ?? this.createdAt,
      primaryDim: primaryDim ?? this.primaryDim,
      subDims: subDims ?? this.subDims,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (timeLimitSec.present) {
      map['time_limit_sec'] = Variable<int>(timeLimitSec.value);
    }
    if (hint.present) {
      map['hint'] = Variable<String>(hint.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (primaryDim.present) {
      map['primary_dim'] = Variable<String>(primaryDim.value);
    }
    if (subDims.present) {
      map['sub_dims'] = Variable<String>(subDims.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CustomTopicsCompanion(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('title: $title, ')
          ..write('timeLimitSec: $timeLimitSec, ')
          ..write('hint: $hint, ')
          ..write('createdAt: $createdAt, ')
          ..write('primaryDim: $primaryDim, ')
          ..write('subDims: $subDims, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDb extends GeneratedDatabase {
  _$AppDb(QueryExecutor e) : super(e);
  $AppDbManager get managers => $AppDbManager(this);
  late final $RecordingsTable recordings = $RecordingsTable(this);
  late final $DailyStateTable dailyState = $DailyStateTable(this);
  late final $MaterialStatsTable materialStats = $MaterialStatsTable(this);
  late final $SpeechAttemptsTable speechAttempts = $SpeechAttemptsTable(this);
  late final $CustomTopicsTable customTopics = $CustomTopicsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    recordings,
    dailyState,
    materialStats,
    speechAttempts,
    customTopics,
  ];
}

typedef $$RecordingsTableCreateCompanionBuilder = RecordingsCompanion Function({
  Value<int> id,
  required String materialId,
  required String filePath,
  required DateTime createdAt,
  required int durationSec,
  Value<String?> transcript,
  Value<double?> accuracy,
});
typedef $$RecordingsTableUpdateCompanionBuilder = RecordingsCompanion Function({
  Value<int> id,
  Value<String> materialId,
  Value<String> filePath,
  Value<DateTime> createdAt,
  Value<int> durationSec,
  Value<String?> transcript,
  Value<double?> accuracy,
});

class $$RecordingsTableFilterComposer
    extends Composer<_$AppDb, $RecordingsTable> {
  $$RecordingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get materialId => $composableBuilder(
    column: $table.materialId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecordingsTableOrderingComposer
    extends Composer<_$AppDb, $RecordingsTable> {
  $$RecordingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get materialId => $composableBuilder(
    column: $table.materialId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get accuracy => $composableBuilder(
    column: $table.accuracy,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecordingsTableAnnotationComposer
    extends Composer<_$AppDb, $RecordingsTable> {
  $$RecordingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get materialId => $composableBuilder(
    column: $table.materialId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => column,
  );

  GeneratedColumn<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => column,
  );

  GeneratedColumn<double> get accuracy =>
      $composableBuilder(column: $table.accuracy, builder: (column) => column);
}

class $$RecordingsTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $RecordingsTable,
          Recording,
          $$RecordingsTableFilterComposer,
          $$RecordingsTableOrderingComposer,
          $$RecordingsTableAnnotationComposer,
          $$RecordingsTableCreateCompanionBuilder,
          $$RecordingsTableUpdateCompanionBuilder,
          (Recording, BaseReferences<_$AppDb, $RecordingsTable, Recording>),
          Recording,
          PrefetchHooks Function()
        > {
  $$RecordingsTableTableManager(_$AppDb db, $RecordingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecordingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecordingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecordingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> materialId = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> durationSec = const Value.absent(),
                Value<String?> transcript = const Value.absent(),
                Value<double?> accuracy = const Value.absent(),
              }) => RecordingsCompanion(
                id: id,
                materialId: materialId,
                filePath: filePath,
                createdAt: createdAt,
                durationSec: durationSec,
                transcript: transcript,
                accuracy: accuracy,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String materialId,
                required String filePath,
                required DateTime createdAt,
                required int durationSec,
                Value<String?> transcript = const Value.absent(),
                Value<double?> accuracy = const Value.absent(),
              }) => RecordingsCompanion.insert(
                id: id,
                materialId: materialId,
                filePath: filePath,
                createdAt: createdAt,
                durationSec: durationSec,
                transcript: transcript,
                accuracy: accuracy,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecordingsTable, Recording>(table),
                  BaseReferences<_$AppDb, $RecordingsTable, Recording>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecordingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $RecordingsTable,
      Recording,
      $$RecordingsTableFilterComposer,
      $$RecordingsTableOrderingComposer,
      $$RecordingsTableAnnotationComposer,
      $$RecordingsTableCreateCompanionBuilder,
      $$RecordingsTableUpdateCompanionBuilder,
      (Recording, BaseReferences<_$AppDb, $RecordingsTable, Recording>),
      Recording,
      PrefetchHooks Function()
    >;
typedef $$DailyStateTableCreateCompanionBuilder = DailyStateCompanion Function({
  Value<int> day,
  Value<bool> done,
});
typedef $$DailyStateTableUpdateCompanionBuilder = DailyStateCompanion Function({
  Value<int> day,
  Value<bool> done,
});

class $$DailyStateTableFilterComposer
    extends Composer<_$AppDb, $DailyStateTable> {
  $$DailyStateTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DailyStateTableOrderingComposer
    extends Composer<_$AppDb, $DailyStateTable> {
  $$DailyStateTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DailyStateTableAnnotationComposer
    extends Composer<_$AppDb, $DailyStateTable> {
  $$DailyStateTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<bool> get done =>
      $composableBuilder(column: $table.done, builder: (column) => column);
}

class $$DailyStateTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $DailyStateTable,
          DailyStateData,
          $$DailyStateTableFilterComposer,
          $$DailyStateTableOrderingComposer,
          $$DailyStateTableAnnotationComposer,
          $$DailyStateTableCreateCompanionBuilder,
          $$DailyStateTableUpdateCompanionBuilder,
          (
            DailyStateData,
            BaseReferences<_$AppDb, $DailyStateTable, DailyStateData>,
          ),
          DailyStateData,
          PrefetchHooks Function()
        > {
  $$DailyStateTableTableManager(_$AppDb db, $DailyStateTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DailyStateTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DailyStateTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DailyStateTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> day = const Value.absent(),
            Value<bool> done = const Value.absent(),
          }) => DailyStateCompanion(day: day, done: done),
          createCompanionCallback: ({
            Value<int> day = const Value.absent(),
            Value<bool> done = const Value.absent(),
          }) => DailyStateCompanion.insert(day: day, done: done),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DailyStateTable, DailyStateData>(table),
                  BaseReferences<_$AppDb, $DailyStateTable, DailyStateData>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DailyStateTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $DailyStateTable,
      DailyStateData,
      $$DailyStateTableFilterComposer,
      $$DailyStateTableOrderingComposer,
      $$DailyStateTableAnnotationComposer,
      $$DailyStateTableCreateCompanionBuilder,
      $$DailyStateTableUpdateCompanionBuilder,
      (
        DailyStateData,
        BaseReferences<_$AppDb, $DailyStateTable, DailyStateData>,
      ),
      DailyStateData,
      PrefetchHooks Function()
    >;
typedef $$MaterialStatsTableCreateCompanionBuilder =
    MaterialStatsCompanion Function({
      required String materialId,
      Value<int> openCount,
      required DateTime lastOpenedAt,
      Value<int> rowid,
    });
typedef $$MaterialStatsTableUpdateCompanionBuilder =
    MaterialStatsCompanion Function({
      Value<String> materialId,
      Value<int> openCount,
      Value<DateTime> lastOpenedAt,
      Value<int> rowid,
    });

class $$MaterialStatsTableFilterComposer
    extends Composer<_$AppDb, $MaterialStatsTable> {
  $$MaterialStatsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get materialId => $composableBuilder(
    column: $table.materialId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get openCount => $composableBuilder(
    column: $table.openCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastOpenedAt => $composableBuilder(
    column: $table.lastOpenedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MaterialStatsTableOrderingComposer
    extends Composer<_$AppDb, $MaterialStatsTable> {
  $$MaterialStatsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get materialId => $composableBuilder(
    column: $table.materialId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get openCount => $composableBuilder(
    column: $table.openCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastOpenedAt => $composableBuilder(
    column: $table.lastOpenedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MaterialStatsTableAnnotationComposer
    extends Composer<_$AppDb, $MaterialStatsTable> {
  $$MaterialStatsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get materialId => $composableBuilder(
    column: $table.materialId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get openCount =>
      $composableBuilder(column: $table.openCount, builder: (column) => column);

  GeneratedColumn<DateTime> get lastOpenedAt => $composableBuilder(
    column: $table.lastOpenedAt,
    builder: (column) => column,
  );
}

class $$MaterialStatsTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $MaterialStatsTable,
          MaterialStat,
          $$MaterialStatsTableFilterComposer,
          $$MaterialStatsTableOrderingComposer,
          $$MaterialStatsTableAnnotationComposer,
          $$MaterialStatsTableCreateCompanionBuilder,
          $$MaterialStatsTableUpdateCompanionBuilder,
          (
            MaterialStat,
            BaseReferences<_$AppDb, $MaterialStatsTable, MaterialStat>,
          ),
          MaterialStat,
          PrefetchHooks Function()
        > {
  $$MaterialStatsTableTableManager(_$AppDb db, $MaterialStatsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MaterialStatsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MaterialStatsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MaterialStatsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> materialId = const Value.absent(),
                Value<int> openCount = const Value.absent(),
                Value<DateTime> lastOpenedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MaterialStatsCompanion(
                materialId: materialId,
                openCount: openCount,
                lastOpenedAt: lastOpenedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String materialId,
                Value<int> openCount = const Value.absent(),
                required DateTime lastOpenedAt,
                Value<int> rowid = const Value.absent(),
              }) => MaterialStatsCompanion.insert(
                materialId: materialId,
                openCount: openCount,
                lastOpenedAt: lastOpenedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MaterialStatsTable, MaterialStat>(table),
                  BaseReferences<_$AppDb, $MaterialStatsTable, MaterialStat>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MaterialStatsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $MaterialStatsTable,
      MaterialStat,
      $$MaterialStatsTableFilterComposer,
      $$MaterialStatsTableOrderingComposer,
      $$MaterialStatsTableAnnotationComposer,
      $$MaterialStatsTableCreateCompanionBuilder,
      $$MaterialStatsTableUpdateCompanionBuilder,
      (
        MaterialStat,
        BaseReferences<_$AppDb, $MaterialStatsTable, MaterialStat>,
      ),
      MaterialStat,
      PrefetchHooks Function()
    >;
typedef $$SpeechAttemptsTableCreateCompanionBuilder =
    SpeechAttemptsCompanion Function({
      Value<int> id,
      required String topicId,
      required String filePath,
      required DateTime createdAt,
      required int durationSec,
      Value<String?> transcript,
      Value<String?> review,
      Value<String?> metrics,
    });
typedef $$SpeechAttemptsTableUpdateCompanionBuilder =
    SpeechAttemptsCompanion Function({
      Value<int> id,
      Value<String> topicId,
      Value<String> filePath,
      Value<DateTime> createdAt,
      Value<int> durationSec,
      Value<String?> transcript,
      Value<String?> review,
      Value<String?> metrics,
    });

class $$SpeechAttemptsTableFilterComposer
    extends Composer<_$AppDb, $SpeechAttemptsTable> {
  $$SpeechAttemptsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get topicId => $composableBuilder(
    column: $table.topicId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get review => $composableBuilder(
    column: $table.review,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metrics => $composableBuilder(
    column: $table.metrics,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SpeechAttemptsTableOrderingComposer
    extends Composer<_$AppDb, $SpeechAttemptsTable> {
  $$SpeechAttemptsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get topicId => $composableBuilder(
    column: $table.topicId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get review => $composableBuilder(
    column: $table.review,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metrics => $composableBuilder(
    column: $table.metrics,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SpeechAttemptsTableAnnotationComposer
    extends Composer<_$AppDb, $SpeechAttemptsTable> {
  $$SpeechAttemptsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get topicId =>
      $composableBuilder(column: $table.topicId, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => column,
  );

  GeneratedColumn<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => column,
  );

  GeneratedColumn<String> get review =>
      $composableBuilder(column: $table.review, builder: (column) => column);

  GeneratedColumn<String> get metrics =>
      $composableBuilder(column: $table.metrics, builder: (column) => column);
}

class $$SpeechAttemptsTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $SpeechAttemptsTable,
          SpeechAttempt,
          $$SpeechAttemptsTableFilterComposer,
          $$SpeechAttemptsTableOrderingComposer,
          $$SpeechAttemptsTableAnnotationComposer,
          $$SpeechAttemptsTableCreateCompanionBuilder,
          $$SpeechAttemptsTableUpdateCompanionBuilder,
          (
            SpeechAttempt,
            BaseReferences<_$AppDb, $SpeechAttemptsTable, SpeechAttempt>,
          ),
          SpeechAttempt,
          PrefetchHooks Function()
        > {
  $$SpeechAttemptsTableTableManager(_$AppDb db, $SpeechAttemptsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SpeechAttemptsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SpeechAttemptsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SpeechAttemptsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> topicId = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> durationSec = const Value.absent(),
                Value<String?> transcript = const Value.absent(),
                Value<String?> review = const Value.absent(),
                Value<String?> metrics = const Value.absent(),
              }) => SpeechAttemptsCompanion(
                id: id,
                topicId: topicId,
                filePath: filePath,
                createdAt: createdAt,
                durationSec: durationSec,
                transcript: transcript,
                review: review,
                metrics: metrics,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String topicId,
                required String filePath,
                required DateTime createdAt,
                required int durationSec,
                Value<String?> transcript = const Value.absent(),
                Value<String?> review = const Value.absent(),
                Value<String?> metrics = const Value.absent(),
              }) => SpeechAttemptsCompanion.insert(
                id: id,
                topicId: topicId,
                filePath: filePath,
                createdAt: createdAt,
                durationSec: durationSec,
                transcript: transcript,
                review: review,
                metrics: metrics,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SpeechAttemptsTable, SpeechAttempt>(table),
                  BaseReferences<_$AppDb, $SpeechAttemptsTable, SpeechAttempt>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SpeechAttemptsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $SpeechAttemptsTable,
      SpeechAttempt,
      $$SpeechAttemptsTableFilterComposer,
      $$SpeechAttemptsTableOrderingComposer,
      $$SpeechAttemptsTableAnnotationComposer,
      $$SpeechAttemptsTableCreateCompanionBuilder,
      $$SpeechAttemptsTableUpdateCompanionBuilder,
      (
        SpeechAttempt,
        BaseReferences<_$AppDb, $SpeechAttemptsTable, SpeechAttempt>,
      ),
      SpeechAttempt,
      PrefetchHooks Function()
    >;
typedef $$CustomTopicsTableCreateCompanionBuilder =
    CustomTopicsCompanion Function({
      required String id,
      required String category,
      required String title,
      required int timeLimitSec,
      Value<String?> hint,
      required DateTime createdAt,
      Value<String?> primaryDim,
      Value<String?> subDims,
      Value<int> rowid,
    });
typedef $$CustomTopicsTableUpdateCompanionBuilder =
    CustomTopicsCompanion Function({
      Value<String> id,
      Value<String> category,
      Value<String> title,
      Value<int> timeLimitSec,
      Value<String?> hint,
      Value<DateTime> createdAt,
      Value<String?> primaryDim,
      Value<String?> subDims,
      Value<int> rowid,
    });

class $$CustomTopicsTableFilterComposer
    extends Composer<_$AppDb, $CustomTopicsTable> {
  $$CustomTopicsTableFilterComposer({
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

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timeLimitSec => $composableBuilder(
    column: $table.timeLimitSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hint => $composableBuilder(
    column: $table.hint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get primaryDim => $composableBuilder(
    column: $table.primaryDim,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subDims => $composableBuilder(
    column: $table.subDims,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CustomTopicsTableOrderingComposer
    extends Composer<_$AppDb, $CustomTopicsTable> {
  $$CustomTopicsTableOrderingComposer({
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

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeLimitSec => $composableBuilder(
    column: $table.timeLimitSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hint => $composableBuilder(
    column: $table.hint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get primaryDim => $composableBuilder(
    column: $table.primaryDim,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subDims => $composableBuilder(
    column: $table.subDims,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CustomTopicsTableAnnotationComposer
    extends Composer<_$AppDb, $CustomTopicsTable> {
  $$CustomTopicsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get timeLimitSec => $composableBuilder(
    column: $table.timeLimitSec,
    builder: (column) => column,
  );

  GeneratedColumn<String> get hint =>
      $composableBuilder(column: $table.hint, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get primaryDim => $composableBuilder(
    column: $table.primaryDim,
    builder: (column) => column,
  );

  GeneratedColumn<String> get subDims =>
      $composableBuilder(column: $table.subDims, builder: (column) => column);
}

class $$CustomTopicsTableTableManager
    extends
        RootTableManager<
          _$AppDb,
          $CustomTopicsTable,
          CustomTopic,
          $$CustomTopicsTableFilterComposer,
          $$CustomTopicsTableOrderingComposer,
          $$CustomTopicsTableAnnotationComposer,
          $$CustomTopicsTableCreateCompanionBuilder,
          $$CustomTopicsTableUpdateCompanionBuilder,
          (
            CustomTopic,
            BaseReferences<_$AppDb, $CustomTopicsTable, CustomTopic>,
          ),
          CustomTopic,
          PrefetchHooks Function()
        > {
  $$CustomTopicsTableTableManager(_$AppDb db, $CustomTopicsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CustomTopicsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CustomTopicsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CustomTopicsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int> timeLimitSec = const Value.absent(),
                Value<String?> hint = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String?> primaryDim = const Value.absent(),
                Value<String?> subDims = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomTopicsCompanion(
                id: id,
                category: category,
                title: title,
                timeLimitSec: timeLimitSec,
                hint: hint,
                createdAt: createdAt,
                primaryDim: primaryDim,
                subDims: subDims,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String category,
                required String title,
                required int timeLimitSec,
                Value<String?> hint = const Value.absent(),
                required DateTime createdAt,
                Value<String?> primaryDim = const Value.absent(),
                Value<String?> subDims = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CustomTopicsCompanion.insert(
                id: id,
                category: category,
                title: title,
                timeLimitSec: timeLimitSec,
                hint: hint,
                createdAt: createdAt,
                primaryDim: primaryDim,
                subDims: subDims,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CustomTopicsTable, CustomTopic>(table),
                  BaseReferences<_$AppDb, $CustomTopicsTable, CustomTopic>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CustomTopicsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDb,
      $CustomTopicsTable,
      CustomTopic,
      $$CustomTopicsTableFilterComposer,
      $$CustomTopicsTableOrderingComposer,
      $$CustomTopicsTableAnnotationComposer,
      $$CustomTopicsTableCreateCompanionBuilder,
      $$CustomTopicsTableUpdateCompanionBuilder,
      (CustomTopic, BaseReferences<_$AppDb, $CustomTopicsTable, CustomTopic>),
      CustomTopic,
      PrefetchHooks Function()
    >;

class $AppDbManager {
  final _$AppDb _db;
  $AppDbManager(this._db);
  $$RecordingsTableTableManager get recordings =>
      $$RecordingsTableTableManager(_db, _db.recordings);
  $$DailyStateTableTableManager get dailyState =>
      $$DailyStateTableTableManager(_db, _db.dailyState);
  $$MaterialStatsTableTableManager get materialStats =>
      $$MaterialStatsTableTableManager(_db, _db.materialStats);
  $$SpeechAttemptsTableTableManager get speechAttempts =>
      $$SpeechAttemptsTableTableManager(_db, _db.speechAttempts);
  $$CustomTopicsTableTableManager get customTopics =>
      $$CustomTopicsTableTableManager(_db, _db.customTopics);
}
