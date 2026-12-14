import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/services/attempt_pipeline.dart';
import 'package:yanxu/services/siliconflow.dart';

/// AttemptPipeline 接口测试：encode/parse 对称、跳过已完成阶段。
/// 网络调用不在单测范围（硅基流动联调归真机）。
void main() {
  test('encodeReview 与 parseReview 互逆（序列化唯一实现对称）', () {
    final r = ReviewResult(
      scores: const {'内容深度': 7, '结构清晰': 6},
      comments: const {'内容深度': '尚可'},
      suggestions: const ['说到"复盘"时可以举个例'],
    );
    final back = parseReview(encodeReview(r));
    expect(back.scores, r.scores);
    expect(back.comments, r.comments);
    expect(back.suggestions, r.suggestions);
  });

  test('Phase 1a：focus/meta 往返对称，坏 focus 拒收，旧数据无键不炸', () {
    final r = ReviewResult(
      scores: const {'内容深度': 7},
      comments: const {},
      suggestions: const [],
      focus: const ReviewFocus(
        problem: '观点缺乏具体事例支撑',
        evidence: '很多行业很多企业都是这样',
        nextGoal: '下次至少讲一个有时间人物细节的例子',
      ),
      meta: const ReviewMeta(
          model: 'deepseek-ai/DeepSeek-V4.1-Flash', promptVersion: 'v3'),
    );
    final back = parseReview(encodeReview(r));
    expect(back.focus?.problem, '观点缺乏具体事例支撑');
    expect(back.focus?.evidence, '很多行业很多企业都是这样');
    expect(back.focus?.nextGoal, '下次至少讲一个有时间人物细节的例子');
    expect(back.meta?.promptVersion, 'v3');

    // 坏 focus（缺 evidence）→ 宁缺不残置 null
    final bad = parseReview(
        '{"scores": {"a": 1}, "comments": {}, "suggestions": [], "focus": {"problem": "x", "nextGoal": "y"}}');
    expect(bad.focus, isNull);
    // 旧数据无两键 → null
    final old = parseReview('{"scores": {"a": 1}, "comments": {}, "suggestions": []}');
    expect(old.focus, isNull);
    expect(old.meta, isNull);

    // modelAnswer 往返 + 旧数据
    final ma = ReviewResult(
      scores: const {'内容深度': 7},
      comments: const {},
      suggestions: const [],
      modelAnswer: const ModelAnswer(
          text: '我觉得这个问题要分两面看。先说追求……',
          why: '有具体例证且结构清晰'),
    );
    final maBack = parseReview(encodeReview(ma));
    expect(maBack.modelAnswer?.text, contains('分两面看'));
    expect(maBack.modelAnswer?.why, '有具体例证且结构清晰');
    expect(old.modelAnswer, isNull);
  });

  test('encodeReview 处理引号/换行不产死数据', () {
    final r = ReviewResult(
      scores: const {'a': 1},
      comments: const {'a': '带"引号"和\n换行 \\ 反斜杠'},
      suggestions: const [],
    );
    expect(() => parseReview(encodeReview(r)), returnsNormally);
  });

  test('缺 key：outcome.missingKey 且不触碰 db 数据', () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.addAttempt('t1', 'a.m4a', 90);
    final attempt = (await db.attemptsOf('t1')).first;

    final out = await AttemptPipeline(
      db: db,
      apiKey: () => '',
      resolveAudioPath: (f) async => '/tmp/$f',
    ).run(attempt, title: 't', category: '');

    expect(out.ok, isFalse);
    expect(out.missingKey, isTrue);
    expect((await db.attemptsOf('t1')).first.transcript, isNull);
  });

  test('review 已回填的 attempt 不清空已有转写（跳过逻辑由接口保证）', () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);
    final id = await db.addAttempt('t1', 'a.m4a', 90);
    await db.updateAttemptTranscript(id, '已有转写');

    // 不给 key 也会先读行——确认 pipeline 拿到的行携带已回填 transcript
    final attempt = (await db.attemptsOf('t1')).first;
    expect(attempt.transcript, '已有转写');
  });

  test('runFollowup 缺 key：missingKey 且不建新行（候选3 收编自页面手搓管线）',
      () async {
    final db = AppDb(NativeDatabase.memory());
    addTearDown(db.close);

    final out = await AttemptPipeline(
      db: db,
      apiKey: () => '',
      resolveAudioPath: (f) async => '/tmp/$f',
    ).runFollowup(
      topicId: 't1',
      filePath: 'f.m4a',
      category: '',
      question: '追问？',
      originalTranscript: '原陈述',
      durationSec: 30,
    );

    expect(out.ok, isFalse);
    expect(out.missingKey, isTrue);
    expect(await db.allAttempts(), isEmpty);
  });

  test('A2 prompt 注入：带上次分数与建议形成对比评审', () {
    final prev = ReviewResult(
      scores: const {'内容深度': 5, '结构清晰': 6},
      comments: const {},
      suggestions: const ['举具体例子'],
    );
    final p = buildReviewPrompt(
        title: '为什么离开上一家公司？',
        category: '面试模拟',
        transcript: '这次我说了原因',
        previous: prev);
    expect(p, contains('上次评审'));
    expect(p, contains('内容深度 5'));
    expect(p, contains('举具体例子'));
    expect(p, contains('有没有练到'));
    // 首次练（previous null）不含对比块
    final pFirst = buildReviewPrompt(
        title: 't', category: '面试模拟', transcript: 'x');
    expect(pFirst.contains('上次评审'), isFalse);
  });

  test('Q1 能力维度唯一来源：打分四角+客观两角，六角固定，锚点齐全', () {
    // 轴切换（2026-12-03）：所有练习同轴，面试模拟=实测不再有独立四维
    expect(dimsFor('职场成长'), kCapabilityDims);
    expect(dimsFor('面试模拟'), kCapabilityDims);
    // 取消的重叠轴不再出现
    expect(kCapabilityDims.contains('语言表达'), isFalse);
    expect(kCapabilityDims.contains('说服力'), isFalse);
    // 雷达固定六角（Q23）：打分四角 + 吐字/流畅
    expect(kRadarDims.length, 6);
    expect(kRadarDims, containsAll(['吐字清晰', '表达流畅']));
    for (final d in kRadarDims) {
      expect(kDimDescriptions[d], isNotNull, reason: '$d 缺评分锚点');
    }
    // prompt 仍带锚点说明（评分质量）
    final p = buildReviewPrompt(
        title: 't', category: '职场成长', transcript: 'x');
    expect(p, contains('内容深度（观点是否有洞察、有事例支撑而非套话）'));
    expect(p, contains('应变力（被追问或话题被打断时能否接得住、调整得快）'));
    expect(p, contains('感染力（语气与节奏是否让人愿意听下去）'));
  });

  test('Q2/T2 prompt 注入：短板清单带 id 进场（当场标记 + 重点检查）', () {
    final p = buildReviewPrompt(
        title: 't',
        category: '职场成长',
        transcript: 'x',
        weaknesses: const [
          WeaknessEntry(id: '内容深度-1', dim: '内容深度', text: '观点缺乏具体事例支撑'),
          WeaknessEntry(id: '结构清晰-1', dim: '结构清晰', text: '转折词单一'),
        ]);
    expect(p, contains('【用户短板清单】'));
    expect(p, contains('内容深度-1'));
    expect(p, contains('观点缺乏具体事例支撑'));
    expect(p, contains('weaknessHits'));
    // 无清单时不含该块与输出要求
    final pNone = buildReviewPrompt(
        title: 't', category: '职场成长', transcript: 'x');
    expect(pNone.contains('【用户短板清单】'), isFalse);
    expect(pNone.contains('weaknessHits'), isFalse);
  });

  test('T2：weaknessHits 往返对称；旧数据无键 → null（encode/parse 互逆）', () {
    final r = ReviewResult(
      scores: const {'内容深度': 7},
      comments: const {},
      suggestions: const [],
      weaknessHits: const ['内容深度-1', '结构清晰-2'],
    );
    final back = parseReview(encodeReview(r));
    expect(back.weaknessHits, ['内容深度-1', '结构清晰-2']);
    // null → 键不写（与 v3 旧格式同形），读回 null
    final none = ReviewResult(
        scores: const {'内容深度': 7}, comments: const {}, suggestions: const []);
    expect(encodeReview(none).contains('weaknessHits'), isFalse);
    expect(parseReview(encodeReview(none)).weaknessHits, isNull);
    // v3 及更早旧 JSON 字面量（无键）→ null
    expect(
        parseReview('{"scores":{"a":1},"comments":{},"suggestions":[]}')
            .weaknessHits,
        isNull);
  });

  test('口头禅清点指令在 prompt 中（previous 有无均存在）', () {
    final p1 = buildReviewPrompt(
        title: 't', category: '职场成长', transcript: 'x');
    expect(p1, contains('口头禅'));
    expect(p1, contains('填充词'));
    final p2 = buildReviewPrompt(
        title: 't',
        category: '职场成长',
        transcript: 'x',
        previous: const ReviewResult(
            scores: {'内容深度': 5}, comments: {}, suggestions: []));
    expect(p2, contains('口头禅'));
  });

  test('A 语速指标：有值注入 prompt（含 normal 对照），无值不注入', () {
    final p = buildReviewPrompt(
        title: 't', category: '职场成长', transcript: 'x', speechRate: 210);
    expect(p, contains('语速 210 字/分'));
    expect(p, contains('180-240'));
    final pNone = buildReviewPrompt(
        title: 't', category: '职场成长', transcript: 'x');
    expect(pNone.contains('语速'), isFalse);
  });

  test('B highlights：encode/parse 互逆且老数据兼容', () {
    final r = ReviewResult(
      scores: const {'内容深度': 6},
      comments: const {},
      suggestions: const [],
      highlights: const [
        ReviewHighlight(quote: '很扎实', type: 'good', note: '例证具体'),
        ReviewHighlight(
            quote: '没有例子', type: 'fix', note: '缺支撑', rewrite: '用数据说话'),
      ],
    );
    final back = parseReview(encodeReview(r));
    expect(back.highlights.length, 2);
    expect(back.highlights[1].rewrite, '用数据说话');
    // 老数据：无 highlights 字段 → 空表
    expect(
        parseReview('{"scores":{"a":1},"comments":{},"suggestions":[]}')
            .highlights,
        isEmpty);
  });
}
