import 'dart:convert';

import 'review_result.dart';
import '../data/db.dart';
import '../data/topics.dart' show kRehearsalIdPrefix;

/// 弱点画像数据层（GLOSSARY「弱点画像」）：聚合历次评审建议，LLM 聚类结果缓存。
/// 聚类本身在 SiliconFlowProfileGen（service 层）；本文件管建议收集、
/// v2 短板契约（WeaknessEntry / 聚类输出校验 / 缓存编解码）与缓存键。

const kWeaknessKey = 'weakness_profile_v2';
const kWeaknessCountKey = 'weakness_profile_v2_attempt_count';

/// v1 旧缓存键（清单 + 计数戳）：启动遇之整体丢弃、不迁移——
/// 自用数据量小，按无缓存重建即可（工票 #28：不做就地迁移）。
const kWeaknessLegacyKeys = [
  'weakness_profile_v1',
  'weakness_profile_attempt_count',
];

/// 建议不足此数不算画像（3 次以下没有「共性」可言）。
const kWeaknessMinReviews = 3;

/// 从尝试列表收集历次改进建议：按 id 降序（新→旧），坏 JSON 跳过，封顶 40 条。
/// 真实排练（GLOSSARY）的建议是任务特定的（如「延到哪天没说」），
/// 不是共性训练短板，不进聚类。
List<String> collectSuggestions(List<SpeechAttempt> attempts) {
  final rows = [...attempts]
    ..sort((a, b) => b.id.compareTo(a.id));
  final out = <String>[];
  for (final a in rows) {
    if (a.topicId.startsWith(kRehearsalIdPrefix)) continue;
    final raw = a.review;
    if (raw == null) continue;
    try {
      out.addAll(parseReview(raw).suggestions);
    } catch (_) {
      continue;
    }
    if (out.length >= 40) break;
  }
  return out.take(40).toList();
}

/// 短板条目（v2 结构化，GLOSSARY「短板」）：[id] 稳定身份，格式「板块-序号」，
/// 由 LLM 对照上一版清单决定（延续旧 id = 同一条毛病，新毛病发新 id）；
/// [dim] 六角板块归属（kRadarDims 之一，处方按板块取它）；[text] 短板文字。
class WeaknessEntry {
  final String id;
  final String dim;
  final String text;

  const WeaknessEntry({required this.id, required this.dim, required this.text});

  Map<String, dynamic> toJson() => {'id': id, 'dim': dim, 'text': text};

  @override
  bool operator ==(Object other) =>
      other is WeaknessEntry &&
      other.id == id &&
      other.dim == dim &&
      other.text == text;

  @override
  int get hashCode => Object.hash(id, dim, text);

  @override
  String toString() => 'WeaknessEntry($id, $dim, $text)';
}

/// 解析聚类 LLM 输出（纯 Dart，与网络解耦；拒收纪律对齐 parseReview：
/// LLM 管语义，结构校验只管可验证的部分）。schema：
/// {"weaknesses":[{"id","dim","text"}]}。
/// 缺任一键 / dim 不在六角内 / id 不符「板块-序号」格式（id 的板块须与
/// dim 一致、序号为正整数）→ 整体拒收抛 FormatException，上层走既有
/// 回退（有旧用旧、没有就无）。空 weaknesses 列表不拒（＝LLM 说无共性）。
List<WeaknessEntry> parseWeaknessEntries(String body) {
  final data = jsonDecode(stripFence(body));
  if (data is! Map<String, dynamic>) {
    throw const FormatException('短板输出顶层必须是 JSON 对象');
  }
  final list = data['weaknesses'];
  if (list is! List) {
    throw const FormatException('短板输出缺 weaknesses 列表');
  }
  return [for (final w in list) _validatedEntry(w)];
}

/// v2 缓存编码：条目列表 → JSON 字符串列表（SharedPreferences getStringList）。
List<String> encodeWeaknessCache(List<WeaknessEntry> entries) =>
    [for (final e in entries) jsonEncode(e.toJson())];

/// v2 缓存解码：坏数据（坏 JSON / 缺键 / 非法条目）整体视为无缓存返回空——
/// 缓存是本模块校验后自写的，异常只可能来自外部损坏；启动读路径不能被
/// 旧数据炸掉（空 → 评审数达标即重建）。
List<WeaknessEntry> decodeWeaknessCache(List<String> raw) {
  try {
    return [for (final s in raw) _validatedEntry(jsonDecode(s))];
  } catch (_) {
    return const [];
  }
}

/// 单条校验（聚类输出解析与缓存解码共用）：任一规则不过抛 FormatException。
WeaknessEntry _validatedEntry(dynamic raw) {
  if (raw is! Map<String, dynamic>) {
    throw const FormatException('短板条目必须是 JSON 对象');
  }
  final id = raw['id'];
  final dim = raw['dim'];
  final text = raw['text'];
  if (id is! String ||
      dim is! String ||
      text is! String ||
      id.isEmpty ||
      dim.isEmpty ||
      text.isEmpty) {
    throw const FormatException('短板条目缺 id/dim/text 或为空字符串');
  }
  if (!kRadarDims.contains(dim)) {
    throw FormatException('短板 dim 必须是六角板块之一: $dim');
  }
  final parts = id.split('-');
  if (parts.length != 2 ||
      parts[0] != dim ||
      (int.tryParse(parts[1]) ?? -1) < 1) {
    throw FormatException('短板 id 必须是「板块-序号」且板块与 dim 一致: $id');
  }
  return WeaknessEntry(id: id, dim: dim, text: text);
}
