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
  TextColumn get transcript => text().nullable()(); // v7：跟读转写回填
  RealColumn get accuracy => real().nullable()(); // v7：吐字近似分 0-10
}

/// 打卡状态表（每日推荐指针 + streak）。
class DailyState extends Table {
  IntColumn get day => integer()(); // yyyyMMdd，主键
  BoolColumn get done => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {day};
}

/// 素材打开统计表（首页按点击频率排序用）。
class MaterialStats extends Table {
  TextColumn get materialId => text()();
  IntColumn get openCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get lastOpenedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {materialId};
}

/// 即兴阐述尝试表：一次话题训练的录音/转写/评审全记录。
class SpeechAttempts extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get topicId => text()();
  TextColumn get filePath => text()(); // 存文件名，播放时按文档目录拼回（v2 惯例）
  DateTimeColumn get createdAt => dateTime()();
  IntColumn get durationSec => integer()();
  TextColumn get transcript => text().nullable()(); // 转写成功后回填
  TextColumn get review => text().nullable()(); // 评审 JSON，成功后回填
  TextColumn get metrics => text().nullable()(); // v6：流畅度测量 JSON（fluency_meter）
}

/// 用户生成话题表（App 内 LLM 生成，schema v4；v5 加题目标签）。与打包静态题库合并展示。
class CustomTopics extends Table {
  TextColumn get id => text()(); // 生成时即唯一（gen-<类别>-<时间戳>）
  TextColumn get category => text()();
  TextColumn get title => text()();
  IntColumn get timeLimitSec => integer()();
  TextColumn get hint => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  // 题目标签（GLOSSARY）：主练板块 + 次练板块（逗号分隔）；老行 null = 未打标不进处方
  TextColumn get primaryDim => text().nullable()();
  TextColumn get subDims => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [
  Recordings,
  DailyState,
  MaterialStats,
  SpeechAttempts,
  CustomTopics
])
class AppDb extends _$AppDb {
  /// 时钟注入：streak/打卡的跨天逻辑可用假日期测（生产默认墙钟）。
  final DateTime Function() _now;
  AppDb([QueryExecutor? executor, DateTime Function()? clock])
      : _now = clock ?? DateTime.now,
        super(executor ?? _open());

