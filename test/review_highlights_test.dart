import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/services/review_result.dart';

/// A 语速指标 + B 内联标注：纯函数层测试。
void main() {
  group('speechRateOf', () {
    test('正常：去标点字数 ÷ 分钟', () {
      // 300 字（含标点空白更粗略没关系，函数去标点后 300）÷ 60 秒 → 300 字/分
      final t = '今天' * 150; // 300 字无标点
      expect(speechRateOf(t, 60), 300);
    });

    test('标点与空白不计入', () {
      final t = '今天，。！？ ' * 50; // 每组 2 字 + 5 标点 = 7 字符 ×50
      // 去标点后 100 字 ÷ 30 秒 → 200
      expect(speechRateOf(t, 30), 200);
    });

    test('非法时长/空文本 → null', () {
      expect(speechRateOf('内容', 0), isNull);
      expect(speechRateOf('内容', -5), isNull);
      expect(speechRateOf('。，！', 60), isNull);
    });
  });

  group('parseReview highlights', () {
    test('带 highlights 解析（good/fix + rewrite）', () {
      final r = parseReview('{"scores":{"内容深度":6},"comments":{},'
          '"suggestions":[],'
          '"highlights":[{"quote":"原句一","type":"good","note":"例证具体"},'
          '{"quote":"原句二","type":"fix","note":"缺主语","rewrite":"我完成了项目"}]}');
      expect(r.highlights.length, 2);
      expect(r.highlights[0].quote, '原句一');
      expect(r.highlights[0].type, 'good');
      expect(r.highlights[1].rewrite, '我完成了项目');
    });

    test('旧 JSON 无 highlights → 空；非法 type/空 quote 丢弃', () {
      final old = parseReview(
          '{"scores":{"内容深度":6},"comments":{},"suggestions":[]}');
      expect(old.highlights, isEmpty);

      final mixed = parseReview('{"scores":{"内容深度":6},"comments":{},'
          '"suggestions":[],'
          '"highlights":[{"quote":"","type":"good"},'
          '{"quote":"句","type":"bad"},{"quote":"好句","type":"good"}]}');
      expect(mixed.highlights.length, 1);
      expect(mixed.highlights.first.quote, '好句');
    });
  });

  group('splitByHighlights', () {
    final good = ReviewHighlight(quote: '很扎实', type: 'good');
    final fix = ReviewHighlight(quote: '没有例子', type: 'fix');

    test('quote 命中：按出现位置切段，命中段带标注', () {
      final segs =
          splitByHighlights('开头很扎实，中间没有例子，结尾收住。', [fix, good]);
      expect(segs.length, 5);
      expect(segs[0].$1, '开头');
      expect(segs[1].$1, '很扎实');
      expect(segs[1].$2?.type, 'good');
      expect(segs[2].$1, '，中间');
      expect(segs[3].$1, '没有例子');
      expect(segs[3].$2?.type, 'fix');
      final all = segs.map((s) => s.$1).join();
      expect(all, '开头很扎实，中间没有例子，结尾收住。');
    });

    test('quote 不在原文：整段原样返回（降级）', () {
      final segs = splitByHighlights('原文内容', [good]);
      expect(segs.length, 1);
      expect(segs[0].$1, '原文内容');
      expect(segs[0].$2, isNull);
    });

    test('无 highlights：原样返回', () {
      final segs = splitByHighlights('原文', const []);
      expect(segs, [('原文', null)]);
    });
  });
}
