import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/services/siliconflow.dart';

void main() {
  test('parseReview 解析严格 JSON', () {
    final r = parseReview(
        '{"scores":{"内容深度":6},"comments":{"内容深度":"尚可"},'
        '"suggestions":["举具体例子"]}');
    expect(r.scores['内容深度'], 6);
    expect(r.comments['内容深度'], '尚可');
    expect(r.suggestions, ['举具体例子']);
  });

  test('parseReview 剥 ```json 围栏', () {
    final r =
        parseReview('```json\n{"scores":{},"comments":{},"suggestions":[]}\n```');
    expect(r.suggestions, isEmpty);
  });

  test('parseReview 缺 suggestions 键抛 FormatException', () {
    expect(() => parseReview('{"scores":{},"comments":{}}'), throwsFormatException);
  });

  test('分值非整数一律拒收（宁缺不残）', () {
    // 字符串 "8"
    expect(
        () => parseReview(
            '{"scores":{"内容深度":"8"},"comments":{},"suggestions":[]}'),
        throwsFormatException);
    // 小数 7.5
    expect(
        () => parseReview(
            '{"scores":{"内容深度":7.5},"comments":{},"suggestions":[]}'),
        throwsFormatException);
  });

  test('点评非字符串拒收', () {
    expect(
        () => parseReview(
            '{"scores":{},"comments":{"内容深度":7},"suggestions":[]}'),
        throwsFormatException);
  });

  group('T2 weaknessHits 收拒（schema v4，工票 #29）', () {
    const base =
        '{"scores":{"内容深度":6},"comments":{"内容深度":"尚可"},"suggestions":["举例子"]';

    test('合法 id 列表 → 解析为该列表', () {
      final r =
          parseReview('$base,"weaknessHits":["内容深度-1","表达流畅-2"]}');
      expect(r.weaknessHits, ['内容深度-1', '表达流畅-2']);
    });

    test('空数组 → 空列表（本次一条都没出现，非 null）', () {
      final r = parseReview('$base,"weaknessHits":[]}');
      expect(r.weaknessHits, isNotNull);
      expect(r.weaknessHits, isEmpty);
    });

    test('无该键 → null（旧 JSON 兼容，显式用例）', () {
      final r = parseReview('$base}');
      expect(r.weaknessHits, isNull);
    });

    test('显式 null → 整体拒收（键存在必须是数组，规格 #27）', () {
      expect(() => parseReview('$base,"weaknessHits":null}'),
          throwsFormatException);
    });

    test('v3 旧评审（带 meta 无 weaknessHits）：解析照常、值为 null', () {
      final r = parseReview(
          '$base,"meta":{"model":"deepseek-ai/DeepSeek-V4.1-Flash","promptVersion":"v3"}}');
      expect(r.meta?.promptVersion, 'v3');
      expect(r.weaknessHits, isNull);
    });

    test('键存在但非数组 → 整体拒收（走重试）', () {
      expect(() => parseReview('$base,"weaknessHits":"内容深度-1"}'),
          throwsFormatException);
      expect(() => parseReview('$base,"weaknessHits":{"id":"内容深度-1"}}'),
          throwsFormatException);
    });

    test('条目非字符串 → 整体拒收', () {
      expect(() => parseReview('$base,"weaknessHits":[5]}'),
          throwsFormatException);
    });

    test('条目 id 格式非法 → 整体拒收（板块不在六角/缺序号/序号 0/多段）', () {
      for (final bad
          in ['随便', '内容深度', '内容深度-0', '说服力-1', '内容深度-1-2']) {
        expect(() => parseReview('$base,"weaknessHits":["$bad"]}'),
            throwsFormatException, reason: '非法 id: $bad');
      }
    });
  });

  test('话题生成响应解析：合法数组过、缺 title 项丢弃（v0.10 起带题目标签）', () {
    // generate 的解析内联在方法里（网络类不做单测）；
    // 此处锁 schema 形状：gen 流程依赖 title/timeLimitSec/hint/primaryDim/subDims
    const body =
        '{"topics":[{"title":"测试题","timeLimitSec":180,"hint":"角度",'
        '"primaryDim":"内容深度","subDims":"结构清晰,感染力"},{"timeLimitSec":120}]}';
    final data = jsonDecode(body) as Map<String, dynamic>;
    final list = data['topics'] as List;
    final valid = [
      for (final t in list)
        if (t is Map<String, dynamic> && t['title'] is String) t
    ];
    expect(valid.length, 1, reason: '缺 title 的项必须被丢弃');
    expect(valid.first['hint'], '角度');
    expect(valid.first['primaryDim'], '内容深度');
  });

  test('prompt 含打分四角并注明转写稿（轴切换后全练习同轴）', () {
    final p = buildReviewPrompt(
        title: '你怎么看远程办公？', category: '时事观点', transcript: '大家好');
    expect(p, contains('转写'));
    for (final dim in kCapabilityDims) {
      expect(p, contains(dim));
    }
  });

  test('练前目标：goalBlock 注入与缺省（GLOSSARY Q4-B 目标-反馈对齐，否则不建）', () {
    final withGoal = buildReviewPrompt(
        title: '你怎么看远程办公？',
        category: '时事观点',
        transcript: '大家好',
        goal: 'STAR（情境→任务→行动→结果）');
    expect(withGoal, contains('【练前目标】'));
    expect(withGoal, contains('STAR'));
    expect(withGoal, contains('目标执行情况'));

    final noGoal = buildReviewPrompt(
        title: '你怎么看远程办公？', category: '时事观点', transcript: '大家好');
    expect(noGoal.contains('【练前目标】'), isFalse);
  });

  test('T2 短板清单注入：带 id 清单 + weaknessHits 输出要求（两用合并一个 block）', () {
    final p = buildReviewPrompt(
        title: 't',
        category: '职场成长',
        transcript: 'x',
        weaknesses: const [
          WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '观点缺乏事例支撑'),
          WeaknessEntry(id: '结构清晰-2', dim: '结构清晰', text: '观点先后无条理'),
        ]);
    expect(p, contains('【用户短板清单】'));
    expect(p, contains('内容深度-1'));
    expect(p, contains('观点缺乏事例支撑'));
    expect(p, contains('结构清晰-2'));
    expect(p, contains('观点先后无条理'));
    // 输出要求：第七键 weaknessHits（本次转写稿中又出现的短板 id）
    expect(p, contains('weaknessHits'));
    expect(p, contains('七个键'));
    // 参考用法保留（同一份清单两用）：改善检查 + focus 优先从短板选
    expect(p, contains('有没有改善'));
    expect(p, contains('优先从'));
  });

  test('T2 清单为空：无短板段、无 weaknessHits 输出要求', () {
    final p =
        buildReviewPrompt(title: 't', category: '职场成长', transcript: 'x');
    expect(p.contains('【用户短板清单】'), isFalse);
    expect(p.contains('weaknessHits'), isFalse);
    expect(p, contains('六个键')); // 输出 schema 维持六键
  });

  test('短板 id 格式唯一校验源：isValidWeaknessId（聚类与 weaknessHits 共用）', () {
    expect(isValidWeaknessId('内容深度-1'), isTrue);
    expect(isValidWeaknessId('表达流畅-12'), isTrue);
    expect(isValidWeaknessId(''), isFalse);
    expect(isValidWeaknessId('内容深度'), isFalse);
    expect(isValidWeaknessId('内容深度-0'), isFalse);
    expect(isValidWeaknessId('内容深度-x'), isFalse);
    expect(isValidWeaknessId('内容深度-1-2'), isFalse);
    expect(isValidWeaknessId('说服力-1'), isFalse); // 已取消的旧轴名
  });

  test('promptVersion v4：weaknessHits 当场标记随 meta 入库不丢语境', () {
    expect(kPromptVersion, 'v4');
  });

  test('Phase 1a：focus 单点聚焦指令 + 上次目标对照检查行', () {
    final p = buildReviewPrompt(
        title: '你怎么看远程办公？', category: '时事观点', transcript: '大家好');
    expect(p, contains('focus'));
    expect(p, contains('本次最突出的一个问题'));
    expect(p, contains('逐字引用转写稿中的原文证据'));
    expect(p, contains('具体可执行目标'));

    final prev = parseReview(
        '{"scores": {"结构清晰": 5}, "comments": {}, "suggestions": ["举例子"], '
        '"focus": {"problem": "观点缺乏事例", "evidence": "很多行业都这样", "nextGoal": "下次讲一个具体案例"}}');
    final withFocus = buildReviewPrompt(
        title: '你怎么看远程办公？',
        category: '时事观点',
        transcript: '大家好',
        previous: prev);
    expect(withFocus, contains('上次给定的训练目标：下次讲一个具体案例'));
    expect(withFocus, contains('重点检查是否做到'));
    // 无 focus 的上次评审：不含上次目标行
    final prevNoFocus = parseReview(
        '{"scores": {"结构清晰": 5}, "comments": {}, "suggestions": ["举例子"]}');
    final without = buildReviewPrompt(
        title: 't',
        category: '时事观点',
        transcript: 'x',
        previous: prevNoFocus);
    expect(without.contains('上次给定的训练目标'), isFalse);
  });

  test('思路卡：parseIdeaAngles 解析、坏条目丢弃、空数组报错', () {
    final list = parseIdeaAngles(
        '{"ideas":[{"angle":"讲数据","thesis":"用数字说话更有说服力","example":"用公司年度报表对比"},{"bad":1}]}');
    expect(list.length, 1);
    expect(list.first.angle, '讲数据');
    expect(list.first.example, '用公司年度报表对比');
    expect(() => parseIdeaAngles('[]'), throwsFormatException);
    expect(() => parseIdeaAngles('不是JSON'), throwsFormatException);
  });

  test('面试类 prompt 同轴打分（面试=实测，Q17）', () {
    final p = buildReviewPrompt(
        title: '自我介绍', category: '面试模拟', transcript: '面试官好');
    expect(p, contains('面试官')); // 人设保留
    for (final dim in kCapabilityDims) {
      expect(p, contains(dim));
    }
    expect(p.contains('切题度'), isFalse); // 面试四维已取消
  });

  group('testApiKey 状态码映射（MockClient 注入）', () {
    Future<String?> run(int status) => testApiKey(
          'sk-test',
          client: MockClient((_) async => http.Response('{"x":1}', status)),
        );

    test('200 → null（有效）', () async {
      expect(await run(200), isNull);
    });

    test('401 → 提示 key 无效去设置页', () async {
      final err = await run(401);
      expect(err, contains('key 无效'));
    });

    test('429 → 提示限流', () async {
      final err = await run(429);
      expect(err, contains('限流'));
    });

    test('其他状态 → 透传状态码', () async {
      final err = await run(503);
      expect(err, contains('503'));
    });

    test('网络异常 → 人话提示', () async {
      final err = await testApiKey(
        'sk-test',
        client: MockClient((_) async => throw Exception('断网')),
      );
      expect(err, contains('网络不通'));
    });

    test('请求体带 Bearer 与最小 max_tokens', () async {
      Uri? captured;
      await testApiKey(
        'sk-real',
        client: MockClient((req) async {
          captured = req.url;
          expect(req.headers['Authorization'], 'Bearer sk-real');
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['max_tokens'], 5);
          return http.Response('{"ok":1}', 200);
        }),
      );
      expect(captured.toString(), contains('chat/completions'));
    });
  });

  group('chatContent 深模块（怪返回形态 fixture 化，无需真 API）', () {
    Future<String> run(String body, {int status = 200}) => chatContent(
          apiKey: 'sk-t',
          prompt: 'p',
          maxTokens: 10,
          temperature: 0.3,
          jsonObject: true,
          client: MockClient((req) async {
            expect(req.headers['Authorization'], 'Bearer sk-t');
            final b = jsonDecode(req.body) as Map<String, dynamic>;
            expect(b['response_format'], {'type': 'json_object'});
            return http.Response(body, status);
          }),
        );

    test('200 正常取 choices[0].message.content', () async {
      expect(
          await run(
              '{"choices":[{"message":{"content":"```json\\n{}\\n```"}}]}'),
          '```json\n{}\n```');
    });

    test('缺 choices 抛 FormatException', () {
      expect(() => run('{"ok":1}'), throwsFormatException);
    });

    test('非 200 抛人话错误', () {
      expect(() => run('x', status: 429), throwsException);
    });
  });
}