  DateTime now() => _now();

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            // v2 新增：素材点击统计表
            await m.createTable(materialStats);
            // v2 新增：录音路径改存文件名。旧版存绝对路径，升级后安装容器
            // 路径可能变化（iOS 必变），绝对路径会让历史录音打不开；
            // 播放时用文档目录重新拼回即可。
            final rows = await select(recordings).get();
            for (final r in rows) {
              final name = p.basename(r.filePath);
              if (name != r.filePath) {
                await (update(recordings)
                      ..where((rec) => rec.id.equals(r.id)))
                    .write(
                        RecordingsCompanion(filePath: Value(name)));
              }
            }
          }
          if (from < 3) {
            // v3 新增：即兴阐述尝试表（createTable 建出的已是 v6 全量
            // schema 含 metrics，因此 else-if：仅 v3~v5 库补列）
            await m.createTable(speechAttempts);
          } else if (from < 6) {
            // v6 新增：流畅度测量列（可空，老数据不动）
            await m.addColumn(speechAttempts, speechAttempts.metrics);
          }
          if (from < 4) {
            // v4 新增：用户生成话题表（从更老版本直升时 createTable 建出的
            // 已是 v5 全量 schema，含标签列，不能再 addColumn）
            await m.createTable(customTopics);
          } else if (from < 5) {
            // v5 新增：题目标签两列（可空，老数据不动）——仅 v4 库需要补列
            await m.addColumn(customTopics, customTopics.primaryDim);
            await m.addColumn(customTopics, customTopics.subDims);
          }
          if (from < 7) {
            // v7 新增：跟读转写 + 吐字近似分（可空，老数据不动；
            // recordings 表自 v1 就存在，所有升级路径都走 addColumn）
            await m.addColumn(recordings, recordings.transcript);
            await m.addColumn(recordings, recordings.accuracy);
          }
        },
      );

  /// 记一次打开素材（点击进跟读页计一次）。
  Future<void> recordOpen(String materialId) async {
    final today = now();
    final exist = await (select(materialStats)
          ..where((s) => s.materialId.equals(materialId)))
        .getSingleOrNull();
    if (exist == null) {
      await into(materialStats).insert(MaterialStatsCompanion.insert(
        materialId: materialId,
        openCount: const Value(1),
        lastOpenedAt: today,
      ));
    } else {
      await (update(materialStats)
            ..where((s) => s.materialId.equals(materialId)))
          .write(MaterialStatsCompanion(
        openCount: Value(exist.openCount + 1),
        lastOpenedAt: Value(today),
      ));
    }
  }

  /// 全部素材的点击统计，首页排序用。
  Future<Map<String, MaterialStat>> allMaterialStats() async {
    final rows = await select(materialStats).get();
    return {for (final r in rows) r.materialId: r};
  }

  Future<int> addRecording(
      String materialId, String filePath, int durationSec) async {
    final id = await into(recordings).insert(RecordingsCompanion.insert(
      materialId: materialId,
      filePath: filePath,
      createdAt: now(),
      durationSec: durationSec,
    ));
    await markTodayDone();
    return id; // v7：跟读转写回填需要行 id
  }

  /// 打卡：跟读 addRecording 与即兴 addAttempt 共用。
  Future<void> markTodayDone() async {
    final today = now();
    final day = today.year * 10000 + today.month * 100 + today.day;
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
    var cursor = now();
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

  /// 全部录音（总列表页），最新在前。
  Future<List<Recording>> allRecordings() {
    return (select(recordings)
          ..orderBy([(r) => OrderingTerm.desc(r.id)]))
        .get();
  }

  /// 各素材的录音条数，首页卡片角标用。
  Future<Map<String, int>> recordingCounts() async {
    final rows = await customSelect(
      'SELECT material_id, COUNT(*) AS c FROM recordings GROUP BY material_id',
      readsFrom: {recordings},
    ).get();
    return {for (final r in rows) r.read<String>('material_id'): r.read<int>('c')};
  }

  Future<Recording?> lastRecording() {
    return (select(recordings)
          ..orderBy([(r) => OrderingTerm.desc(r.id)])
          ..limit(1))
        .getSingleOrNull();
  }

  Future<void> deleteRecording(int id) =>
      (delete(recordings)..where((r) => r.id.equals(id))).go();

  /// 删除即兴尝试行（文件由调用方删——控制器批量操作持有 resolve 逻辑）。
  Future<void> deleteAttempt(int id) =>
      (delete(speechAttempts)..where((s) => s.id.equals(id))).go();

  /// 即兴尝试入库；≥60 秒计入打卡（门槛常量在调用侧）。返回自增 id。
  Future<int> addAttempt(
      String topicId, String filePath, int durationSec) async {
    final id = await into(speechAttempts).insert(SpeechAttemptsCompanion.insert(
      topicId: topicId,
      filePath: filePath,
      createdAt: now(),
      durationSec: durationSec,
    ));
    if (durationSec >= 60) {
      await markTodayDone();
    }
    return id;
  }

  Future<void> updateAttemptTranscript(int id, String transcript) =>
      (update(speechAttempts)..where((s) => s.id.equals(id)))
          .write(SpeechAttemptsCompanion(transcript: Value(transcript)));

  Future<void> updateAttemptReview(int id, String reviewJson) =>
      (update(speechAttempts)..where((s) => s.id.equals(id)))
          .write(SpeechAttemptsCompanion(review: Value(reviewJson)));

  /// v6：回填流畅度测量（录音停止时算好即存，不等评审）。
  Future<void> updateAttemptMetrics(int id, String metricsJson) =>
      (update(speechAttempts)..where((s) => s.id.equals(id)))
          .write(SpeechAttemptsCompanion(metrics: Value(metricsJson)));

  /// v7：跟读转写 + 吐字近似分回填（后台转写完成后调用）。
  Future<void> updateRecordingArticulation(
          int id, String transcript, double accuracy) =>
      (update(recordings)..where((r) => r.id.equals(id))).write(
          RecordingsCompanion(
              transcript: Value(transcript), accuracy: Value(accuracy)));

  /// 某话题全部尝试，最新在前（id 倒序，时间戳秒级不可靠）。
  Future<List<SpeechAttempt>> attemptsOf(String topicId) {
    return (select(speechAttempts)
          ..where((s) => s.topicId.equals(topicId))
          ..orderBy([(s) => OrderingTerm.desc(s.id)]))
        .get();
  }

  /// 各话题尝试次数聚合（列表页「已练 N 次」角标）。
  Future<Map<String, int>> attemptCounts() async {
    final rows = await select(speechAttempts).get();
    final counts = <String, int>{};
    for (final r in rows) {
      counts[r.topicId] = (counts[r.topicId] ?? 0) + 1;
    }
    return counts;
  }

  /// 全部即兴尝试（挑战录音库总览），最新在前。
  Future<List<SpeechAttempt>> allAttempts() {
    return (select(speechAttempts)
          ..orderBy([(s) => OrderingTerm.desc(s.id)]))
        .get();
  }

  /// 用户生成话题：入库（id 冲突忽略——生成幂等）、全量、删除。
  Future<void> addCustomTopic(CustomTopicsCompanion topic) =>
      into(customTopics).insertOnConflictUpdate(topic);

  Future<List<CustomTopic>> allCustomTopics() {
    return (select(customTopics)
          ..orderBy([(c) => OrderingTerm.desc(c.createdAt)]))
        .get();
  }

  Future<void> deleteCustomTopic(String id) =>
      (delete(customTopics)..where((c) => c.id.equals(id))).go();
}

LazyDatabase _open() {
  return LazyDatabase(() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'yanxu.db'));
    return NativeDatabase.createInBackground(file);
  });
}
