import 'package:flutter_test/flutter_test.dart';

import 'package:yanxu/data/db.dart';
import 'package:yanxu/services/weakness_profile.dart';

/// Q2 弱点画像数据层：建议收集（新→旧、坏 JSON 跳过、封顶）。
void main() {
  SpeechAttempt attempt(int id, {String? review}) => SpeechAttempt(
        id: id,
        topicId: 't',
        filePath: 'f$id.m4a',
        createdAt: DateTime(2026, 12, 1, 10),
        durationSec: 60,
        transcript: null,
        review: review,
      );

  String reviewJson(List<String> suggestions) =>
      '{"scores": {"内容深度": 6}, "comments": {}, '
      '"suggestions": [${suggestions.map((s) => '"$s"').join(',')}]}' ;

  test('收集历次建议：全部解析，新在前（输入任意顺序）', () {
    final out = collectSuggestions([
      attempt(1, review: reviewJson(['旧建议A'])),
      attempt(2, review: reviewJson(['新建议B', '新建议C'])),
    ]);
    expect(out, ['新建议B', '新建议C', '旧建议A']);
  });

  test('坏 JSON 跳过不炸；无评审的 attempt 跳过', () {
    final out = collectSuggestions([
      attempt(3, review: '不是JSON'),
      attempt(2, review: reviewJson(['好的建议'])),
      attempt(1),
    ]);
    expect(out, ['好的建议']);
  });

  test('空列表返回空', () {
    expect(collectSuggestions(const []), isEmpty);
    expect(collectSuggestions([attempt(1)]), isEmpty);
  });
}
