import 'dart:convert';

/// 话题模型与解析：纯 Dart 无 flutter 依赖。
class Topic {
  final String id;
  final String category;
  final String title;
  final int timeLimitSec;
  final String? hint;

  /// 题目标签（GLOSSARY）：主练板块；null = 未打标，不进处方。
  final String? primaryDim;

  /// 次练板块，逗号分隔（如「内容深度,感染力」）。
  final String? subDims;

  const Topic({
    required this.id,
    required this.category,
    required this.title,
    required this.timeLimitSec,
    this.hint,
    this.primaryDim,
    this.subDims,
  });
}

/// topics.json 全文 → 列表。schema 不符（空列表/字段缺失）抛 FormatException，
/// 宁可失败也不静默加载半份题库。
List<Topic> parseTopics(String raw) {
  final data = jsonDecode(raw);
  if (data is! Map<String, dynamic>) {
    throw const FormatException('topics.json 顶层必须是对象');
  }
  final list = data['topics'];
  if (list is! List || list.isEmpty) {
    throw const FormatException('topics 列表为空');
  }
  return [
    for (final t in list)
      Topic(
        id: _req<String>(t, 'id'),
        category: _req<String>(t, 'category'),
        title: _req<String>(t, 'title'),
        timeLimitSec: _req<int>(t, 'timeLimitSec'),
        hint: t is Map<String, dynamic> ? t['hint'] as String? : null,
        primaryDim:
            t is Map<String, dynamic> ? t['primaryDim'] as String? : null,
        subDims: t is Map<String, dynamic> ? t['subDims'] as String? : null,
      ),
  ];
}

T _req<T>(dynamic item, String key) {
  if (item is! Map<String, dynamic>) {
    throw FormatException('题目必须是对象: $item');
  }
  final v = item[key];
  if (v is! T) {
    throw FormatException('题目缺字段或类型不符: $key');
  }
  return v;
}

/// 每日一题：按日期对总数取模，同一天稳定（dailyPick 同模式）。
Topic dailyTopicPick(List<Topic> all, DateTime now) {
  final day = now.year * 10000 + now.month * 100 + now.day;
  return all[day % all.length];
}

/// 按 id 找话题（唯一实现）：此前 4 页各手写一份 where/firstOrNull。
Topic? findTopic(List<Topic> all, String id) {
  for (final t in all) {
    if (t.id == id) return t;
  }
  return null;
}

/// 真实排练（GLOSSARY）：用户有真实要讲的场合（汇报/发言/难开口的话），
/// 录入场合一句话后限时排练，听众三问反馈。不走处方、不进画像。
const kRehearsalCategory = '真实排练';

/// 排练题 id 前缀（真实排练用 custom_topics 存题，前缀用于画像/短板聚类排除）。
const kRehearsalIdPrefix = 'real-';
