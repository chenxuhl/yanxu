import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/practice_progress.dart';

Recording _rec(int daysAgo, int sec, DateTime today) => Recording(
      id: daysAgo + 1,
      materialId: 'm',
      filePath: 'f$daysAgo.m4a',
      createdAt: today.subtract(Duration(days: daysAgo)),
      durationSec: sec,
    );

SpeechAttempt _att(int daysAgo, int sec, DateTime today) => SpeechAttempt(
      id: daysAgo + 1,
      topicId: 't',
      filePath: 'a$daysAgo.m4a',
      createdAt: today.subtract(Duration(days: daysAgo)),
      durationSec: sec,
    );

void main() {
  final today = DateTime(2026, 12, 7, 20); // 周一

  test('空数据：全 0', () {
    final pp = practiceProgress(recordings: const [], attempts: const [], now: today);
    expect(pp.streakDays, 0);
    expect(pp.weekCount, 0);
    expect(pp.totalSec, 0);
    expect(pp.minutes, 0);
  });

  test('连续练习：今天 + 昨天各一次 = 2 天', () {
    final pp = practiceProgress(
        recordings: [_rec(0, 60, today), _rec(1, 60, today)],
        attempts: const [],
        now: today);
    expect(pp.streakDays, 2);
    expect(pp.weekCount, 1); // 周一练的昨天是上周日，不计本周
    expect(pp.totalSec, 120);
  });

  test('今天没练不归零：昨天练了 streak 保留', () {
    final pp = practiceProgress(
        recordings: [_rec(1, 60, today)], attempts: const [], now: today);
    expect(pp.streakDays, 1);
  });

  test('断签宽限：中间缺 1 天不清零（今天缺、昨天缺、前天练）', () {
    final pp = practiceProgress(
        recordings: [_rec(2, 60, today)], attempts: const [], now: today);
    expect(pp.streakDays, 1);
  });

  test('断签宽限：练-缺-练-今天练 = 2 天（缺的天不计入）', () {
    final pp = practiceProgress(
        recordings: [_rec(0, 60, today), _rec(2, 60, today), _rec(3, 60, today)],
        attempts: const [],
        now: today);
    expect(pp.streakDays, 3); // 今天 + 宽限跳过昨天 + 前两天
  });

  test('连缺 2 天断签：3 天前之后没练 = 0', () {
    final pp = practiceProgress(
        recordings: [_rec(3, 60, today)], attempts: const [], now: today);
    expect(pp.streakDays, 0);
  });

  test('streak 口径=练习（跟读+即兴联合），任一表单独也能撑起连续', () {
    final pp = practiceProgress(
        recordings: [_rec(1, 60, today)],
        attempts: [_att(0, 60, today)],
        now: today);
    expect(pp.streakDays, 2);
  });

  test('本周次数：周一起算，上周日的不算', () {
    // today 是周一；daysAgo=1 落在上周日
    final pp = practiceProgress(
        recordings: [_rec(0, 60, today), _rec(1, 60, today)],
        attempts: [_att(0, 90, today)],
        now: today);
    expect(pp.weekCount, 2);
    expect(pp.totalSec, 210);
    expect(pp.minutes, 4); // 210/60 = 3.5 → 四舍五入 4
  });
}
