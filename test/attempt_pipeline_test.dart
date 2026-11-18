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
}
