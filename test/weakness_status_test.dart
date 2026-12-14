import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/data/weakness_status.dart';
import 'package:yanxu/services/review_result.dart';

/// T4（#31）短板状态判定：weaknessStatus（3 评审窗口 0/1/2/3 命中四档、
/// 不足 3 次、旧评审混合、窗口截断、乱序稳定）+ dimReviewSeries
/// （板块归序列、排序内化、排练/无标签排除、坏 JSON 跳过）。
/// 测试形态照 prescription_test / weakness_profile_test——纯函数，零 IO。
void main() {
  ReviewResult reviewOf({List<String>? hits}) => ReviewResult(
        scores: const {'内容深度': 6},
        comments: const {},
        suggestions: const ['建议'],
        weaknessHits: hits,
      );

  const id = '内容深度-1';
  const dim = '内容深度';
  final hit = reviewOf(hits: [id]);
  final miss = reviewOf(hits: []); // v4：查了，没出现
  final old = reviewOf(); // v3 及更早：无 weaknessHits 键

  WeaknessStatus? statusOf(List<ReviewResult> reviews) =>
      weaknessStatus(weaknessId: id, dim: dim, reviews: reviews);

  /// 3 元素的全排列（乱序稳定性用）
  List<List<ReviewResult>> permutations3(List<ReviewResult> xs) => [
        [xs[0], xs[1], xs[2]],
        [xs[0], xs[2], xs[1]],
        [xs[1], xs[0], xs[2]],
        [xs[1], xs[2], xs[0]],
        [xs[2], xs[0], xs[1]],
        [xs[2], xs[1], xs[0]],
      ];

  group('weaknessStatus：3 评审窗口四档（0/1/2/3 次命中）', () {
    test('0 命中（3 次都没出现）→ 已改善，missed=3', () {
      expect(statusOf([miss, miss, miss]),
          const WeaknessStatus(trend: WeaknessTrend.resolved, missed: 3, window: 3));
    });

    test('1 命中（2 次没出现）→ 在好转，missed=2', () {
      expect(statusOf([hit, miss, miss]),
          const WeaknessStatus(trend: WeaknessTrend.improving, missed: 2, window: 3));
    });

    test('2 命中（1 次没出现）→ null（仍活跃，无信号不显示）', () {
      expect(statusOf([hit, hit, miss]), isNull);
    });

    test('3 命中（0 次没出现）→ null', () {
      expect(statusOf([hit, hit, hit]), isNull);
    });
  });

  test('不足 3 次评审 → null（0/1/2 条，数据不足不显示）', () {
    expect(statusOf(const []), isNull);
    expect(statusOf([miss]), isNull);
    expect(statusOf([miss, miss]), isNull);
  });

  test('旧评审（无 weaknessHits 键）按未出现计——混合不误判（规格 #27 定案）', () {
    // 命中 1 次 + 两条旧评审 → 2 次没出现 = 在好转
    expect(statusOf([hit, old, old])?.trend, WeaknessTrend.improving);
    // 新数据 2 次没出现 + 1 条旧评审 → 3 次没出现 = 已改善
    expect(statusOf([miss, old, miss])?.trend, WeaknessTrend.resolved);
    // 全旧评审（升级后首评前）→ 已改善，不误判为无信号
    expect(statusOf([old, old, old])?.trend, WeaknessTrend.resolved);
  });

  test('weaknessHits 命中其他短板 id ≠ 本条命中（计数按 id）', () {
    final other = reviewOf(hits: ['内容深度-2']);
    expect(statusOf([other, miss, miss])?.trend, WeaknessTrend.resolved);
  });

  test('窗口 = 最近 3 次：更旧评审不参与（第 4、5 条命中救不了）', () {
    // 新→旧传入：前 3 条 = 窗口（1 命中 2 没出现 → 在好转），
    // 第 4、5 条（更旧）的命中不进窗口
    expect(statusOf([hit, miss, miss, hit, hit])?.trend, WeaknessTrend.improving);
    // 反向：窗口 3 次全命中、更旧全没出现 → null（旧缺席不救新活跃）
    expect(statusOf([hit, hit, hit, miss, miss]), isNull);
  });

  test('窗口内评审乱序输入结果稳定（计数与顺序无关）', () {
    for (final seq in permutations3([hit, miss, miss])) {
      expect(statusOf(seq)?.trend, WeaknessTrend.improving, reason: '顺序 $seq');
    }
    // 旧评审混合的乱序同样稳定（1 命中 + 2 旧评审 → 在好转，与上方用例同构）
    for (final seq in permutations3([hit, old, old])) {
      expect(statusOf(seq)?.trend, WeaknessTrend.improving, reason: '顺序 $seq');
    }
  });

  test('id 板块前缀与 dim 不一致 → null（接线错位防御，宁缺不残）', () {
    expect(
        weaknessStatus(
            weaknessId: '结构清晰-1', dim: dim, reviews: [miss, miss, miss]),
        isNull);
  });

  group('dimReviewSeries：板块评审序列（新→旧）', () {
    SpeechAttempt attempt(int id, String topicId, {String? review}) =>
        SpeechAttempt(
          id: id,
          topicId: topicId,
          filePath: 'f$id.m4a',
          createdAt: DateTime(2026, 12, 1, 10),
          durationSec: 60,
          transcript: null,
          review: review,
        );

    String reviewJson({List<String>? hits}) => jsonEncode({
          'scores': {'内容深度': 6},
          'comments': {},
          'suggestions': ['建议'],
          if (hits != null) 'weaknessHits': hits,
        });

    Topic topic(String id, String? primaryDim) => Topic(
        id: id,
        category: '时事观点',
        title: '题$id',
        timeLimitSec: 180,
        primaryDim: primaryDim);

    test('按题 primaryDim 归板块，id 倒序（新→旧）；序列直通 weaknessStatus', () {
      final out = dimReviewSeries(
        attempts: [
          attempt(1, 'a', review: reviewJson(hits: [id])), // 最旧：命中
          attempt(2, 'b', review: reviewJson()), // 别的板块（旧评审无键）
          attempt(3, 'a', review: reviewJson(hits: [])), // 没出现
          attempt(4, 'a'), // 评审未回填 → 不计
          attempt(5, 'a', review: reviewJson(hits: [])), // 最新：没出现（补足 3 评审窗口）
        ],
        topics: [topic('a', '内容深度'), topic('b', '结构清晰')],
      );
      final content = out['内容深度']!;
      expect([for (final r in content) r.weaknessHits], [isEmpty, isEmpty, [id]]); // id 5 → 3 → 1
      expect(out['结构清晰']!.single.weaknessHits, isNull);
      // 贯通：序列（新→旧）喂状态判定 → 2 次没出现 = 在好转
      final status = weaknessStatus(weaknessId: id, dim: dim, reviews: content);
      expect(status, const WeaknessStatus(trend: WeaknessTrend.improving, missed: 2, window: 3));
    });

    test('attempts 乱序输入 → 输出序列稳定（排序内化）', () {
      List<List<String>?> hitsOf(Map<String, List<ReviewResult>> m) => [
            for (final r in m['内容深度'] ?? const <ReviewResult>[]) r.weaknessHits,
          ];
      final ordered = [
        attempt(1, 'a', review: reviewJson(hits: [id])),
        attempt(2, 'a', review: reviewJson()),
        attempt(3, 'a', review: reviewJson(hits: [])),
      ];
      final shuffled = [ordered[2], ordered[0], ordered[1]]; // 任意乱序
      final topics = [topic('a', '内容深度')];
      expect(hitsOf(dimReviewSeries(attempts: shuffled, topics: topics)),
          hitsOf(dimReviewSeries(attempts: ordered, topics: topics)));
    });

    test('无 review / 坏 JSON 跳过（宁缺不残）', () {
      final out = dimReviewSeries(
        attempts: [
          attempt(1, 'a', review: '不是JSON'),
          attempt(2, 'a'),
          attempt(3, 'a', review: reviewJson(hits: [])),
        ],
        topics: [topic('a', '内容深度')],
      );
      expect(out['内容深度']!.single.weaknessHits, isEmpty);
    });

    test('排练题（real- 前缀）不进任何板块序列（听众视角评审不标记短板）', () {
      final out = dimReviewSeries(
        attempts: [attempt(1, 'real-x', review: reviewJson(hits: [id]))],
        topics: [topic('real-x', '感染力')],
      );
      expect(out, isEmpty);
    });

    test('题不在话题清单 / 题无板块标签 → 不计', () {
      final out = dimReviewSeries(
        attempts: [
          attempt(1, 'a', review: reviewJson()), // 题在清单但无标签
          attempt(2, 'ghost', review: reviewJson()), // 题已不在清单（如已删）
        ],
        topics: [topic('a', null)],
      );
      expect(out, isEmpty);
    });

    test('实测（面试模拟）题照常计入——其评审当场同样被标记', () {
      final out = dimReviewSeries(
        attempts: [attempt(1, 'm', review: reviewJson(hits: ['应变力-1']))],
        topics: [
          Topic(
              id: 'm',
              category: '面试模拟',
              title: '面试题',
              timeLimitSec: 180,
              primaryDim: '应变力'),
        ],
      );
      expect(out['应变力']!.single.weaknessHits, ['应变力-1']);
    });
  });
}
