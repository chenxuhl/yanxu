import 'dart:convert';

/// 评审结果与解析（纯 Dart，无 IO/网络依赖——统计层与 harness 测试可直接复用）。

/// 评审结果：四维分数 + 点评 + 建议。
class ReviewResult {
  final Map<String, int> scores;
  final Map<String, String> comments;
  final List<String> suggestions;

  const ReviewResult({
    required this.scores,
    required this.comments,
    required this.suggestions,
  });
}

/// 剥 ```json 围栏：LLM 常带 markdown fence，直接 jsonDecode 会炸。
String stripFence(String body) {
  var s = body.trim();
  if (s.startsWith('```')) {
    // 去首行 fence 标记
    final firstNl = s.indexOf('\n');
    if (firstNl > 0) s = s.substring(firstNl + 1);
    if (s.endsWith('```')) {
      s = s.substring(0, s.length - 3);
    }
    s = s.trim();
  }
  return s;
}

/// 解析评审 JSON：缺三键之一抛 FormatException（宁可不展示也不展示残缺报告）。
ReviewResult parseReview(String body) {
  final data = jsonDecode(stripFence(body));
  if (data is! Map<String, dynamic>) {
    throw const FormatException('评审输出顶层必须是 JSON 对象');
  }
  final scores = data['scores'];
  final comments = data['comments'];
  final suggestions = data['suggestions'];
  if (scores is! Map<String, dynamic> ||
      comments is! Map<String, dynamic> ||
      suggestions is! List) {
    throw const FormatException('评审输出缺 scores/comments/suggestions');
  }
  // 分值必须是 int：字符串 "8"/小数 7.5 一律拒收（宁缺不残），上层走重试
  for (final v in scores.values) {
    if (v is! int) {
      throw const FormatException('分值必须是整数');
    }
  }
  for (final v in comments.values) {
    if (v is! String) {
      throw const FormatException('点评必须是字符串');
    }
  }
  return ReviewResult(
    scores: {for (final e in scores.entries) e.key: e.value as int},
    comments: {for (final e in comments.entries) e.key: e.value as String},
    suggestions: [for (final s in suggestions) if (s is String) s],
  );
}
