import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/materials.dart';
import 'package:yanxu/data/topics.dart';
import 'package:yanxu/services/ability_profile.dart';
import 'package:yanxu/services/prescription.dart';
import 'package:yanxu/services/review_result.dart';

/// 处方选角（GLOSSARY Q8/Q10/Q13）：最弱角优先、标签过滤、coldStart、跳题。
void main() {
  AbilityProfile fakeProfile(Map<String, double?> avg) => AbilityProfile(
        dims: {
          for (final d in kCapabilityDims)
            d: DimProfile(d, avg[d], avg[d] == null ? 0 : 5),
          for (final d in kObjectiveDims)
            d: DimProfile(d, avg[d], avg[d] == null ? 0 : 5),
        },
        hasData: avg.values.any((v) => v != null),
      );

  Topic topic(String id, String dim) => Topic(
        id: id,
        category: '时事观点',
        title: '题$id',
        timeLimitSec: 180,
        primaryDim: dim,
      );

  final materials = [
    Material2(
      id: 'm1',
      title: '师说',
      author: '韩愈',
      body: '古之学者必有师。',
      annotated: '',
      sentences: const [],
      category: '古文经典',
    ),
  ];

  final allDimsTopics = [
    topic('a1', '内容深度'),
    topic('a2', '内容深度'),
    topic('b1', '结构清晰'),
    topic('c1', '应变力'),
    topic('d1', '感染力'),
  ];

  test('最弱角优先：内容深度 4 分被选中', () {
    final rx = prescribe(
      profile: fakeProfile({'内容深度': 4.0, '结构清晰': 6.0}),
      topics: allDimsTopics,
      now: DateTime(2026, 12, 3),
    );
    expect(rx.dim, '内容深度');
    expect(rx.topic!.id, anyOf('a1', 'a2'));
    expect(rx.coldStart, isFalse);
    expect(rx.focus, kDimFocus['内容深度']);
  });

  test('并列取固定序（结构清晰在前，防同分抖动）', () {
    final rx = prescribe(
      profile: fakeProfile({'内容深度': 5.0, '结构清晰': 5.0}),
      topics: allDimsTopics,
      now: DateTime(2026, 12, 3),
    );
    expect(rx.dim, '结构清晰');
  });

  test('选中角无题顺延次低角', () {
    final rx = prescribe(
      profile: fakeProfile({'内容深度': 4.0, '结构清晰': 6.0, '感染力': 7.0}),
      topics: [topic('b1', '结构清晰'), topic('d1', '感染力')],
      now: DateTime(2026, 12, 3),
    );
    expect(rx.dim, '结构清晰');
    expect(rx.topic!.id, 'b1');
  });

  test('画像空 → coldStart 并直接给一道带标签题（Q10）', () {
    final rx = prescribe(
      profile: fakeProfile({}),
      topics: allDimsTopics,
      now: DateTime(2026, 12, 3),
    );
    expect(rx.coldStart, isTrue);
    expect(rx.topic, isNotNull);
    expect(rx.topic!.primaryDim, isNotNull);
  });

  test('无标签题不进处方：标签缺失库回落 coldStart（Q13）', () {
    final rx = prescribe(
      profile: fakeProfile({'内容深度': 4.0}),
      topics: [
        Topic(
            id: 'x1',
            category: '时事观点',
            title: '无标签',
            timeLimitSec: 180),
      ],
      now: DateTime(2026, 12, 3),
    );
    expect(rx.coldStart, isTrue);
    expect(rx.topic!.id, 'x1', reason: '回落仍给题，但不按标签选角');
    expect(rx.dim, '内容深度', reason: '回落角=第一打分角');
  });

  test('同日稳定；skip=1 换同角下一道', () {
    final day = DateTime(2026, 12, 3);
    final p = fakeProfile({'内容深度': 4.0, '结构清晰': 6.0});
    final r1 = prescribe(profile: p, topics: allDimsTopics, now: day);
    final r2 = prescribe(profile: p, topics: allDimsTopics, now: day);
    expect(r1.topic!.id, r2.topic!.id);
    final r3 = prescribe(profile: p, topics: allDimsTopics, now: day, skip: 1);
    expect(r3.dim, '内容深度');
    expect(r3.topic!.id, isNot(r1.topic!.id));
  });

  test('次日换题（dailyPick 同模式轮换）', () {
    final p = fakeProfile({'内容深度': 4.0});
    final a = prescribe(profile: p, topics: allDimsTopics, now: DateTime(2026, 12, 3));
    final b = prescribe(profile: p, topics: allDimsTopics, now: DateTime(2026, 12, 4));
    expect(a.topic!.id, isNot(b.topic!.id), reason: '两天种子不同应轮换（题池>1 时）');
  });

  test('v0.12 表达流畅已测量 → 进排序，最弱时出 4/3/2（Q16/Q19）', () {
    final p = fakeProfile({
      '内容深度': 5.0, '结构清晰': 5.0, '应变力': 5.0, '感染力': 5.0, '表达流畅': 3.0,
    });
    final rx = prescribe(profile: p, topics: allDimsTopics, now: DateTime(2026, 12, 3));
    expect(rx.dim, '表达流畅');
    expect(rx.drill432, isTrue);
    expect(rx.topic, isNotNull, reason: '重复讲用任何带标签题');
  });

  test('表达流畅分数不低 → 仍按打分角最弱出题', () {
    final p = fakeProfile({
      '内容深度': 4.0, '结构清晰': 5.0, '应变力': 5.0, '感染力': 5.0, '表达流畅': 8.0,
    });
    final rx = prescribe(profile: p, topics: allDimsTopics, materials: const [], now: DateTime(2026, 12, 3));
    expect(rx.dim, '内容深度');
    expect(rx.drill432, isFalse);
  });

  test('v0.13 吐字清晰已测量且最弱 → 出跟读素材（Q11/Q16）', () {
    final p = fakeProfile({
      '内容深度': 5.0, '结构清晰': 5.0, '应变力': 5.0, '感染力': 5.0,
      '表达流畅': 8.0, '吐字清晰': 4.0,
    });
    final rx = prescribe(
      profile: p,
      topics: allDimsTopics,
      materials: materials,
      now: DateTime(2026, 12, 3),
    );
    expect(rx.dim, '吐字清晰');
    expect(rx.readMaterialId, isNotNull);
    expect(rx.topic, isNull, reason: '跟读处方无即兴题');
    expect(rx.drill432, isFalse);
  });

  test('吐字素材空 → 顺延下一候选角（表达流畅）', () {
    final p = fakeProfile({
      '内容深度': 5.0, '结构清晰': 5.0, '应变力': 5.0, '感染力': 5.0,
      '表达流畅': 4.5, '吐字清晰': 4.0,
    });
    final rx = prescribe(
      profile: p,
      topics: allDimsTopics,
      materials: const [],
      now: DateTime(2026, 12, 3),
    );
    expect(rx.dim, '表达流畅');
    expect(rx.drill432, isTrue);
  });

  // 短板闭环（2026-12-03 定案）：排除刚练的题 + 指定板块参数化调用
  test('excludeIds：刚练的题不再被推出', () {
    final p = fakeProfile({'内容深度': 4.0, '结构清晰': 6.0});
    final r1 = prescribe(profile: p, topics: allDimsTopics, now: DateTime(2026, 12, 3));
    final r2 = prescribe(
      profile: p,
      topics: allDimsTopics,
      excludeIds: {r1.topic!.id},
      now: DateTime(2026, 12, 3),
    );
    expect(r2.topic!.id, isNot(r1.topic!.id));
    expect(r2.dim, '内容深度');
  });

  test('forceDim：指定板块跳过最低角优先规则', () {
    final p = fakeProfile({'内容深度': 4.0, '结构清晰': 6.0, '感染力': 7.0});
    final rx = prescribe(
      profile: p,
      topics: allDimsTopics,
      forceDim: '感染力',
      now: DateTime(2026, 12, 3),
    );
    expect(rx.dim, '感染力', reason: '内容深度分更低，但用户指定了感染力');
    expect(rx.topic!.primaryDim, '感染力');
    expect(rx.coldStart, isFalse);
  });

  test('forceDim 吐字清晰：无测量也可指定，出跟读素材', () {
    final p = fakeProfile({'内容深度': 5.0, '结构清晰': 5.0});
    final rx = prescribe(
      profile: p,
      topics: allDimsTopics,
      materials: materials,
      forceDim: '吐字清晰',
      now: DateTime(2026, 12, 3),
    );
    expect(rx.dim, '吐字清晰');
    expect(rx.readMaterialId, isNotNull);
  });

  test('forceDim 表达流畅：出 4/3/2', () {
    final p = fakeProfile({'内容深度': 5.0, '结构清晰': 5.0});
    final rx = prescribe(
      profile: p,
      topics: allDimsTopics,
      forceDim: '表达流畅',
      now: DateTime(2026, 12, 3),
    );
    expect(rx.drill432, isTrue);
    expect(rx.topic, isNotNull);
  });

  test('forceDim：全空画像不被冷启动门拦截', () {
    final rx = prescribe(
      profile: fakeProfile({}),
      topics: allDimsTopics,
      forceDim: '内容深度',
      now: DateTime(2026, 12, 3),
    );
    expect(rx.dim, '内容深度');
    expect(rx.coldStart, isFalse);
    expect(rx.topic!.primaryDim, '内容深度');
  });

  test('coldStart 回落池也排除实测题与刚练题', () {
    final rx = prescribe(
      profile: fakeProfile({}),
      topics: [
        topic('a1', '内容深度'),
        Topic(
            id: 'x1',
            category: '时事观点',
            title: '无标签1',
            timeLimitSec: 180),
        Topic(
            id: 'x2',
            category: '时事观点',
            title: '无标签2',
            timeLimitSec: 180),
      ],
      assessmentTopicIds: {'a1'},
      excludeIds: {'x1'},
      now: DateTime(2026, 12, 3),
    );
    expect(rx.topic!.id, 'x2');
  });
}
