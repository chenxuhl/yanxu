import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

part 'db.g.dart';

/// 录音记录表。
class Recordings extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get materialId => text()();
  TextColumn get filePath => text()();
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get durationSec => integer()();
}

/// 打卡状态表（每日推荐指针 + streak）。
class DailyState extends Table {
  IntColumn get day => integer()(); // yyyyMMdd，主键
  BoolColumn get done => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {day};
}

@DriftDatabase(tables: [Recordings, DailyState])
class AppDb extends _$AppDb {
  AppDb([QueryExecutor? executor]) : super(executor ?? _open());

  @override
  int get schemaVersion => 1;

  Future<void> addRecording(
      String materialId, String filePath, int durationSec) async {
    await into(recordings).insert(RecordingsCompanion.insert(
      materialId: materialId,
      filePath: filePath,
      createdAt: DateTime.now(),
      durationSec: durationSec,
    ));
    await _markTodayDone();
  }

  Future<void> _markTodayDone() async {
    final now = DateTime.now();
    final day = now.year * 10000 + now.month * 100 + now.day;
    final exist = await (select(dailyState)..where((d) => d.day.equals(day)))
        .getSingleOrNull();
    if (exist == null) {
      await into(dailyState)
          .insert(DailyStateCompanion.insert(day: Value(day), done: const Value(true)));
    } else if (!exist.done) {
      await (update(dailyState)..where((d) => d.day.equals(day)))
          .write(const DailyStateCompanion(done: Value(true)));
    }
  }

  /// 连续打卡天数：从今天（或昨天，若今天未读）往前连续计数。
  Future<int> streak() async {
    final rows = await select(dailyState).get();
    final days = rows.where((r) => r.done).map((r) => r.day).toSet();
    var count = 0;
    var cursor = DateTime.now();
    // 今天未读不归零，从昨天起算
    if (!days.contains(_key(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (days.contains(_key(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  int _key(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  Future<List<Recording>> recordingsOf(String materialId) {
    // ponytail: 按 id 倒序（autoIncrement 天然时序），createdAt 秒级精度在同秒录音时不可靠
    return (select(recordings)
          ..where((r) => r.materialId.equals(materialId))
          ..orderBy([(r) => OrderingTerm.desc(r.id)]))
        .get();
  }

  Future<Recording?> lastRecording() {
    return (select(recordings)
          ..orderBy([(r) => OrderingTerm.desc(r.id)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> deleteRecording(int id) =>
      (delete(recordings)..where((r) => r.id.equals(id))).go();
}

LazyDatabase _open() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'yanxu.db'));
    return NativeDatabase.createInBackground(file);
  });
}
