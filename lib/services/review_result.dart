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

/// 本次最突出问题单点聚焦（Phase 1a「同题表达进化」）：
/// AI 只选一个最值得改善的目标，必须带原文证据与下次可执行目标。
/// 「带着目标再讲」用 nextGoal 做下一轮对照检查的靶子。
class ReviewFocus {
  final String problem; // 本次最突出的问题
  final String evidence; // 逐字引用的原文证据
  final String nextGoal; // 下次表达的一个具体可执行目标

  const ReviewFocus({
    required this.problem,
    required this.evidence,
    required this.nextGoal,
  });
}

/// 评审元信息（GPT 5.2 评审规范）：模型与 prompt 版本随评审入库，
/// 历史数据不因模型/prompt 升级而丢失语境。旧数据无 meta → null。
class ReviewMeta {
  final String model;
  final String promptVersion;

  const ReviewMeta({required this.model, required this.promptVersion});
}

/// 示范回答（worked example，用户痛点「不知道什么是好」）：
/// AI 针对同一道题写一段 60 秒好回答，并刻意示范学员本次缺失的要素；
/// why 一句话对齐 focus 说清好在哪。讲后对照建标准，不讲前给（防照念）。
class ModelAnswer {
  final String text; // 150-200 字示范
  final String why; // 它好在哪（对齐 focus）

  const ModelAnswer({required this.text, required this.why});
}

/// 评审结果：四维分数 + 点评 + 建议 + 内联标注 + 单点聚焦 + 元信息。
/// focus/meta 均可选（旧数据无 → null，UI 不渲染，向后兼容）。
/// weaknessHits（schema v4）：本次转写稿中又出现的短板 id，可选——
/// v3 及更早的旧评审无此键 → null（零迁移，UI「不足不显示」）。
class ReviewResult {
  final Map<String, int> scores;
  final Map<String, String> comments;
  final List<String> suggestions;
  final List<ReviewHighlight> highlights;
  final ReviewFocus? focus;
  final ReviewMeta? meta;
  final ModelAnswer? modelAnswer;
  final List<String>? weaknessHits;

  const ReviewResult({
    required this.scores,
    required this.comments,
    required this.suggestions,
    this.highlights = const [],
    this.focus,
    this.meta,
    this.modelAnswer,
    this.weaknessHits,
  });
}

/// 能力板块唯一来源（GLOSSARY「能力板块」）：雷达固定六角。
/// AI 打分四角（1-10 分）；客观两角由录音测量（流畅 v0.12、吐字 v0.13 落地，
/// 此前画像上标「暂未测量」）。
/// 2026-12-03 轴切换：取消「语言表达」「说服力」（与流畅/吐字/内容/结构重叠）、
/// 取消面试四维（面试=实测，同一套轴打分，实测成绩不进画像）。
/// 旧轴名的历史评审原样显示不迁移；改轴名 = 数据断代，不再发生。
const kCapabilityDims = ['结构清晰', '内容深度', '应变力', '感染力'];
const kObjectiveDims = ['吐字清晰', '表达流畅'];

/// 雷达六角 = 打分四角 + 客观两角（画像页用）。
const kRadarDims = [...kCapabilityDims, ...kObjectiveDims];

/// 短板 id 合法格式唯一校验源（「板块-序号」：板块 ∈ kRadarDims、序号正整数）。
/// 两处共用：聚类输出校验（weakness_profile.dart）与评审 weaknessHits
/// 逐项校验（本文件 parseReview）——同一规则不容两份实现漂移。
bool isValidWeaknessId(String id) {
  final parts = id.split('-');
  return parts.length == 2 &&
      kRadarDims.contains(parts[0]) &&
      (int.tryParse(parts[1]) ?? -1) >= 1;
}

/// 按类别取维度组：全部练习同轴（面试模拟只是实测场景）。
List<String> dimsFor(String category) => kCapabilityDims;

