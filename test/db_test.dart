import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:yanxu/data/db.dart';

void main() {
  late AppDb db;

  setUp(() {
    db = AppDb(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  int _dayKey(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

  test('无录音时 streak 为 0', () async {
    expect(await db.streak(), 0);
  });

  test('今天打卡 streak 为 1', () async {
    await db.addRecording('t1', '/fake/path.m4a', 30);
    expect(await db.streak(), 1);
  });

  test('录音不足 10 秒不入库由调用方保证，库层只管写入', () async {
    await db.addRecording('t1', '/fake/a.m4a', 5);
    final rows = await db.recordingsOf('t1');
    expect(rows.length, 1);
    expect(rows.first.durationSec, 5);
  });

  test('同一素材多次录音按时间倒序', () async {
    await db.addRecording('t1', '/fake/a.m4a', 11);
    await Future.delayed(const Duration(milliseconds: 50));
    await db.addRecording('t1', '/fake/b.m4a', 22);
    final rows = await db.recordingsOf('t1');
    expect(rows.length, 2);
    expect(rows.first.filePath, '/fake/b.m4a');
  });

  test('删除录音后列表更新', () async {
    await db.addRecording('t1', '/fake/a.m4a', 11);
    final rows = await db.recordingsOf('t1');
    await db.deleteRecording(rows.first.id);
    expect(await db.recordingsOf('t1'), isEmpty);
  });

  test('昨天打卡今天没打，streak 保留为 1', () async {
    final y = DateTime.now().subtract(const Duration(days: 1));
    // 直接插入昨日打卡状态
    await db.customStatement(
        'INSERT INTO daily_state (day, done) VALUES (?, ?)',
        [_dayKey(y), 1]);
    expect(await db.streak(), 1);
  });

  test('连续三天打卡 streak 为 3', () async {
    for (var i = 1; i <= 3; i++) {
      final d = DateTime.now().subtract(Duration(days: 4 - i));
      await db.customStatement(
          'INSERT INTO daily_state (day, done) VALUES (?, ?)',
          [_dayKey(d), 1]);
    }
    expect(await db.streak(), 3);
  });

  test('allAttempts 全表倒序（录音库总览用）', () async {
    await db.addAttempt('a', 'f1.m4a', 90);
    await Future.delayed(const Duration(milliseconds: 50));
    await db.addAttempt('b', 'f2.m4a', 90);
    final rows = await db.allAttempts();
    expect(rows.length, 2);
    expect(rows.first.filePath, 'f2.m4a');
  });

  test('recordOpen 累计点击次数并更新最近打开时间', () async {
    await db.recordOpen('a');
    await db.recordOpen('a');
    await db.recordOpen('b');
    final stats = await db.allMaterialStats();
    expect(stats['a']!.openCount, 2);
    expect(stats['b']!.openCount, 1);
    // drift 的 DateTime 按秒存，同秒内无法比先后，只验证不早于
    expect(stats['a']!.lastOpenedAt.isBefore(stats['b']!.lastOpenedAt),
        isFalse);
  });

  test('v1 旧库升级到 v2：历史录音保留且路径改存文件名', () async {
    // 用原生 sqlite3 造一个真正的 v1 库（绕过 drift 的建表/迁移）
    final dir = Directory.systemTemp.createTempSync();
    final dbFile = File('${dir.path}/migrate.db');
    final raw = sqlite3.open(dbFile.path);
    raw.execute(
        'CREATE TABLE recordings (id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'material_id TEXT NOT NULL, file_path TEXT NOT NULL, '
        'created_at INTEGER NOT NULL, duration_sec INTEGER NOT NULL)');
    raw.execute(
        'CREATE TABLE daily_state (day INTEGER NOT NULL PRIMARY KEY, '
        'done INTEGER NOT NULL DEFAULT 0)');
    const oldAbsPath =
        '/data/user/0/com.example.yanxu/app_flutter/rec_m1_123.m4a';
    raw.execute(
        'INSERT INTO recordings (material_id, file_path, created_at, duration_sec) '
        "VALUES ('m1', '$oldAbsPath', 0, 30)");
    raw.execute('PRAGMA user_version = 1');
    raw.close();

    // 用 v2 的 AppDb 打开同一文件 → 自动触发迁移
    final v2 = AppDb(NativeDatabase(dbFile));
    final rows = await v2.recordingsOf('m1');
    expect(rows.length, 1, reason: '升级后历史录音记录必须还在');
    expect(rows.first.filePath, 'rec_m1_123.m4a', reason: '绝对路径应改写为文件名');
    final stats = await v2.allMaterialStats();
    expect(stats, isEmpty, reason: 'material_stats 新表应已建好');
    await v2.recordOpen('m1');
    expect((await v2.allMaterialStats())['m1']!.openCount, 1);
    await v2.close();
    dir.deleteSync(recursive: true);
  });

  test('v2 旧库升级到 v3：历史数据保留，speech_attempts 可用', () async {
    final dir = Directory.systemTemp.createTempSync();
    final dbFile = File('${dir.path}/m23.db');
    final raw = sqlite3.open(dbFile.path);
    raw.execute(
        'CREATE TABLE recordings (id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'material_id TEXT NOT NULL, file_path TEXT NOT NULL, '
        'created_at INTEGER NOT NULL, duration_sec INTEGER NOT NULL)');
    raw.execute(
        'CREATE TABLE daily_state (day INTEGER NOT NULL PRIMARY KEY, '
        'done INTEGER NOT NULL DEFAULT 0)');
    raw.execute(
        'CREATE TABLE material_stats (material_id TEXT NOT NULL PRIMARY KEY, '
        'open_count INTEGER NOT NULL DEFAULT 0, last_opened_at INTEGER NOT NULL)');
    raw.execute(
        "INSERT INTO recordings (material_id, file_path, created_at, duration_sec) "
        "VALUES ('m1', 'rec.m4a', 0, 30)");
    raw.execute('PRAGMA user_version = 2');
    raw.close();

    final v3 = AppDb(NativeDatabase(dbFile));
    expect((await v3.recordingsOf('m1')).length, 1, reason: '录音记录必须保留');
    await v3.addAttempt('cur-001', 'a.m4a', 90);
    expect((await v3.attemptsOf('cur-001')).length, 1, reason: '新表可用');
    await v3.close();
    dir.deleteSync(recursive: true);
  });

  test('v3 旧库升级到 v4：全部历史保留，custom_topics 可用', () async {
    final dir = Directory.systemTemp.createTempSync();
    final dbFile = File('${dir.path}/m34.db');
    final raw = sqlite3.open(dbFile.path);
    raw.execute(
        'CREATE TABLE recordings (id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'material_id TEXT NOT NULL, file_path TEXT NOT NULL, '
        'created_at INTEGER NOT NULL, duration_sec INTEGER NOT NULL)');
    raw.execute(
        'CREATE TABLE daily_state (day INTEGER NOT NULL PRIMARY KEY, '
        'done INTEGER NOT NULL DEFAULT 0)');
    raw.execute(
        'CREATE TABLE material_stats (material_id TEXT NOT NULL PRIMARY KEY, '
        'open_count INTEGER NOT NULL DEFAULT 0, last_opened_at INTEGER NOT NULL)');
    raw.execute(
        'CREATE TABLE speech_attempts (id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'topic_id TEXT NOT NULL, file_path TEXT NOT NULL, '
        'created_at INTEGER NOT NULL, duration_sec INTEGER NOT NULL, '
        'transcript TEXT, review TEXT)');
    raw.execute(
        "INSERT INTO recordings (material_id, file_path, created_at, duration_sec) "
        "VALUES ('m1', 'rec.m4a', 0, 30)");
    raw.execute(
        "INSERT INTO speech_attempts (topic_id, file_path, created_at, duration_sec) "
        "VALUES ('cur-001', 'att.m4a', 0, 90)");
    raw.execute('PRAGMA user_version = 3');
    raw.close();

    final v4 = AppDb(NativeDatabase(dbFile));
    expect((await v4.recordingsOf('m1')).length, 1, reason: '跟读录音必须保留');
    expect((await v4.attemptsOf('cur-001')).length, 1, reason: '即兴尝试必须保留');
    expect(await v4.streak(), 0, reason: 'v3 库 daily_state 无打卡行，streak 本就该 0（数据保留≠凭空造数据）');
    await v4.addCustomTopic(CustomTopicsCompanion.insert(
      id: 'gen-1',
      category: '时事观点',
      title: '生成测试题',
      timeLimitSec: 180,
      hint: const Value('提示'),
      primaryDim: const Value('内容深度'),
      subDims: const Value('结构清晰'),
      createdAt: DateTime(2026, 11, 19),
    ));
    expect(await v4.allCustomTopics().then((l) => l.length), 1, reason: '生成话题表可用');
    final gen = await v4.allCustomTopics();
    expect(gen.first.primaryDim, '内容深度', reason: 'v5 升级路径：标签列已加');
    await v4.close();
    dir.deleteSync(recursive: true);
  });

  test('即兴尝试 ≥60 秒计入打卡，<60 秒不计', () async {
    await db.addAttempt('cur-001', 'a.m4a', 30);
    expect(await db.streak(), 0);
    await db.addAttempt('cur-001', 'b.m4a', 90);
    expect(await db.streak(), 1);
  });

  test('尝试回填转写与评审，attemptsOf 按 id 倒序', () async {
    await db.addAttempt('cur-001', 'a.m4a', 120);
    await Future.delayed(const Duration(milliseconds: 50));
    await db.addAttempt('cur-001', 'b.m4a', 120);
    final rows = await db.attemptsOf('cur-001');
    expect(rows.first.filePath, 'b.m4a');
    await db.updateAttemptTranscript(rows.first.id, '大家好');
    await db.updateAttemptReview(rows.first.id, '{"scores":{}}');
    final after = (await db.attemptsOf('cur-001')).first;
    expect(after.transcript, '大家好');
    expect(after.review, '{"scores":{}}');
  });

  test('attemptCounts 按题聚合次数', () async {
    await db.addAttempt('cur-001', 'a.m4a', 90);
    await db.addAttempt('cur-002', 'b.m4a', 90);
    await db.addAttempt('cur-002', 'c.m4a', 90);
    final counts = await db.attemptCounts();
    expect(counts['cur-001'], 1);
    expect(counts['cur-002'], 2);
  });
}
