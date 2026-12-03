import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/topics.dart';

const sample = '{"topics":[{"id":"cur-001","category":"时事观点","title":"你怎么看远程办公？",'
    '"timeLimitSec":180,"hint":"效率、协作","primaryDim":"内容深度","subDims":"结构清晰"},'
    '{"id":"int-001","category":"面试模拟",'
    '"title":"请做一个自我介绍","timeLimitSec":120}]}';

void main() {
  test('parseTopics 解析全部字段', () {
    final ts = parseTopics(sample);
    expect(ts.length, 2);
    expect(ts.first.id, 'cur-001');
    expect(ts.first.timeLimitSec, 180);
    expect(ts.first.hint, '效率、协作');
    // v0.10 题目标签：无标签的题不进处方（标签可空）
    expect(ts.first.primaryDim, '内容深度');
    expect(ts.first.subDims, '结构清晰');
    expect(ts.last.primaryDim, isNull);
    expect(ts.last.subDims, isNull);
  });

  test('parseTopics 空 topics 抛 FormatException（防加载到坏文件）', () {
    expect(() => parseTopics('{"topics":[]}'), throwsFormatException);
  });

  test('parseTopics 缺字段抛 FormatException', () {
    expect(() => parseTopics('{"topics":[{"id":"x"}]}'), throwsFormatException);
  });

  test('dailyTopicPick 同日稳定且在范围内', () {
    final all = parseTopics(sample);
    final d = DateTime(2026, 11, 17);
    expect(dailyTopicPick(all, d).id, dailyTopicPick(all, d).id);
    expect(all.map((t) => t.id),
        contains(dailyTopicPick(all, d).id));
  });

  test('dailyTopicPick 相邻两天会轮换', () {
    final all = parseTopics(sample);
    final a = dailyTopicPick(all, DateTime(2026, 11, 17));
    final b = dailyTopicPick(all, DateTime(2026, 11, 18));
    expect(a.id == b.id, isFalse);
  });
}
