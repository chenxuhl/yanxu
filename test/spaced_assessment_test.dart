import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/services/ability_profile.dart';
import 'package:yanxu/services/attempt_pipeline.dart' show encodeReview;
import 'package:yanxu/services/prescription.dart';
import 'package:yanxu/services/review_result.dart';

/// v0.14：间隔重练（1/3/7 到期优先）+ 实测排除（面试不进画像/处方）。
void main() {
  SpeechAttempt attempt(String topicId, DateTime at, {String? review}) =>
      SpeechAttempt(
        id: topicId.hashCode + at.millisecondsSinceEpoch % 100000,
        topicId: topicId,
        filePath: 'a.m4a',
        createdAt: at,
        durationSec: 90,
        review: review,
      );

  String reviewJson(Map<String, int> scores) =>
      encodeReview(ReviewResult(scores: scores, comments: {}, suggestions: []));

  AbilityProfile profileOf(Map<String, double?> avg) => AbilityProfile(
        dims: {
          for (final d in kCapabilityDims)
            d: DimProfile(d, avg[d], avg[d] == null ? 0 : 5),
          for (final d in kObjectiveDims)
            d: DimProfile(d, avg[d], avg[d] == null ? 0 : 5),
        },
        hasData: avg.values.any((v) => v != null),
      );

  Topic topic(String id, String dim, {String category = '时事观点'}) => Topic(
        id: id,
        category: category,
        title: '题$id',
        timeLimitSec: 180,
        primaryDim: dim,
      );

  group('dueTopicIds 遗忘曲线', () {
    final base = DateTime(2026, 12, 1, 10);
    test('练后 1 天内不到期，满 1 天到期', () {
      final due = dueTopicIds([attempt('t1', base)], DateTime(2026, 12, 2, 9));
      expect(due.contains('t1'), isFalse, reason: '差 1 小时满 1 天');
      final due2 = dueTopicIds([attempt('t1', base)], DateTime(2026, 12, 2, 11));
      expect(due2.contains('t1'), isTrue);
    });

    test('练 2 次后间隔 3 天，3 次后 7 天', () {
      final two = [
        attempt('t2', base),
        attempt('t2', base.add(const Duration(days: 1))),
      ];
      final before3d = dueTopicIds(
          two,
          base
              .add(const Duration(days: 3))
              .subtract(const Duration(hours: 1)));
      expect(before3d.contains('t2'), isFalse, reason: '第二次练后仅 2 天 23h < 3 天');
      final at4d = dueTopicIds(two, base.add(const Duration(days: 4, hours: 1)));
      expect(at4d.contains('t2'), isTrue);
    });

    test('没练过的题永不出现', () {
      expect(dueTopicIds([], DateTime(2026, 12, 30)), isEmpty);
    });
  });

  group('处方集成', () {
    final topics = [topic('a1', '内容深度'), topic('b1', '结构清晰')];
    final prof = profileOf({'内容深度': 5.0, '结构清晰': 5.0});

    test('到期题优先于常规轮换', () {
      final rx = prescribe(
        profile: prof,
        topics: topics,
        dueIds: {'b1'},
        now: DateTime(2026, 12, 3),
      );
      // 两角同分固定序本会选结构清晰且轮换任意；b1 到期必须选 b1
      expect(rx.topic!.id, 'b1');
      expect(rx.due, isTrue);
    });

    test('非到期题 due=false（最弱角内容深度，a1 未到期）', () {
      final weak = profileOf({'内容深度': 4.0, '结构清晰': 6.0});
      final rx2 = prescribe(
        profile: weak,
        topics: topics,
        dueIds: {'a1'},
        now: DateTime(2026, 12, 3),
      );
      expect(rx2.topic!.id, 'a1');
      expect(rx2.due, isTrue);
      final rx3 = prescribe(
        profile: weak,
        topics: topics,
        dueIds: {'b1'},
        now: DateTime(2026, 12, 3),
      );
      // 最弱角内容深度，a1 未到期：不出到期但不同角的 b1
      expect(rx3.topic!.id, 'a1');
      expect(rx3.due, isFalse);
    });

    test('实测题（面试）不进处方（Q17）', () {
      final rx = prescribe(
        profile: profileOf({'内容深度': 4.0}),
        topics: [
          topic('a1', '内容深度'),
          topic('i1', '结构清晰', category: '面试模拟'),
        ],
        assessmentTopicIds: {'i1'},
        now: DateTime(2026, 12, 3),
      );
      expect(rx.topic!.id, 'a1');
      // 只剩 a1 可选：即使 skip 很大也不会落到 i1
      final rx2 = prescribe(
        profile: profileOf({'内容深度': 4.0}),
        topics: [
          topic('a1', '内容深度'),
          topic('i1', '结构清晰', category: '面试模拟'),
        ],
        assessmentTopicIds: {'i1'},
        skip: 5,
        now: DateTime(2026, 12, 3),
      );
      expect(rx2.topic!.id, 'a1');
    });
  });

  group('画像排除实测（Q18）', () {
    test('面试题评审分数不进任何角', () {
      final p = abilityProfile(
        [
          attempt('i1', DateTime(2026, 12, 1),
              review: reviewJson({'结构清晰': 9, '内容深度': 9})),
          attempt('a1', DateTime(2026, 12, 2),
              review: reviewJson({'结构清晰': 5})),
        ],
        assessmentTopicIds: {'i1'},
      );
      expect(p.dims['结构清晰']!.avg, 5.0, reason: '面试 9 分被排除');
      expect(p.dims['结构清晰']!.samples, 1);
    });

    test('面试题的流畅 metrics 同样排除', () {
      final i1 = SpeechAttempt(
        id: 1,
        topicId: 'i1',
        filePath: 'x.m4a',
        createdAt: DateTime(2026, 12, 1),
        durationSec: 120,
        metrics:
            '{"pauseCount":0,"longestPauseMs":0,"speechSec":120,"totalSec":120,"fluency":9.5}',
      );
      final p = abilityProfile([i1], assessmentTopicIds: {'i1'});
      expect(p.dims['表达流畅']!.avg, isNull);
    });
  });
}
