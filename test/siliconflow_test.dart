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

  test('通用类 prompt 含教练四维并注明转写稿', () {
    final p = buildReviewPrompt(
        title: '你怎么看远程办公？', category: '时事观点', transcript: '大家好');
    expect(p, contains('转写'));
    for (final dim in ['内容深度', '结构清晰', '语言表达', '说服力']) {
      expect(p, contains(dim));
    }
  });

  test('面试类 prompt 用面试官四维', () {
    final p = buildReviewPrompt(
        title: '自我介绍', category: '面试模拟', transcript: '面试官好');
    expect(p, contains('切题度'));
    expect(p, contains('STAR'));
    // 面试维度不含通用教练的「说服力」字样判断改为含「自信流畅」
    expect(p, contains('自信流畅'));
  });
}
