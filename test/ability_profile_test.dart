import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/services/attempt_pipeline.dart' show encodeReview;
import 'package:yanxu/services/ability_profile.dart';
import 'package:yanxu/services/fluency_meter.dart';
import 'package:yanxu/services/review_result.dart';

/// 能力画像聚合（GLOSSARY Q6/Q7）：每角取最近 5 次均分，旧轴名不参与，
/// 客观两角未落地恒 null，坏 JSON 跳过不炸。
void main() {
  int id = 0;
  SpeechAttempt attempt(String? reviewJson) => SpeechAttempt(
        id: ++id,
        topicId: 't',
        filePath: 'a.m4a',
        createdAt: DateTime(2026, 12, 3, 10, id),
        durationSec: 90,
        transcript: 'x',
        review: reviewJson,
      );

  String reviewJson(Map<String, int> scores) =>
      encodeReview(ReviewResult(scores: scores, comments: {}, suggestions: []));

  test('每角取最近 5 次均分（第 6 次更早的不参与）', () {
    final attempts = [
      for (var i = 1; i <= 6; i++)
        attempt(reviewJson({'结构清晰': 5 + (i <= 5 ? 0 : 0), '内容深度': i}))
    ];
    // 新→旧：前 5 条（内容深度 1..5）参与，第 6 条（6）被截断
    final p = abilityProfile(attempts);
    expect(p.hasData, isTrue);
    expect(p.dims['内容深度']!.samples, 5);
    expect(p.dims['内容深度']!.avg, closeTo(3.0, 0.001));
    expect(p.dims['结构清晰']!.avg, 5.0);
  });

  test('旧轴名（语言表达/说服力/面试四维）不参与任何角', () {
    final p = abilityProfile([
      attempt(reviewJson({'语言表达': 9, '说服力': 9, '切题度': 9, '自信流畅': 9}))
    ]);
    expect(p.dims['结构清晰']!.samples, 0);
    expect(p.dims['结构清晰']!.avg, isNull);
  });

  test('客观两角未落地恒 null（标「暂未测量」的依据）', () {
    final p = abilityProfile([attempt(reviewJson({'结构清晰': 8}))]);
    expect(p.dims['吐字清晰']!.avg, isNull);
    expect(p.dims['表达流畅']!.avg, isNull);
  });

  test('坏 JSON 跳过不炸；全空 → hasData=false', () {
    final p = abilityProfile([attempt('{broken'), attempt(null)]);
    expect(p.hasData, isFalse);
    expect(p.dims['内容深度']!.avg, isNull);
  });

  test('样本不足如实标注：samples < 5 也有 avg', () {
    final p = abilityProfile([attempt(reviewJson({'感染力': 7}))]);
    expect(p.dims['感染力']!.avg, 7.0);
    expect(p.dims['感染力']!.samples, 1);
  });

  test('v0.12 表达流畅角：metrics 即测即算，无评审也有画像', () {
    final withMetrics = SpeechAttempt(
      id: 999,
      topicId: 't',
      filePath: 'a.m4a',
      createdAt: DateTime(2026, 12, 3, 12),
      durationSec: 120,
      metrics: jsonOf(const FluencyStats(
          pauseCount: 2, longestPauseMs: 900, speechSec: 110, totalSec: 120, fluency: 8.4)),
    );
    final p = abilityProfile([withMetrics]);
    expect(p.hasData, isTrue, reason: '有测量即有画像（Q16：不等评审）');
    expect(p.dims['表达流畅']!.avg, 8.4);
    expect(p.dims['表达流畅']!.samples, 1);
    expect(p.dims['结构清晰']!.avg, isNull);
  });

  test('短于 30 秒的 metrics 不参与（防误触录音污染画像）', () {
    final short = SpeechAttempt(
      id: 998,
      topicId: 't',
      filePath: 'b.m4a',
      createdAt: DateTime(2026, 12, 3, 13),
      durationSec: 10,
      metrics: jsonOf(const FluencyStats(
          pauseCount: 0, longestPauseMs: 0, speechSec: 10, totalSec: 10, fluency: 10)),
    );
    final p = abilityProfile([short]);
    expect(p.dims['表达流畅']!.avg, isNull);
  });

  test('v0.13 吐字清晰角：跟读 accuracy 最近 5 个均值（近似）', () {
    Recording rec(int id, double? acc, int sec) => Recording(
          id: id,
          materialId: 'm1',
          filePath: 'r.m4a',
          createdAt: DateTime(2026, 12, 3, 14, id),
          durationSec: sec,
          accuracy: acc,
        );
    final p = abilityProfile(const [], recordings: [
      rec(1, 9.0, 30),
      rec(2, 8.0, 20),
      rec(3, 5.0, 8), // <10 秒不参与
      rec(4, null, 30), // 未测不参与
      rec(5, 7.0, 25),
    ]);
    expect(p.dims['吐字清晰']!.avg, closeTo(8.0, 0.001));
    expect(p.dims['吐字清晰']!.samples, 3);
    expect(p.hasData, isTrue, reason: '只有跟读数据也能建画像');
  });
}

String jsonOf(FluencyStats s) {
  final j = s.toJson();
  return '{"pauseCount":${j['pauseCount']},"longestPauseMs":${j['longestPauseMs']},'
      '"speechSec":${j['speechSec']},"totalSec":${j['totalSec']},"fluency":${j['fluency']}}';
}
