import 'dart:convert';

/// 评审结果与解析（纯 Dart，无 IO/网络依赖——统计层与 harness 测试可直接复用）。

/// 内联标注：quote 必须逐字来自转写稿（UI 渲染时校验，不在则降级为列表行）。
/// good=亮点句；fix=待改句（note 说明问题，rewrite 给教练版改写，可空）。
class ReviewHighlight {
  final String quote;
  final String type; // 'good' | 'fix'
  final String? note;
  final String? rewrite;

  const ReviewHighlight({
    required this.quote,
    required this.type,
    this.note,
    this.rewrite,
  });
}

/// 评审结果：四维分数 + 点评 + 建议 + 内联标注（旧数据无 highlights → 空）。
class ReviewResult {
  final Map<String, int> scores;
  final Map<String, String> comments;
  final List<String> suggestions;
  final List<ReviewHighlight> highlights;

  const ReviewResult({
    required this.scores,
    required this.comments,
    required this.suggestions,
    this.highlights = const [],
  });
}

/// 能力维度唯一来源（GLOSSARY「能力维度」）：轴名固定，全 app 挂在这组轴上。
/// prompt、统计、画像共用；改轴名 = 数据断代，须迁移历史 review JSON。
const kCapabilityDims = ['内容深度', '结构清晰', '语言表达', '说服力'];
const kInterviewDims = ['切题度', '结构化表达', '逻辑严谨', '自信流畅'];

/// 按类别取维度组：面试模拟用面试官四维，其余用表达教练四维。
List<String> dimsFor(String category) =>
    category == '面试模拟' ? kInterviewDims : kCapabilityDims;

/// 各维度评分锚点（prompt 专用，UI 不展示）。
const kDimDescriptions = {
  '内容深度': '观点是否有洞察而非套话',
  '结构清晰': '起承转合是否完整',
  '语言表达': '是否精准简洁',
  '说服力': '论据是否支撑论点',
  '切题度': '是否回答了题目要求',
  '结构化表达': '是否用 STAR：情境-任务-行动-结果',
  '逻辑严谨': '论证是否有漏洞',
  '自信流畅': '语气是否笃定不犹疑',
};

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
    highlights: _parseHighlights(data['highlights']),
  );
}

/// highlights 可选键：旧 JSON 没有 → 空；type 非法/quote 空的条目丢弃。
List<ReviewHighlight> _parseHighlights(dynamic raw) {
  if (raw is! List) return const [];
  return [
    for (final h in raw)
      if (h is Map<String, dynamic> &&
          h['quote'] is String &&
          (h['quote'] as String).isNotEmpty &&
          (h['type'] == 'good' || h['type'] == 'fix'))
        ReviewHighlight(
          quote: h['quote'] as String,
          type: h['type'] as String,
          note: h['note'] is String ? h['note'] as String : null,
          rewrite: h['rewrite'] is String ? h['rewrite'] as String : null,
        ),
  ];
}

/// 语速（字/分）：去标点空白后的字符数 ÷ 分钟。时长非法返回 null。
int? speechRateOf(String transcript, int durationSec) {
  if (durationSec <= 0) return null;
  final chars = transcript
      .replaceAll(RegExp(r'[\s，。！？；：、""''《》（）,.!?;:()<>]'), '')
      .length;
  if (chars == 0) return null;
  return (chars / durationSec * 60).round();
}

/// 按标注 quote 切转写稿：命中的段带 type，未命中 quote 降级为普通段。
/// UI 用：返回 (文本, 该段命中的标注) 序列；顺序按 quote 在原文首次出现位置。
List<(String, ReviewHighlight?)> splitByHighlights(
    String transcript, List<ReviewHighlight> highlights) {
  final usable = [
    for (final h in highlights)
      if (transcript.contains(h.quote)) h,
  ];
  if (usable.isEmpty) return [(transcript, null)];
  // 按首次出现位置排序，支持重叠时先到先得（简单：起点不回退）
  final sorted = [...usable]..sort((a, b) =>
      transcript.indexOf(a.quote).compareTo(transcript.indexOf(b.quote)));
  final out = <(String, ReviewHighlight?)>[];
  var cursor = 0;
  for (final h in sorted) {
    final at = transcript.indexOf(h.quote, cursor);
    if (at < 0) continue;
    if (at > cursor) out.add((transcript.substring(cursor, at), null));
    out.add((h.quote, h));
    cursor = at + h.quote.length;
  }
  if (cursor < transcript.length) out.add((transcript.substring(cursor), null));
  return out;
}
