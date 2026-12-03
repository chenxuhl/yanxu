import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/services/articulation_meter.dart';

/// 吐字近似（GLOSSARY Q21）：跟读转写 vs 原文 LCS 比对。
/// 读到哪算哪：只量清晰度不量完整度。
void main() {
  const src = '浔阳江头夜送客，枫叶荻花秋瑟瑟。主人下马客在船，举酒欲饮无管弦。';

  test('逐字读对 → 满分', () {
    final s = articulationOf(src, src);
    expect(s.accuracy, 10.0);
    expect(s.matchedChars, s.transcriptChars);
  });

  test('读前半篇（子集）→ 仍满分：量清晰不量完整', () {
    final s = articulationOf(src, '浔阳江头夜送客，枫叶荻花秋瑟瑟。');
    expect(s.accuracy, 10.0);
  });

  test('个别错字按比例扣分', () {
    // 30 字中错 6 个（同长但 6 字不同）→ 约 8.0
    final s = articulationOf(src, '浔阳江头夜送客，枫叶荻花秋瑟瑟。主人下马客在船，举酒欲饮无管弦。');
    final wrong = articulationOf(src, '浔阳江头夜送客，枫叶荻花秋瑟瑟。主人下马客在船，举酒欲饮无琴弦。');
    expect(wrong.accuracy, lessThan(s.accuracy));
    expect(wrong.accuracy, greaterThan(8.0));
  });

  test('标点/空白剥离后比对（转写差异不罚）', () {
    final s = articulationOf(src, '浔阳江头夜送客 枫叶荻花秋瑟瑟');
    expect(s.accuracy, 10.0);
  });

  test('空/近空转写 → 0 分（UI 侧 <10 字不入库）', () {
    expect(articulationOf(src, '').accuracy, 0.0);
    expect(articulationOf(src, '。。。').accuracy, 0.0);
  });

  test('完全无关文本 → 低分', () {
    final s = articulationOf(src, '今天天气很好我们去公园散步吧');
    expect(s.accuracy, lessThan(3.0));
  });
}