/// 各维度评分锚点（prompt 专用，UI 不展示）。
const kDimDescriptions = {
  '结构清晰': '观点是否有先后条理，听的人能否跟上框架',
  '内容深度': '观点是否有洞察、有事例支撑而非套话',
  '应变力': '被追问或话题被打断时能否接得住、调整得快',
  '感染力': '语气与节奏是否让人愿意听下去',
  '吐字清晰': '字音是否清楚可辨',
  '表达流畅': '是否少停顿、少卡壳',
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
    suggestions: [
      for (final s in suggestions)
        if (s is String) s,
    ],
    highlights: _parseHighlights(data['highlights']),
    focus: _parseFocus(data['focus']),
    meta: _parseMeta(data['meta']),
    modelAnswer: _parseModelAnswer(data['modelAnswer']),
    weaknessHits: data.containsKey('weaknessHits')
        ? _parseWeaknessHits(data['weaknessHits'])
        : null,
  );
}

/// weaknessHits 可选键（schema v4，工票 #29）：本次转写稿中又出现的短板 id。
/// 拒收纪律（规格 #27）：键缺失 → null（v3 及更早旧 JSON 兼容，零迁移）；
/// 键存在 → 必须是字符串列表且逐项为合法短板 id 格式（isValidWeaknessId），
/// 任一不过整体拒收走重试——显式 null 也按非数组拒收，同「分值必须整数」；
/// id 是否在当次注入清单内是调用方的事（幻觉 id 格式合法则收，语义归 T3 判定）。
List<String>? _parseWeaknessHits(dynamic raw) {
  if (raw is! List) {
    throw const FormatException('weaknessHits 必须是数组');
  }
  return [for (final h in raw) _checkedHit(h)];
}

String _checkedHit(dynamic h) {
  if (h is! String) {
    throw const FormatException('weaknessHits 条目必须是字符串');
  }
  if (!isValidWeaknessId(h)) {
    throw FormatException('weaknessHits 含非法短板 id: $h');
  }
  return h;
}

/// modelAnswer 可选键：text/why 全 String 非空才收。
ModelAnswer? _parseModelAnswer(dynamic raw) {
  if (raw is! Map<String, dynamic>) return null;
  final t = raw['text'], w = raw['why'];
  if (t is String && t.isNotEmpty && w is String && w.isNotEmpty) {
    return ModelAnswer(text: t, why: w);
  }
  return null;
}

/// focus 可选键：problem/evidence/nextGoal 全 String 非空才收，
/// 缺一或类型不符 → null（宁缺不残：单点聚焦是引导功能，坏数据不渲染）。
ReviewFocus? _parseFocus(dynamic raw) {
  if (raw is! Map<String, dynamic>) return null;
  final p = raw['problem'], e = raw['evidence'], g = raw['nextGoal'];
  if (p is String &&
      p.isNotEmpty &&
      e is String &&
      e.isNotEmpty &&
      g is String &&
      g.isNotEmpty) {
    return ReviewFocus(problem: p, evidence: e, nextGoal: g);
  }
  return null;
}

/// meta 可选键：model/promptVersion 全 String 才收。
ReviewMeta? _parseMeta(dynamic raw) {
  if (raw is! Map<String, dynamic>) return null;
  final m = raw['model'], v = raw['promptVersion'];
  if (m is String && m.isNotEmpty && v is String && v.isNotEmpty) {
    return ReviewMeta(model: m, promptVersion: v);
  }
  return null;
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
      .replaceAll(
        RegExp(
          r'[\s，。！？；：、""'
          '《》（）,.!?;:()<>]',
        ),
        '',
      )
      .length;
  if (chars == 0) return null;
  return (chars / durationSec * 60).round();
}

/// 按标注 quote 切转写稿：命中的段带 type，未命中 quote 降级为普通段。
/// UI 用：返回 (文本, 该段命中的标注) 序列；顺序按 quote 在原文首次出现位置。
List<(String, ReviewHighlight?)> splitByHighlights(
  String transcript,
  List<ReviewHighlight> highlights,
) {
  final usable = [
    for (final h in highlights)
      if (transcript.contains(h.quote)) h,
  ];
  if (usable.isEmpty) return [(transcript, null)];
  // 按首次出现位置排序，支持重叠时先到先得（简单：起点不回退）
  final sorted = [...usable]
    ..sort(
      (a, b) =>
          transcript.indexOf(a.quote).compareTo(transcript.indexOf(b.quote)),
    );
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
