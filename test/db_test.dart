import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:drift/drift.dart';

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
    final now = DateTime.now();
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
}
