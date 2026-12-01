import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/challenge_stats.dart';
import 'package:yanxu/data/db.dart';

SpeechAttempt _attempt(int id, String topicId, int sec, {String? review}) =>
    SpeechAttempt(
      id: id,
      topicId: topicId,
      filePath: 'f$id.m4a',
      createdAt: DateTime(2026, 11, 18, 10, id),
      durationSec: sec,
      transcript: null,
      review: review,
    );

/// 直接拼严格 JSON（scores 全 int），避免测试自身踩格式坑。
String reviewJson(Map<String, int> scores) {
  final body = scores.entries
      .map((e) => '"${e.key}": ${e.value}')
      .join(', ');
  return '{"scores": {$body}, "comments": {}, "suggestions": []}';
}

void main() {
  test('总次数/总时长/话题数聚合', () {
    final stats = challengeStats([
      _attempt(1, 'cur-001', 60),
      _attempt(2, 'cur-001', 90),
      _attempt(3, 'cur-002', 120),
    ]);
    expect(stats.totalAttempts, 3);
    expect(stats.totalSec, 270);
    expect(stats.topicsTouched, 2);
  });

  test('平均分 = 各次四维均分的均值；无评分为 null', () {
    final stats = challengeStats([
      _attempt(2, 't', 60, review: reviewJson({'a': 8, 'b': 8})), // overall 8
      _attempt(1, 't', 60, review: reviewJson({'a': 6, 'b': 4})), // overall 5
    ]);
    expect(stats.avgScore, closeTo(6.5, 0.001));

    expect(challengeStats([_attempt(1, 't', 60)]).avgScore, isNull);
  });

  test('趋势 = 最近5次均分 − 更早均分（输入按 id 倒序）', () {
    // 最新 5 次 overall 全 8，更早 1 次 overall 4 → delta = 4
    final rows = <SpeechAttempt>[
      for (var i = 5; i >= 1; i--)
        _attempt(i, 't', 60, review: reviewJson({'a': 8})),
      _attempt(0, 't', 60, review: reviewJson({'a': 4})),
    ];
    expect(challengeStats(rows).recentDelta, closeTo(4.0, 0.001));
    // 样本不足（只有最近段）→ null
    expect(challengeStats(rows.sublist(0, 3)).recentDelta, isNull);
  });

  test('损坏的评审 JSON 不炸统计也不计入', () {
    final stats = challengeStats([
      _attempt(2, 't', 60, review: '不是JSON'),
      _attempt(1, 't', 60, review: reviewJson({'a': 7})),
    ]);
    expect(stats.avgScore, closeTo(7.0, 0.001));
  });

  test('空列表全零/null', () {
    final stats = challengeStats([]);
    expect(stats.totalAttempts, 0);
    expect(stats.totalSec, 0);
    expect(stats.weekAttempts, 0);
    expect(stats.avgScore, isNull);
    expect(stats.recentDelta, isNull);
  });

  test('周挑战次数：本周（周一为始）计数，上周不计', () {
    SpeechAttempt at(DateTime t) => SpeechAttempt(
        id: t.day,
        topicId: 't',
        filePath: 'f.m4a',
        createdAt: t,
        durationSec: 60,
        transcript: null,
        review: null);
    // 2026-11-18 是周三 → 本周一 = 11-16
    final now = DateTime(2026, 11, 18);
    final stats = challengeStats([
      at(DateTime(2026, 11, 18, 9)), // 周三，本周
      at(DateTime(2026, 11, 16, 0)), // 周一 00:00，本周（含边界）
      at(DateTime(2026, 11, 15, 23)), // 周日 23 点，上周
    ], now: now);
    expect(stats.weekAttempts, 2);
  });
}
